enum DtcType {
  stored, // Mode 03
  pending, // Mode 07
  permanent, // Mode 0A
}

enum DtcSeverity {
  critical,
  warning,
  info,
}

class DtcCode {
  final String code; // e.g. P0300
  final DtcType type;
  final DtcSeverity severity;
  final String systemEn;
  final String systemKa;
  final String titleEn;
  final String titleKa;
  final String descriptionEn;
  final String descriptionKa;
  final List<String> causesEn;
  final List<String> causesKa;

  const DtcCode({
    required this.code,
    required this.type,
    required this.severity,
    required this.systemEn,
    required this.systemKa,
    required this.titleEn,
    required this.titleKa,
    required this.descriptionEn,
    required this.descriptionKa,
    required this.causesEn,
    required this.causesKa,
  });

  String title(bool isKa) => isKa ? titleKa : titleEn;
  String description(bool isKa) => isKa ? descriptionKa : descriptionEn;
  String system(bool isKa) => isKa ? systemKa : systemEn;
  List<String> causes(bool isKa) => isKa ? causesKa : causesEn;

  String typeLabel(bool isKa) {
    switch (type) {
      case DtcType.stored:
        return isKa ? 'შენახული (Mode 03)' : 'Stored (Mode 03)';
      case DtcType.pending:
        return isKa ? 'მიმდინარე (Mode 07)' : 'Pending (Mode 07)';
      case DtcType.permanent:
        return isKa ? 'მუდმივი (Mode 0A)' : 'Permanent (Mode 0A)';
    }
  }
}

class ReadinessMonitor {
  final String nameEn;
  final String nameKa;
  final bool supported;
  final bool ready;

  const ReadinessMonitor({
    required this.nameEn,
    required this.nameKa,
    required this.supported,
    required this.ready,
  });

  String name(bool isKa) => isKa ? nameKa : nameEn;
}
