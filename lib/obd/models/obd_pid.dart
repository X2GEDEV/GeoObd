enum PidCategory {
  engine,
  fuel,
  airBoost,
  emissions,
  temperature,
  electrical,
  trip,
}

enum PidPriority {
  fast, // Polled every cycle (RPM, Speed, Boost, Throttle)
  medium, // Polled every 3rd cycle (Load, MAF, Timing, STFT)
  slow, // Polled every 8th cycle (Coolant, Oil, Battery, Fuel Level)
}

class ObdPidDefinition {
  final String id; // e.g. '010C' or 'ATRV' or 'CALC_BOOST'
  final String command; // Command sent to ELM327 (empty if derived)
  final String nameEn;
  final String nameKa;
  final String shortName;
  final String unit;
  final double min;
  final double max;
  final double? warnThreshold;
  final double? dangerThreshold;
  final int decimals;
  final PidCategory category;
  final PidPriority priority;
  final bool isDerived;
  final double Function(List<int> bytes)? decode;

  const ObdPidDefinition({
    required this.id,
    required this.command,
    required this.nameEn,
    required this.nameKa,
    required this.shortName,
    required this.unit,
    required this.min,
    required this.max,
    this.warnThreshold,
    this.dangerThreshold,
    this.decimals = 0,
    required this.category,
    this.priority = PidPriority.medium,
    this.isDerived = false,
    this.decode,
  });

  String name(bool isKa) => isKa ? nameKa : nameEn;
}

class TelemetryPoint {
  final DateTime timestamp;
  final double value;

  const TelemetryPoint(this.timestamp, this.value);
}

class LiveSensorState {
  final ObdPidDefinition definition;
  final double? value;
  final double? minSeen;
  final double? maxSeen;
  final DateTime? updatedAt;
  final List<TelemetryPoint> history;

  const LiveSensorState({
    required this.definition,
    this.value,
    this.minSeen,
    this.maxSeen,
    this.updatedAt,
    this.history = const [],
  });

  LiveSensorState withValue(double newValue, {int maxHistory = 90}) {
    final now = DateTime.now();
    final updatedHistory = List<TelemetryPoint>.from(history)
      ..add(TelemetryPoint(now, newValue));
    if (updatedHistory.length > maxHistory) {
      updatedHistory.removeRange(0, updatedHistory.length - maxHistory);
    }
    return LiveSensorState(
      definition: definition,
      value: newValue,
      minSeen: minSeen == null ? newValue : (newValue < minSeen! ? newValue : minSeen),
      maxSeen: maxSeen == null ? newValue : (newValue > maxSeen! ? newValue : maxSeen),
      updatedAt: now,
      history: updatedHistory,
    );
  }

  LiveSensorState cleared() {
    return LiveSensorState(definition: definition);
  }
}
