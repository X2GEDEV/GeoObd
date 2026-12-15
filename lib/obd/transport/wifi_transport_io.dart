import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/connection_device.dart';
import 'obd_transport.dart';

/// Cross-platform Wi-Fi ELM327 TCP transport (Android, iOS & Desktop).
/// Standard ELM327 Wi-Fi adapters listen on 192.168.0.10:35000.
class WifiObdTransport implements ObdTransport {
  final _dataController = StreamController<String>.broadcast();
  final _stateController = StreamController<bool>.broadcast();

  Socket? _socket;
  StreamSubscription<List<int>>? _socketSub;
  bool _connected = false;

  @override
  AdapterTransportType get transportType => AdapterTransportType.wifi;

  @override
  bool get isConnected => _connected;

  @override
  Stream<String> get incomingData => _dataController.stream;

  @override
  Stream<bool> get connectionStateStream => _stateController.stream;

  static const List<ObdDeviceInfo> presets = [
    ObdDeviceInfo(
      id: 'wifi_192_168_0_10_35000',
      name: 'ELM327 Wi-Fi (Standard)',
      subtitle: '192.168.0.10 : 35000',
      type: AdapterTransportType.wifi,
      host: '192.168.0.10',
      port: 35000,
    ),
    ObdDeviceInfo(
      id: 'wifi_192_168_0_11_35000',
      name: 'Vgate iCar Wi-Fi',
      subtitle: '192.168.0.11 : 35000',
      type: AdapterTransportType.wifi,
      host: '192.168.0.11',
      port: 35000,
    ),
    ObdDeviceInfo(
      id: 'wifi_192_168_4_1_23',
      name: 'ESP32 / Generic Wi-Fi OBD',
      subtitle: '192.168.4.1 : 23',
      type: AdapterTransportType.wifi,
      host: '192.168.4.1',
      port: 23,
    ),
  ];

  @override
  Future<void> connect(ObdDeviceInfo device) async {
    await disconnect();
    final host = device.host ?? '192.168.0.10';
    final port = device.port ?? 35000;

    final socket = await Socket.connect(
      host,
      port,
      timeout: const Duration(seconds: 6),
    );
    socket.setOption(SocketOption.tcpNoDelay, true);
    _socket = socket;

    _socketSub = socket.listen(
      (bytes) {
        final chunk = utf8.decode(bytes, allowMalformed: true);
        _dataController.add(chunk);
      },
      onError: (_) {
        _handleDisconnect();
      },
      onDone: () {
        _handleDisconnect();
      },
      cancelOnError: true,
    );

    _connected = true;
    _stateController.add(true);
  }

  void _handleDisconnect() {
    if (!_connected) return;
    _connected = false;
    _stateController.add(false);
  }

  @override
  Future<void> write(String command) async {
    if (!_connected || _socket == null) {
      throw StateError('Wi-Fi OBD socket is not connected');
    }
    _socket!.add(ascii.encode(command));
    await _socket!.flush();
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    await _socketSub?.cancel();
    _socketSub = null;
    try {
      await _socket?.close();
      _socket?.destroy();
    } catch (_) {}
    _socket = null;
    _stateController.add(false);
  }

  @override
  void dispose() {
    disconnect();
    _dataController.close();
    _stateController.close();
  }
}
