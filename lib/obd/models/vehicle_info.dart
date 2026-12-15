class VehicleInfo {
  final String? vin;
  final String? ecuName;
  final String? calibrationId;
  final String? adapterVersion;
  final String? protocolName;
  final double? adapterVoltage;
  final bool milOn;
  final int dtcCountFromMil;
  final Set<String> supportedPids;

  const VehicleInfo({
    this.vin,
    this.ecuName,
    this.calibrationId,
    this.adapterVersion,
    this.protocolName,
    this.adapterVoltage,
    this.milOn = false,
    this.dtcCountFromMil = 0,
    this.supportedPids = const {},
  });

  VehicleInfo copyWith({
    String? vin,
    String? ecuName,
    String? calibrationId,
    String? adapterVersion,
    String? protocolName,
    double? adapterVoltage,
    bool? milOn,
    int? dtcCountFromMil,
    Set<String>? supportedPids,
  }) {
    return VehicleInfo(
      vin: vin ?? this.vin,
      ecuName: ecuName ?? this.ecuName,
      calibrationId: calibrationId ?? this.calibrationId,
      adapterVersion: adapterVersion ?? this.adapterVersion,
      protocolName: protocolName ?? this.protocolName,
      adapterVoltage: adapterVoltage ?? this.adapterVoltage,
      milOn: milOn ?? this.milOn,
      dtcCountFromMil: dtcCountFromMil ?? this.dtcCountFromMil,
      supportedPids: supportedPids ?? this.supportedPids,
    );
  }

  /// Basic World Manufacturer Identifier (WMI) hint from VIN first 3 chars.
  String? get manufacturerHint {
    if (vin == null || vin!.length < 3) return null;
    final wmi = vin!.substring(0, 3).toUpperCase();
    const map = {
      'WBA': 'BMW (Germany)',
      'WBS': 'BMW M (Germany)',
      'WDB': 'Mercedes-Benz (Germany)',
      'WDD': 'Mercedes-Benz (Germany)',
      'W1K': 'Mercedes-Benz (Germany)',
      'WAU': 'Audi (Germany)',
      'WVW': 'Volkswagen (Germany)',
      'WP0': 'Porsche (Germany)',
      'WP1': 'Porsche SUV (Germany)',
      'JTD': 'Toyota (Japan)',
      'JTE': 'Toyota (Japan)',
      'JTJ': 'Lexus (Japan)',
      'JHM': 'Honda (Japan)',
      'JF1': 'Subaru (Japan)',
      'JM1': 'Mazda (Japan)',
      'JN1': 'Nissan (Japan)',
      'KMH': 'Hyundai (Korea)',
      'KNA': 'Kia (Korea)',
      '1FA': 'Ford (USA)',
      '1G1': 'Chevrolet (USA)',
      '5YJ': 'Tesla (USA)',
      'SAL': 'Land Rover (UK)',
      'YV1': 'Volvo (Sweden)',
    };
    return map[wmi];
  }
}
