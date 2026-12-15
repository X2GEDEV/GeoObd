enum DiagnosticModule {
  engine,
  abs,
  airbag,
}

extension DiagnosticModuleExt on DiagnosticModule {
  String label(bool isKa) {
    switch (this) {
      case DiagnosticModule.engine:
        return isKa ? 'ძრავა (ECU)' : 'Engine ECU';
      case DiagnosticModule.abs:
        return 'ABS / ESP';
      case DiagnosticModule.airbag:
        return 'Airbag (SRS)';
    }
  }
}

enum VehicleBrandProfile {
  autoScan,
  alfaFiatFca,
  toyotaLexus,
  bmw,
  vag,
  mercedes,
  hyundaiKia,
  fordMazda,
  subaru,
  nissan,
  honda,
}

extension VehicleBrandProfileExt on VehicleBrandProfile {
  String label(bool isKa) {
    switch (this) {
      case VehicleBrandProfile.autoScan:
        return isKa ? 'Auto-Scan (ავტომატური)' : 'Auto-Scan (Automatic)';
      case VehicleBrandProfile.alfaFiatFca:
        return 'Alfa Romeo / Fiat / Jeep';
      case VehicleBrandProfile.toyotaLexus:
        return 'Toyota / Lexus';
      case VehicleBrandProfile.bmw:
        return 'BMW / MINI';
      case VehicleBrandProfile.vag:
        return 'VW / Audi / Skoda';
      case VehicleBrandProfile.mercedes:
        return 'Mercedes-Benz';
      case VehicleBrandProfile.hyundaiKia:
        return 'Hyundai / Kia';
      case VehicleBrandProfile.fordMazda:
        return 'Ford / Mazda';
      case VehicleBrandProfile.subaru:
        return 'Subaru';
      case VehicleBrandProfile.nissan:
        return 'Nissan / Infiniti';
      case VehicleBrandProfile.honda:
        return 'Honda / Acura';
    }
  }
}

class UdsTargetConfig {
  final String name;
  final String txHeader; // ATSH <txHeader> (3 hex chars for 11-bit, 6 hex chars for 29-bit)
  final String? canPriority; // ATCP <priority> (e.g. '18' for 29-bit CAN 18DAxxF1)
  final String? rxFilter; // ATCRA <rxFilter>
  final String readDtcCmd; // Usually UDS 19 02 <mask>
  final String clearDtcCmd; // Usually UDS 14 FF FF FF
  final String? sessionCmd; // Optional Extended Diagnostic Session 10 03
  final bool is29Bit;

  const UdsTargetConfig({
    required this.name,
    required this.txHeader,
    this.canPriority,
    this.rxFilter,
    this.readDtcCmd = '1902FF',
    this.clearDtcCmd = '14FFFFFF',
    this.sessionCmd,
    this.is29Bit = false,
  });
}

/// CAN UDS module addressing profiles for 11-bit & 29-bit CAN vehicles
/// (including Alfa Romeo Giulia / FCA Giorgio 29-bit CAN).
class UdsModuleProfiles {
  static List<UdsTargetConfig> targetsFor(
    DiagnosticModule module,
    VehicleBrandProfile brand, {
    bool is29BitVehicle = false,
  }) {
    if (module == DiagnosticModule.engine) return const [];
    if (brand == VehicleBrandProfile.autoScan) {
      if (is29BitVehicle) {
        return module == DiagnosticModule.abs ? _autoAbs29Bit : _autoAirbag29Bit;
      }
      return module == DiagnosticModule.abs
          ? [..._autoAbs11Bit, ..._autoAbs29Bit]
          : [..._autoAirbag11Bit, ..._autoAirbag29Bit];
    }
    return module == DiagnosticModule.abs
        ? (_absByBrand[brand] ?? _autoAbs11Bit)
        : (_airbagByBrand[brand] ?? _autoAirbag11Bit);
  }

  /// 29-bit CAN ABS/ESP targets (Alfa Romeo Giulia, Fiat, Jeep, Honda/Acura 29-bit)
  static const List<UdsTargetConfig> _autoAbs29Bit = [
    UdsTargetConfig(
      name: 'Alfa Romeo / FCA ABS-ESC (MK C1)',
      canPriority: '18',
      txHeader: 'DA28F1',
      rxFilter: '18DAF128',
      readDtcCmd: '19028F',
      is29Bit: true,
    ),
    UdsTargetConfig(
      name: 'FCA / Honda ABS Alt (29-bit)',
      canPriority: '18',
      txHeader: 'DA20F1',
      rxFilter: '18DAF120',
      readDtcCmd: '1902FF',
      is29Bit: true,
    ),
  ];

  /// 29-bit CAN Airbag/SRS targets (Alfa Romeo Giulia ORC, FCA, Honda 29-bit)
  static const List<UdsTargetConfig> _autoAirbag29Bit = [
    UdsTargetConfig(
      name: 'Alfa Romeo / FCA ORC Airbag',
      canPriority: '18',
      txHeader: 'DA58F1',
      rxFilter: '18DAF158',
      readDtcCmd: '19028F',
      is29Bit: true,
    ),
    UdsTargetConfig(
      name: 'FCA Airbag Alt (29-bit)',
      canPriority: '18',
      txHeader: 'DA60F1',
      rxFilter: '18DAF160',
      readDtcCmd: '19028F',
      is29Bit: true,
    ),
  ];

  /// 11-bit CAN ABS/ESP targets
  static const List<UdsTargetConfig> _autoAbs11Bit = [
    UdsTargetConfig(name: 'Toyota/Lexus/Subaru/Honda ABS', txHeader: '7B0', rxFilter: '7B8', readDtcCmd: '1902FF'),
    UdsTargetConfig(name: 'Ford/Mazda/MB ABS', txHeader: '760', rxFilter: '768', readDtcCmd: '19028F'),
    UdsTargetConfig(name: 'VAG (VW/Audi) ABS', txHeader: '713', rxFilter: '77D', readDtcCmd: '19028F'),
    UdsTargetConfig(name: 'Hyundai/Kia ABS', txHeader: '7D1', rxFilter: '7D9', readDtcCmd: '190209'),
    UdsTargetConfig(name: 'Nissan ABS', txHeader: '740', rxFilter: '760', readDtcCmd: '1902FF'),
    UdsTargetConfig(name: 'Mercedes ESP', txHeader: '7E4', rxFilter: '7EC', readDtcCmd: '1902FF'),
  ];

  /// 11-bit CAN Airbag/SRS targets
  static const List<UdsTargetConfig> _autoAirbag11Bit = [
    UdsTargetConfig(name: 'Toyota/Lexus/Subaru/Honda SRS', txHeader: '780', rxFilter: '788', readDtcCmd: '1902FF'),
    UdsTargetConfig(name: 'VAG (VW/Audi) Airbag', txHeader: '715', rxFilter: '77F', readDtcCmd: '19028F'),
    UdsTargetConfig(name: 'Hyundai/Kia Airbag', txHeader: '7D2', rxFilter: '7DA', readDtcCmd: '190209'),
    UdsTargetConfig(name: 'Ford/Mazda RCM Airbag', txHeader: '737', rxFilter: '73F', readDtcCmd: '19028F'),
    UdsTargetConfig(name: 'Nissan SRS', txHeader: '752', rxFilter: '772', readDtcCmd: '1902FF'),
  ];

  static const Map<VehicleBrandProfile, List<UdsTargetConfig>> _absByBrand = {
    VehicleBrandProfile.alfaFiatFca: _autoAbs29Bit,
    VehicleBrandProfile.toyotaLexus: [
      UdsTargetConfig(name: 'Toyota/Lexus ABS/VSC', txHeader: '7B0', rxFilter: '7B8', readDtcCmd: '1902FF'),
    ],
    VehicleBrandProfile.bmw: [
      UdsTargetConfig(name: 'BMW DSC (CAN)', txHeader: '760', rxFilter: '768', readDtcCmd: '19020C'),
      UdsTargetConfig(name: 'BMW DSC (F/G)', txHeader: '6F1', rxFilter: '629', readDtcCmd: '19020C', sessionCmd: '1003'),
    ],
    VehicleBrandProfile.vag: [
      UdsTargetConfig(name: 'VAG ABS/ESP (03)', txHeader: '713', rxFilter: '77D', readDtcCmd: '19028F'),
    ],
    VehicleBrandProfile.mercedes: [
      UdsTargetConfig(name: 'Mercedes ESP/ABR', txHeader: '7E4', rxFilter: '7EC', readDtcCmd: '1902FF'),
      UdsTargetConfig(name: 'Mercedes ESP Alt', txHeader: '760', rxFilter: '768', readDtcCmd: '1902FF'),
    ],
    VehicleBrandProfile.hyundaiKia: [
      UdsTargetConfig(name: 'Hyundai/Kia ABS/ESC', txHeader: '7D1', rxFilter: '7D9', readDtcCmd: '190209'),
    ],
    VehicleBrandProfile.fordMazda: [
      UdsTargetConfig(name: 'Ford/Mazda ABS', txHeader: '760', rxFilter: '768', readDtcCmd: '19028F'),
    ],
    VehicleBrandProfile.subaru: [
      UdsTargetConfig(name: 'Subaru ABS/VDC', txHeader: '7B0', rxFilter: '7B8', readDtcCmd: '1902FF'),
    ],
    VehicleBrandProfile.nissan: [
      UdsTargetConfig(name: 'Nissan/Infiniti ABS', txHeader: '740', rxFilter: '760', readDtcCmd: '1902FF'),
    ],
    VehicleBrandProfile.honda: [
      UdsTargetConfig(
        name: 'Honda/Acura ABS (29-bit)',
        canPriority: '18',
        txHeader: 'DA28F1',
        rxFilter: '18DAF128',
        readDtcCmd: '1902FF',
        is29Bit: true,
      ),
      UdsTargetConfig(name: 'Honda/Acura ABS (11-bit)', txHeader: '7B0', rxFilter: '7B8', readDtcCmd: '1902FF'),
    ],
  };

  static const Map<VehicleBrandProfile, List<UdsTargetConfig>> _airbagByBrand = {
    VehicleBrandProfile.alfaFiatFca: _autoAirbag29Bit,
    VehicleBrandProfile.toyotaLexus: [
      UdsTargetConfig(name: 'Toyota/Lexus SRS Airbag', txHeader: '780', rxFilter: '788', readDtcCmd: '1902FF'),
    ],
    VehicleBrandProfile.bmw: [
      UdsTargetConfig(name: 'BMW ACSM Airbag', txHeader: '6F1', rxFilter: '601', readDtcCmd: '19020C', sessionCmd: '1003'),
      UdsTargetConfig(name: 'BMW SRS Alt', txHeader: '780', rxFilter: '788', readDtcCmd: '1902FF'),
    ],
    VehicleBrandProfile.vag: [
      UdsTargetConfig(name: 'VAG Airbag (15)', txHeader: '715', rxFilter: '77F', readDtcCmd: '19028F'),
    ],
    VehicleBrandProfile.mercedes: [
      UdsTargetConfig(name: 'Mercedes SRS Airbag', txHeader: '780', rxFilter: '788', readDtcCmd: '1902FF'),
    ],
    VehicleBrandProfile.hyundaiKia: [
      UdsTargetConfig(name: 'Hyundai/Kia ACU Airbag', txHeader: '7D2', rxFilter: '7DA', readDtcCmd: '190209'),
    ],
    VehicleBrandProfile.fordMazda: [
      UdsTargetConfig(name: 'Ford/Mazda RCM Airbag', txHeader: '737', rxFilter: '73F', readDtcCmd: '19028F'),
    ],
    VehicleBrandProfile.subaru: [
      UdsTargetConfig(name: 'Subaru SRS Airbag', txHeader: '780', rxFilter: '788', readDtcCmd: '1902FF'),
    ],
    VehicleBrandProfile.nissan: [
      UdsTargetConfig(name: 'Nissan/Infiniti SRS', txHeader: '752', rxFilter: '772', readDtcCmd: '1902FF'),
    ],
    VehicleBrandProfile.honda: [
      UdsTargetConfig(
        name: 'Honda/Acura SRS (29-bit)',
        canPriority: '18',
        txHeader: 'DA58F1',
        rxFilter: '18DAF158',
        readDtcCmd: '1902FF',
        is29Bit: true,
      ),
      UdsTargetConfig(name: 'Honda/Acura SRS (11-bit)', txHeader: '780', rxFilter: '788', readDtcCmd: '1902FF'),
    ],
  };
}
