enum AdapterTransportType {
  ble,
  wifi,
  bluetoothClassic,
  demo,
}

enum ObdConnectionStatus {
  disconnected,
  connecting,
  initializing,
  connected,
  error,
}

class ObdDeviceInfo {
  final String id;
  final String name;
  final String subtitle;
  final AdapterTransportType type;
  final int? rssi;
  final String? host;
  final int? port;

  const ObdDeviceInfo({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.type,
    this.rssi,
    this.host,
    this.port,
  });
}

enum DemoScenario {
  idle,
  cityDrive,
  highwayCruise,
  sportAttack,
}

extension DemoScenarioExt on DemoScenario {
  String label(bool isKa) {
    switch (this) {
      case DemoScenario.idle:
        return isKa ? 'უქმე სვლა (Idle)' : 'Idle Warm-Up';
      case DemoScenario.cityDrive:
        return isKa ? 'ქალაქის რეჟიმი' : 'City Drive';
      case DemoScenario.highwayCruise:
        return isKa ? 'ტრასა (კრუიზი)' : 'Highway Cruise';
      case DemoScenario.sportAttack:
        return isKa ? 'სპორტული აჩქარება' : 'Sport / Track Pull';
    }
  }
}
