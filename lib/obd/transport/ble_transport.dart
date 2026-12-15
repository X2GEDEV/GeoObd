import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/connection_device.dart';
import 'obd_transport.dart';

/// Cross-platform BLE 4.0/5.0 ELM327 transport for Android & iOS.
/// Automatically discovers standard OBD2 GATT profiles:
/// - FFF0 (Vgate iCar Pro, Veepeak BLE+, ELM327 BLE)
/// - FFE0 (HM-10 / JDY-08 BLE adapters)
/// - 18F0 (OBDLink CX / newer Vgate BLE)
/// - Nordic UART (6E400001-...)
class BleObdTransport implements ObdTransport {
  static const List<String> _knownServiceUuids = [
    'fff0',
    'ffe0',
    '18f0',
    'e7810a71-73ae-499d-8c15-faa9aef0c3f2',
    '6e400001-b5a3-f393-e0a9-e50e24dcca9e',
  ];

  final _dataController = StreamController<String>.broadcast();
  final _stateController = StreamController<bool>.broadcast();

  BluetoothDevice? _device;
  BluetoothCharacteristic? _writeChar;
  BluetoothCharacteristic? _notifyChar;
  StreamSubscription<List<int>>? _notifySub;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  bool _connected = false;

  @override
  AdapterTransportType get transportType => AdapterTransportType.ble;

  @override
  bool get isConnected => _connected;

  @override
  Stream<String> get incomingData => _dataController.stream;

  @override
  Stream<bool> get connectionStateStream => _stateController.stream;

  static bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Requests OS Bluetooth permissions and scans for nearby BLE OBD2 adapters.
  static Future<List<ObdDeviceInfo>> scanAdapters({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    if (_isAndroid) {
      await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();
    }

    final state = await FlutterBluePlus.adapterState.first;
    if (state != BluetoothAdapterState.on) {
      throw Exception('Bluetooth is turned off. Please enable Bluetooth.');
    }

    final found = <String, ObdDeviceInfo>{};
    final sub = FlutterBluePlus.onScanResults.listen((results) {
      for (final r in results) {
        final name = r.device.platformName.isNotEmpty
            ? r.device.platformName
            : r.advertisementData.advName;
        if (name.isEmpty) continue;
        final id = r.device.remoteId.str;
        final isLikelyObd = _isLikelyObdName(name);
        found[id] = ObdDeviceInfo(
          id: id,
          name: name,
          subtitle: isLikelyObd
              ? 'OBD2 BLE • RSSI ${r.rssi} dBm'
              : 'BLE • RSSI ${r.rssi} dBm',
          type: AdapterTransportType.ble,
          rssi: r.rssi,
        );
      }
    });

    try {
      await FlutterBluePlus.startScan(timeout: timeout);
      await Future<void>.delayed(timeout + const Duration(milliseconds: 300));
    } finally {
      await FlutterBluePlus.stopScan();
      await sub.cancel();
    }

    final list = found.values.toList()
      ..sort((a, b) {
        final aObd = _isLikelyObdName(a.name) ? 0 : 1;
        final bObd = _isLikelyObdName(b.name) ? 0 : 1;
        if (aObd != bObd) return aObd.compareTo(bObd);
        return (b.rssi ?? -100).compareTo(a.rssi ?? -100);
      });
    return list;
  }

  static bool _isLikelyObdName(String name) {
    final u = name.toUpperCase();
    return u.contains('OBD') ||
        u.contains('ELM') ||
        u.contains('VGATE') ||
        u.contains('VEEPEAK') ||
        u.contains('ICAR') ||
        u.contains('V-LINK') ||
        u.contains('CARISTA') ||
        u.contains('KONNWEI') ||
        u.contains('IOS-VLINK');
  }

  @override
  Future<void> connect(ObdDeviceInfo deviceInfo) async {
    await disconnect();
    final device = BluetoothDevice.fromId(deviceInfo.id);
    _device = device;

    await device.connect(
      license: License.free,
      timeout: const Duration(seconds: 12),
      autoConnect: false,
    );

    if (_isAndroid) {
      try {
        await device.requestMtu(247);
      } catch (_) {}
    }

    final services = await device.discoverServices();
    _selectObdCharacteristics(services);

    if (_writeChar == null || _notifyChar == null) {
      await device.disconnect();
      throw Exception(
        'Compatible ELM327 BLE GATT service (FFF0/FFE0/18F0/NUS) not found on ${deviceInfo.name}.',
      );
    }

    await _notifyChar!.setNotifyValue(true);
    _notifySub = _notifyChar!.onValueReceived.listen((bytes) {
      if (bytes.isEmpty) return;
      final text = utf8.decode(bytes, allowMalformed: true);
      _dataController.add(text);
    });

    _connSub = device.connectionState.listen((state) {
      if (state == BluetoothConnectionState.disconnected && _connected) {
        _connected = false;
        _stateController.add(false);
      }
    });

    _connected = true;
    _stateController.add(true);
  }

  void _selectObdCharacteristics(List<BluetoothService> services) {
    _writeChar = null;
    _notifyChar = null;

    // 1. Prefer well-known ELM327 BLE services
    for (final svc in services) {
      final svcUuid = svc.uuid.str.toLowerCase();
      final matchesKnown = _knownServiceUuids.any((u) => svcUuid.contains(u));
      if (!matchesKnown) continue;
      _assignCharacteristicsFromService(svc);
      if (_writeChar != null && _notifyChar != null) return;
    }

    // 2. Fallback: scan any custom service with both write and notify/indicate
    for (final svc in services) {
      final svcUuid = svc.uuid.str.toLowerCase();
      if (svcUuid == '1800' || svcUuid == '1801' || svcUuid == '180a') continue;
      _assignCharacteristicsFromService(svc);
      if (_writeChar != null && _notifyChar != null) return;
    }
  }

  void _assignCharacteristicsFromService(BluetoothService svc) {
    BluetoothCharacteristic? writer;
    BluetoothCharacteristic? notifier;
    for (final ch in svc.characteristics) {
      final p = ch.properties;
      if (p.notify || p.indicate) {
        notifier ??= ch;
      }
      if (p.write || p.writeWithoutResponse) {
        writer ??= ch;
      }
    }
    if (writer != null && notifier != null) {
      _writeChar = writer;
      _notifyChar = notifier;
    }
  }

  @override
  Future<void> write(String command) async {
    if (!_connected || _writeChar == null) {
      throw StateError('BLE OBD transport is not connected');
    }
    final bytes = ascii.encode(command);
    final preferNoResponse = _writeChar!.properties.writeWithoutResponse &&
        !_writeChar!.properties.write;
    await _writeChar!.write(bytes, withoutResponse: preferNoResponse);
  }

  @override
  Future<void> disconnect() async {
    _connected = false;
    await _notifySub?.cancel();
    await _connSub?.cancel();
    _notifySub = null;
    _connSub = null;
    try {
      await _device?.disconnect();
    } catch (_) {}
    _device = null;
    _writeChar = null;
    _notifyChar = null;
    _stateController.add(false);
  }

  @override
  void dispose() {
    disconnect();
    _dataController.close();
    _stateController.close();
  }
}
