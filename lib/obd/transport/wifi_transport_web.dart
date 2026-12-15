import 'dart:async';

import '../models/connection_device.dart';
import 'obd_transport.dart';

/// Web fallback stub (browsers cannot open raw TCP sockets to 192.168.0.10:35000).
class WifiObdTransport implements ObdTransport {
  final _dataController = StreamController<String>.broadcast();
  final _stateController = StreamController<bool>.broadcast();

  @override
  AdapterTransportType get transportType => AdapterTransportType.wifi;

  @override
  bool get isConnected => false;

  @override
  Stream<String> get incomingData => _dataController.stream;

  @override
  Stream<bool> get connectionStateStream => _stateController.stream;

  static const List<ObdDeviceInfo> presets = [
    ObdDeviceInfo(
      id: 'wifi_192_168_0_10_35000',
      name: 'ELM327 Wi-Fi (Standard)',
      subtitle: '192.168.0.10 : 35000 (Android/iOS only)',
      type: AdapterTransportType.wifi,
      host: '192.168.0.10',
      port: 35000,
    ),
  ];

  @override
  Future<void> connect(ObdDeviceInfo device) async {
    throw UnsupportedError(
      'Raw TCP Wi-Fi ELM327 requires Android or iOS. Use Demo Simulator on Web.',
    );
  }

  @override
  Future<void> write(String command) async {}

  @override
  Future<void> disconnect() async {}

  @override
  void dispose() {
    _dataController.close();
    _stateController.close();
  }
}
