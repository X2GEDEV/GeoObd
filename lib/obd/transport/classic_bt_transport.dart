import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/connection_device.dart';
import 'obd_transport.dart';

/// Android-only Bluetooth Classic (SPP / RFCOMM) transport bridged cleanly
/// through native Kotlin [BluetoothClassicManager] (zero legacy plugin issues).
class ClassicBtObdTransport implements ObdTransport {
  static const _methodChannel = MethodChannel('com.apexobd.scanner/bt_classic');
  static const _eventChannel = EventChannel('com.apexobd.scanner/bt_classic_stream');

  final _dataController = StreamController<String>.broadcast();
  final _stateController = StreamController<bool>.broadcast();

  StreamSubscription<dynamic>? _eventSub;
  bool _connected = false;

  static bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  AdapterTransportType get transportType => AdapterTransportType.bluetoothClassic;

  @override
  bool get isConnected => _connected;

  @override
  Stream<String> get incomingData => _dataController.stream;

  @override
  Stream<bool> get connectionStateStream => _stateController.stream;

  static Future<List<ObdDeviceInfo>> getPairedDevices() async {
    if (!isSupportedPlatform) return const [];

    await [
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
    ].request();

    final rawList = await _methodChannel.invokeMethod<List<dynamic>>('getBondedDevices');
    if (rawList == null) return const [];

    return rawList.map((item) {
      final map = Map<String, dynamic>.from(item as Map);
      final name = (map['name'] ?? 'Bluetooth OBD').toString();
      final address = (map['address'] ?? '').toString();
      return ObdDeviceInfo(
        id: address,
        name: name,
        subtitle: 'SPP • $address',
        type: AdapterTransportType.bluetoothClassic,
      );
    }).toList();
  }

  @override
  Future<void> connect(ObdDeviceInfo device) async {
    if (!isSupportedPlatform) {
      throw UnsupportedError('Bluetooth Classic SPP is only available on Android.');
    }
    await disconnect();

    _eventSub = _eventChannel.receiveBroadcastStream().listen(
      (event) {
        if (event is String && event.isNotEmpty) {
          _dataController.add(event);
        }
      },
      onError: (_) {
        if (_connected) {
          _connected = false;
          _stateController.add(false);
        }
      },
    );

    await _methodChannel.invokeMethod<bool>('connect', {'address': device.id});
    _connected = true;
    _stateController.add(true);
  }

  @override
  Future<void> write(String command) async {
    if (!_connected) {
      throw StateError('Bluetooth Classic SPP is not connected');
    }
    await _methodChannel.invokeMethod<bool>('write', {'data': command});
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    await _eventSub?.cancel();
    _eventSub = null;
    if (isSupportedPlatform) {
      try {
        await _methodChannel.invokeMethod<bool>('disconnect');
      } catch (_) {}
    }
    _stateController.add(false);
  }

  @override
  void dispose() {
    disconnect();
    _dataController.close();
    _stateController.close();
  }
}
