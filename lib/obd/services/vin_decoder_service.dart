import 'dart:convert';

import 'package:http/http.dart' as http;

enum VehicleBodyType {
  sedan,
  suv,
  hatchback,
  coupe,
}

extension VehicleBodyTypeExt on VehicleBodyType {
  String get assetPath {
    switch (this) {
      case VehicleBodyType.sedan:
        return 'assets/images/car_hero.jpg';
      case VehicleBodyType.suv:
        return 'assets/images/car_suv.jpg';
      case VehicleBodyType.hatchback:
        return 'assets/images/car_hatchback.jpg';
      case VehicleBodyType.coupe:
        return 'assets/images/car_coupe.jpg';
    }
  }

  String label(bool isKa) {
    switch (this) {
      case VehicleBodyType.sedan:
        return isKa ? 'სედანი' : 'Sedan';
      case VehicleBodyType.suv:
        return isKa ? 'ჯიპი / SUV' : 'SUV / Crossover';
      case VehicleBodyType.hatchback:
        return isKa ? 'ჰეჩბექი' : 'Hatchback';
      case VehicleBodyType.coupe:
        return isKa ? 'კუპე' : 'Coupe';
    }
  }
}

class DecodedVehicle {
  final String vin;
  final String title;
  final String subtitleKa;
  final String subtitleEn;
  final VehicleBodyType bodyType;
  final String? make;
  final String? model;
  final int? year;
  final String? displacement;
  final bool fromOnlineApi;

  const DecodedVehicle({
    required this.vin,
    required this.title,
    required this.subtitleKa,
    required this.subtitleEn,
    required this.bodyType,
    this.make,
    this.model,
    this.year,
    this.displacement,
    this.fromOnlineApi = false,
  });

  String subtitle(bool isKa) => isKa ? subtitleKa : subtitleEn;
}

/// Decodes a 17-character OBD-II VIN automatically using:
/// 1) Free official NHTSA vPIC REST API (Make, Model, Year, Displacement, Fuel, BodyClass)
/// 2) Built-in offline WMI + ISO 3779 Model Year decoder fallback (works without internet).
class VinDecoderService {
  static Future<DecodedVehicle?> decode(String rawVin) async {
    final vin = rawVin.trim().toUpperCase().replaceAll(RegExp(r'[^A-HJ-NPR-Z0-9]'), '');
    if (vin.length != 17) return null;

    // 1. Try NHTSA vPIC free API first
    try {
      final uri = Uri.parse(
        'https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValuesExtended/$vin?format=json',
      );
      final resp = await http.get(uri).timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final decoded = _parseNhtsaJson(vin, resp.body);
        if (decoded != null) return decoded;
      }
    } catch (_) {
      // Fall back gracefully to offline WMI + Year decoding
    }

    // 2. Offline WMI + ISO Year fallback
    return decodeOffline(vin);
  }

  static DecodedVehicle? _parseNhtsaJson(String vin, String body) {
    final jsonMap = jsonDecode(body) as Map<String, dynamic>;
    final results = jsonMap['Results'];
    if (results is! List || results.isEmpty) return null;
    final row = Map<String, dynamic>.from(results.first as Map);

    final rawMake = (row['Make'] ?? '').toString().trim();
    final rawModel = (row['Model'] ?? '').toString().trim();
    if (rawMake.isEmpty) return null;

    final make = _formatMake(rawMake);
    final model = rawModel.isNotEmpty ? rawModel : '';
    final yearStr = (row['ModelYear'] ?? '').toString().trim();
    final year = int.tryParse(yearStr) ?? decodeModelYear(vin);

    final dispRaw = (row['DisplacementL'] ?? '').toString().trim();
    String? displacement;
    final dispNum = double.tryParse(dispRaw);
    if (dispNum != null && dispNum > 0.3 && dispNum < 12.0) {
      displacement = '${dispNum.toStringAsFixed(1)}L';
    }

    final fuelPrimary = (row['FuelTypePrimary'] ?? '').toString().toLowerCase();
    final fuelSecondary = (row['FuelTypeSecondary'] ?? '').toString().toLowerCase();
    final electrification = (row['ElectrificationLevel'] ?? '').toString().toLowerCase();

    final (fuelKa, fuelEn) = _resolveFuel(fuelPrimary, fuelSecondary, electrification);
    final bodyClass = (row['BodyClass'] ?? '').toString().toLowerCase();
    final bodyType = _resolveBodyType(bodyClass, model.toLowerCase());

    final title = model.isNotEmpty ? '$make $model' : make;
    final partsKa = <String>[
      if (year != null) '$year',
      if (displacement != null) displacement,
      fuelKa,
    ];
    final partsEn = <String>[
      if (year != null) '$year',
      if (displacement != null) displacement,
      fuelEn,
    ];

    return DecodedVehicle(
      vin: vin,
      title: title,
      subtitleKa: partsKa.join(' • '),
      subtitleEn: partsEn.join(' • '),
      bodyType: bodyType,
      make: make,
      model: model,
      year: year,
      displacement: displacement,
      fromOnlineApi: true,
    );
  }

  /// Offline WMI + 10th-char ISO 3779 Model Year decoder (works with zero internet).
  static DecodedVehicle decodeOffline(String vin) {
    final normalized = vin.trim().toUpperCase();
    final wmi3 = normalized.length >= 3 ? normalized.substring(0, 3) : '';
    final wmi2 = normalized.length >= 2 ? normalized.substring(0, 2) : '';
    final make = _wmi3Map[wmi3] ?? _wmi2Map[wmi2] ?? 'OBD-II Vehicle';
    final year = decodeModelYear(normalized);

    final bodyType = (wmi3 == 'WP1' || wmi3 == 'SAL' || wmi3 == '4JG' || wmi3 == '5UX')
        ? VehicleBodyType.suv
        : VehicleBodyType.sedan;

    return DecodedVehicle(
      vin: normalized,
      title: make,
      subtitleKa: year != null ? '$year • OBD-II ECU' : 'OBD-II ECU',
      subtitleEn: year != null ? '$year • OBD-II ECU' : 'OBD-II ECU',
      bodyType: bodyType,
      make: make,
      year: year,
      fromOnlineApi: false,
    );
  }

  /// Decodes ISO 3779 10th-character VIN Model Year (2001..2030).
  static int? decodeModelYear(String vin) {
    if (vin.length < 10) return null;
    const yearCodes = <String, int>{
      '1': 2001, '2': 2002, '3': 2003, '4': 2004, '5': 2005,
      '6': 2006, '7': 2007, '8': 2008, '9': 2009,
      'A': 2010, 'B': 2011, 'C': 2012, 'D': 2013, 'E': 2014,
      'F': 2015, 'G': 2016, 'H': 2017, 'J': 2018, 'K': 2019,
      'L': 2020, 'M': 2021, 'N': 2022, 'P': 2023, 'R': 2024,
      'S': 2025, 'T': 2026, 'V': 2027, 'W': 2028, 'X': 2029,
      'Y': 2030,
    };
    return yearCodes[vin[9].toUpperCase()];
  }

  static (String, String) _resolveFuel(
    String primary,
    String secondary,
    String electrification,
  ) {
    final combined = '$primary $secondary $electrification';
    if (combined.contains('hybrid') || combined.contains('phev') || combined.contains('hev')) {
      return ('ჰიბრიდი', 'Hybrid');
    }
    if (primary.contains('electric') && !combined.contains('gasoline')) {
      return ('ელექტრო', 'Electric');
    }
    if (primary.contains('diesel')) {
      return ('დიზელი', 'Diesel');
    }
    if (primary.contains('lpg') || primary.contains('cng')) {
      return ('გაზი / ბენზინი', 'LPG / Gas');
    }
    return ('ბენზინი', 'Gasoline');
  }

  static VehicleBodyType _resolveBodyType(String bodyClass, String model) {
    if (bodyClass.contains('suv') ||
        bodyClass.contains('sport utility') ||
        bodyClass.contains('crossover') ||
        bodyClass.contains('truck') ||
        bodyClass.contains('pickup') ||
        bodyClass.contains('van') ||
        model.contains('x3') ||
        model.contains('x5') ||
        model.contains('x6') ||
        model.contains('rav4') ||
        model.contains('cr-v') ||
        model.contains('cayenne') ||
        model.contains('forester') ||
        model.contains('crosstrek') ||
        model.contains('gle') ||
        model.contains('glc')) {
      return VehicleBodyType.suv;
    }
    if (bodyClass.contains('hatchback') ||
        bodyClass.contains('liftback') ||
        model.contains('prius') ||
        model.contains('golf') ||
        model.contains('fit') ||
        model.contains('aqua') ||
        model.contains('yaris')) {
      return VehicleBodyType.hatchback;
    }
    if (bodyClass.contains('coupe') ||
        bodyClass.contains('convertible') ||
        bodyClass.contains('roadster')) {
      return VehicleBodyType.coupe;
    }
    return VehicleBodyType.sedan;
  }

  static String _formatMake(String raw) {
    final upper = raw.toUpperCase();
    const keepUpper = {'BMW', 'GMC', 'VW', 'RAM', 'MINI', 'FIAT', 'KIA', 'BYD', 'MG'};
    if (keepUpper.contains(upper)) return upper;
    if (upper == 'MERCEDES-BENZ') return 'Mercedes-Benz';
    if (upper == 'LAND ROVER') return 'Land Rover';
    if (upper == 'ALFA ROMEO') return 'Alfa Romeo';
    return raw
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
  }

  static const Map<String, String> _wmi3Map = {
    'WBA': 'BMW', 'WBS': 'BMW M', '5UX': 'BMW SUV', '5YM': 'BMW M',
    'WDB': 'Mercedes-Benz', 'WDD': 'Mercedes-Benz', 'W1K': 'Mercedes-Benz',
    'W1N': 'Mercedes-Benz SUV', '4JG': 'Mercedes-Benz SUV',
    'WAU': 'Audi', 'WA1': 'Audi SUV', 'WVW': 'Volkswagen', '3VW': 'Volkswagen',
    'WP0': 'Porsche', 'WP1': 'Porsche SUV', 'W0L': 'Opel',
    'JTD': 'Toyota', 'JTE': 'Toyota SUV', '4T1': 'Toyota', '5TD': 'Toyota',
    'JTJ': 'Lexus', 'JTH': 'Lexus', '2T2': 'Lexus',
    'JHM': 'Honda', '1HG': 'Honda', '2HG': 'Honda', '5J6': 'Honda',
    'JF1': 'Subaru', 'JF2': 'Subaru SUV', '4S3': 'Subaru', '4S4': 'Subaru',
    'JM1': 'Mazda', 'JM3': 'Mazda SUV', 'JN1': 'Nissan', '1N4': 'Nissan',
    'JA3': 'Mitsubishi', 'JA4': 'Mitsubishi SUV',
    'KMH': 'Hyundai', '5NP': 'Hyundai', 'KM8': 'Hyundai SUV',
    'KNA': 'Kia', '5XY': 'Kia SUV', 'KND': 'Kia SUV',
    '1FA': 'Ford', '1FM': 'Ford SUV', '1FT': 'Ford Truck', 'WF0': 'Ford',
    '1G1': 'Chevrolet', '1GC': 'Chevrolet', '1GN': 'Chevrolet SUV',
    '1C4': 'Jeep', '1J4': 'Jeep', '2C3': 'Dodge',
    '5YJ': 'Tesla', '7SA': 'Tesla', 'LRW': 'Tesla',
    'SAL': 'Land Rover', 'SAJ': 'Jaguar', 'YV1': 'Volvo', 'YV4': 'Volvo SUV',
    'ZFA': 'Fiat', 'ZAR': 'Alfa Romeo', 'VF1': 'Renault', 'VF3': 'Peugeot',
  };

  static const Map<String, String> _wmi2Map = {
    'WB': 'BMW', 'WD': 'Mercedes-Benz', 'WA': 'Audi', 'WV': 'Volkswagen',
    'JT': 'Toyota / Lexus', 'JH': 'Honda', 'JF': 'Subaru', 'JM': 'Mazda',
    'JN': 'Nissan', 'KM': 'Hyundai', 'KN': 'Kia', 'YV': 'Volvo',
  };
}
