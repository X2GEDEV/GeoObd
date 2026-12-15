import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/unit_converter.dart';
import '../obd/models/connection_device.dart';
import '../obd/models/dtc_code.dart';
import '../obd/models/obd_pid.dart';
import '../obd/models/vehicle_info.dart';
import '../obd/protocol/elm327_controller.dart';
import '../obd/protocol/obd_pid_registry.dart';
import '../obd/protocol/uds_module_profiles.dart';
import '../obd/services/vin_decoder_service.dart';
import '../obd/transport/ble_transport.dart';
import '../obd/transport/classic_bt_transport.dart';
import '../obd/transport/demo_transport.dart';
import '../obd/transport/obd_transport.dart';
import '../obd/transport/wifi_transport.dart';

enum AccelTimerState { idle, armed, running, finished }

class AccelRunRecord {
  final DateTime timestamp;
  final double seconds;
  final double targetSpeedKmh;

  const AccelRunRecord({
    required this.timestamp,
    required this.seconds,
    required this.targetSpeedKmh,
  });
}

class ScanHistoryEntry {
  final DateTime timestamp;
  final String vehicleName;
  final List<String> dtcCodes;
  final String adapterName;

  const ScanHistoryEntry({
    required this.timestamp,
    required this.vehicleName,
    required this.dtcCodes,
    required this.adapterName,
  });
}

class ObdProvider extends ChangeNotifier {
  // User Preferences
  AppLanguage _language = AppLanguage.ka;
  UnitSystem _unitSystem = UnitSystem.metric;
  CockpitAccent _accent = CockpitAccent.geoPurple;
  bool _chartPaused = false;

  // Vehicle Profile (auto-populated from OBD2 VIN or manually edited)
  String _vehicleTitle = 'Alfa Romeo Giulia';
  String _vehicleSubtitle = '2017 • 2.0T • ბენზინი';
  VehicleBodyType _vehicleBodyType = VehicleBodyType.sedan;
  Uint8List? _customCarPhotoBytes;
  bool _isDecodingVin = false;
  DecodedVehicle? _lastDecodedVehicle;

  // Auto-blacklisted PIDs that returned NO DATA/TIMEOUT twice (prevents Live Data lag/freeze!)
  final Map<String, int> _pidFailureCounts = {};
  final Set<String> _blacklistedPids = {};

  // Scan History
  final List<ScanHistoryEntry> _scanHistory = [];

  // Connection & Protocol State
  ObdConnectionStatus _status = ObdConnectionStatus.disconnected;
  String? _lastError;
  ObdDeviceInfo? _activeDevice;
  ObdTransport? _transport;
  Elm327Controller? _controller;
  StreamSubscription<bool>? _connStateSub;
  VehicleInfo _vehicleInfo = const VehicleInfo();

  // Discovery lists
  bool _isScanningDevices = false;
  List<ObdDeviceInfo> _bleDevices = [];
  List<ObdDeviceInfo> _classicDevices = [];

  // Demo mode controls
  DemoScenario _demoScenario = DemoScenario.cityDrive;

  // Live Telemetry State
  final Map<String, LiveSensorState> _sensors = {
    for (final pid in ObdPidRegistry.all) pid.id: LiveSensorState(definition: pid),
  };
  final List<String> _pinnedChartPids = ['010C', '010D', 'CALC_BOOST'];
  bool _pollingActive = false;
  bool _pollingPaused = false;
  int _pollCycle = 0;

  // Diagnostics State (Engine ECU + ABS/ESP + Airbag/SRS)
  bool _isScanningDtcs = false;
  List<DtcCode> _dtcs = [];
  List<DtcCode> _absDtcs = [];
  List<DtcCode> _airbagDtcs = [];
  String? _absRespondedHeader;
  String? _airbagRespondedHeader;
  String? _udsNotice;
  VehicleBrandProfile _brandProfile = VehicleBrandProfile.autoScan;
  Map<String, double> _freezeFrame = {};
  List<ReadinessMonitor> _readinessMonitors = [];

  // 0-100 km/h (0-60 mph) Performance Timer State
  AccelTimerState _accelState = AccelTimerState.idle;
  DateTime? _accelStartTime;
  double _accelElapsedSec = 0.0;
  final List<AccelRunRecord> _accelHistory = [];

  ObdProvider() {
    _loadPreferences();
  }

  // --- Getters ---
  AppLanguage get language => _language;
  AppStrings get strings => AppStrings(_language);
  bool get isKa => _language == AppLanguage.ka;
  UnitSystem get unitSystem => _unitSystem;
  CockpitAccent get accent => _accent;
  bool get chartPaused => _chartPaused;
  String get vehicleTitle => _vehicleTitle;
  String get vehicleSubtitle => _vehicleSubtitle;
  VehicleBodyType get vehicleBodyType => _vehicleBodyType;
  Uint8List? get customCarPhotoBytes => _customCarPhotoBytes;
  bool get isDecodingVin => _isDecodingVin;
  DecodedVehicle? get lastDecodedVehicle => _lastDecodedVehicle;
  List<ScanHistoryEntry> get scanHistory => List.unmodifiable(_scanHistory);

  Future<void> updateVehicleProfile({
    required String title,
    required String subtitle,
    VehicleBodyType? bodyType,
  }) async {
    _vehicleTitle = title.trim().isEmpty ? 'BMW 3 Series (F30)' : title.trim();
    _vehicleSubtitle = subtitle.trim().isEmpty ? '2014 • 2.0L • ბენზინი' : subtitle.trim();
    if (bodyType != null) _vehicleBodyType = bodyType;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('vehicle_title', _vehicleTitle);
      await prefs.setString('vehicle_subtitle', _vehicleSubtitle);
      await prefs.setInt('vehicle_body', _vehicleBodyType.index);
    } catch (_) {}
  }

  Future<void> setCustomCarPhoto(Uint8List? bytes) async {
    _customCarPhotoBytes = bytes;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (bytes == null) {
        await prefs.remove('vehicle_photo_b64');
      } else {
        await prefs.setString('vehicle_photo_b64', base64Encode(bytes));
      }
    } catch (_) {}
  }

  /// Automatically decodes a 17-char VIN via NHTSA vPIC API (+ offline fallback)
  /// and updates the home car card name, year/engine/fuel, and studio body silhouette.
  Future<DecodedVehicle?> decodeAndApplyVin(String vin) async {
    final cleaned = vin.trim().toUpperCase();
    if (cleaned.length != 17) return null;
    _isDecodingVin = true;
    notifyListeners();
    try {
      final decoded = await VinDecoderService.decode(cleaned);
      if (decoded != null) {
        _lastDecodedVehicle = decoded;
        _vehicleInfo = _vehicleInfo.copyWith(vin: decoded.vin);
        await updateVehicleProfile(
          title: decoded.title,
          subtitle: decoded.subtitle(isKa),
          bodyType: decoded.bodyType,
        );
      }
      return decoded;
    } finally {
      _isDecodingVin = false;
      notifyListeners();
    }
  }

  ObdConnectionStatus get status => _status;
  bool get isConnected => _status == ObdConnectionStatus.connected;
  bool get isBusyConnecting =>
      _status == ObdConnectionStatus.connecting ||
      _status == ObdConnectionStatus.initializing;
  String? get lastError => _lastError;
  ObdDeviceInfo? get activeDevice => _activeDevice;
  VehicleInfo get vehicleInfo => _vehicleInfo;
  int get latencyMs => _controller?.lastLatencyMs ?? 0;
  List<TerminalEntry> get terminalLog => _controller?.terminalLog ?? const [];

  bool get isScanningDevices => _isScanningDevices;
  List<ObdDeviceInfo> get bleDevices => _bleDevices;
  List<ObdDeviceInfo> get classicDevices => _classicDevices;
  DemoScenario get demoScenario => _demoScenario;

  Map<String, LiveSensorState> get sensors => _sensors;
  List<String> get pinnedChartPids => List.unmodifiable(_pinnedChartPids);

  bool get isScanningDtcs => _isScanningDtcs;
  List<DtcCode> get dtcs => List.unmodifiable(_dtcs);
  List<DtcCode> get absDtcs => List.unmodifiable(_absDtcs);
  List<DtcCode> get airbagDtcs => List.unmodifiable(_airbagDtcs);
  String? get absRespondedHeader => _absRespondedHeader;
  String? get airbagRespondedHeader => _airbagRespondedHeader;
  String? get udsNotice => _udsNotice;
  VehicleBrandProfile get brandProfile => _brandProfile;
  Map<String, double> get freezeFrame => Map.unmodifiable(_freezeFrame);
  List<ReadinessMonitor> get readinessMonitors => List.unmodifiable(_readinessMonitors);

  void setBrandProfile(VehicleBrandProfile profile) {
    _brandProfile = profile;
    notifyListeners();
  }

  List<DtcCode> dtcsForModule(DiagnosticModule module) {
    switch (module) {
      case DiagnosticModule.engine:
        return dtcs;
      case DiagnosticModule.abs:
        return absDtcs;
      case DiagnosticModule.airbag:
        return airbagDtcs;
    }
  }

  AccelTimerState get accelState => _accelState;
  double get accelElapsedSec => _accelElapsedSec;
  List<AccelRunRecord> get accelHistory => List.unmodifiable(_accelHistory);
  double? get bestAccelSec {
    if (_accelHistory.isEmpty) return null;
    return _accelHistory.map((e) => e.seconds).reduce((a, b) => a < b ? a : b);
  }

  double sensorValue(String id, {double fallback = 0.0}) {
    return _sensors[id]?.value ?? fallback;
  }

  // --- Preferences ---
  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final langIdx = prefs.getInt('app_lang') ?? 0;
      final unitIdx = prefs.getInt('unit_sys') ?? 0;
      final accentIdx = prefs.getInt('cockpit_accent') ?? 0;

      _language = AppLanguage.values[langIdx.clamp(0, AppLanguage.values.length - 1)];
      _unitSystem = UnitSystem.values[unitIdx.clamp(0, UnitSystem.values.length - 1)];
      _accent = CockpitAccent.values[accentIdx.clamp(0, CockpitAccent.values.length - 1)];
      _vehicleTitle = prefs.getString('vehicle_title') ?? _vehicleTitle;
      _vehicleSubtitle = prefs.getString('vehicle_subtitle') ?? _vehicleSubtitle;
      final bodyIdx = prefs.getInt('vehicle_body') ?? 0;
      _vehicleBodyType =
          VehicleBodyType.values[bodyIdx.clamp(0, VehicleBodyType.values.length - 1)];
      final photoB64 = prefs.getString('vehicle_photo_b64');
      if (photoB64 != null && photoB64.isNotEmpty) {
        try {
          _customCarPhotoBytes = base64Decode(photoB64);
        } catch (_) {}
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> setLanguage(AppLanguage lang) async {
    _language = lang;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('app_lang', lang.index);
  }

  Future<void> setUnitSystem(UnitSystem system) async {
    _unitSystem = system;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('unit_sys', system.index);
  }

  Future<void> setAccent(CockpitAccent accent) async {
    _accent = accent;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('cockpit_accent', accent.index);
  }

  void toggleChartPaused() {
    _chartPaused = !_chartPaused;
    notifyListeners();
  }

  void toggleChartPid(String pidId) {
    if (_pinnedChartPids.contains(pidId)) {
      if (_pinnedChartPids.length > 1) {
        _pinnedChartPids.remove(pidId);
      }
    } else {
      if (_pinnedChartPids.length >= 3) {
        _pinnedChartPids.removeAt(0);
      }
      _pinnedChartPids.add(pidId);
    }
    notifyListeners();
  }

  // --- Discovery ---
  Future<void> scanBleDevices() async {
    _isScanningDevices = true;
    _lastError = null;
    notifyListeners();
    try {
      _bleDevices = await BleObdTransport.scanAdapters();
    } catch (e) {
      _lastError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isScanningDevices = false;
      notifyListeners();
    }
  }

  Future<void> loadClassicPairedDevices() async {
    if (!ClassicBtObdTransport.isSupportedPlatform) return;
    _isScanningDevices = true;
    _lastError = null;
    notifyListeners();
    try {
      _classicDevices = await ClassicBtObdTransport.getPairedDevices();
    } catch (e) {
      _lastError = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isScanningDevices = false;
      notifyListeners();
    }
  }

  // --- Connection Lifecycle ---
  Future<void> connectToDevice(ObdDeviceInfo device) async {
    await disconnect();

    _status = ObdConnectionStatus.connecting;
    _lastError = null;
    _activeDevice = device;
    _pidFailureCounts.clear();
    _blacklistedPids.clear();
    notifyListeners();

    try {
      final transport = _createTransport(device.type);
      _transport = transport;
      if (transport is DemoObdTransport) {
        transport.scenario = _demoScenario;
      }

      await transport.connect(device);

      _connStateSub = transport.connectionStateStream.listen((connected) {
        if (!connected && _status == ObdConnectionStatus.connected) {
          _handleUnexpectedDisconnect();
        }
      });

      _status = ObdConnectionStatus.initializing;
      notifyListeners();

      final controller = Elm327Controller(transport);
      _controller = controller;

      final info = await controller.initializeAdapter();
      _vehicleInfo = info;
      _status = ObdConnectionStatus.connected;

      try {
        await WakelockPlus.enable();
      } catch (_) {}

      // Seed initial readiness & voltage
      if (info.adapterVoltage != null) {
        _updateSensor('0142', info.adapterVoltage!);
      }
      notifyListeners();

      // Automatically decode vehicle Make/Model/Year/Fuel/Body from ECU VIN!
      if (info.vin != null && info.vin!.length == 17) {
        unawaited(decodeAndApplyVin(info.vin!));
      }

      _startPollingLoop();
    } catch (e) {
      _lastError = e.toString().replaceFirst('Exception: ', '');
      _status = ObdConnectionStatus.error;
      await _cleanupTransport();
      notifyListeners();
    }
  }

  Future<void> connectDemo({DemoScenario? scenario}) async {
    if (scenario != null) _demoScenario = scenario;
    await connectToDevice(DemoObdTransport.demoDevice);
  }

  void setDemoScenario(DemoScenario scenario) {
    _demoScenario = scenario;
    if (_transport is DemoObdTransport) {
      (_transport as DemoObdTransport).scenario = scenario;
    }
    notifyListeners();
  }

  void injectDemoFaults() {
    if (_transport is DemoObdTransport) {
      (_transport as DemoObdTransport).injectSampleFaults();
      scanDtcs();
    }
  }

  ObdTransport _createTransport(AdapterTransportType type) {
    switch (type) {
      case AdapterTransportType.ble:
        return BleObdTransport();
      case AdapterTransportType.wifi:
        return WifiObdTransport();
      case AdapterTransportType.bluetoothClassic:
        return ClassicBtObdTransport();
      case AdapterTransportType.demo:
        return DemoObdTransport();
    }
  }

  void _handleUnexpectedDisconnect() {
    _pollingActive = false;
    _status = ObdConnectionStatus.disconnected;
    _lastError = isKa ? 'კავშირი ადაპტერთან გაწყდა' : 'Connection to adapter lost';
    notifyListeners();
  }

  Future<void> disconnect() async {
    _pollingActive = false;
    _pollingPaused = false;
    await _cleanupTransport();
    _status = ObdConnectionStatus.disconnected;
    _activeDevice = null;
    try {
      await WakelockPlus.disable();
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _cleanupTransport() async {
    await _connStateSub?.cancel();
    _connStateSub = null;
    _controller?.dispose();
    _controller = null;
    try {
      await _transport?.disconnect();
      _transport?.dispose();
    } catch (_) {}
    _transport = null;
  }

  // --- Tiered Live Telemetry Polling Loop ---
  Future<void> _startPollingLoop() async {
    if (_pollingActive) return;
    _pollingActive = true;
    _pollCycle = 0;

    final fastPids = ObdPidRegistry.all
        .where((p) => !p.isDerived && p.priority == PidPriority.fast)
        .toList();
    final mediumPids = ObdPidRegistry.all
        .where((p) => !p.isDerived && p.priority == PidPriority.medium)
        .toList();
    final slowPids = ObdPidRegistry.all
        .where((p) => !p.isDerived && p.priority == PidPriority.slow)
        .toList();

    while (_pollingActive && isConnected && _controller != null) {
      if (_pollingPaused) {
        await Future<void>.delayed(const Duration(milliseconds: 120));
        continue;
      }

      try {
        // 1. Always poll core fast PIDs (RPM, Speed, MAP, Throttle) and update UI immediately!
        for (final pid in fastPids) {
          if (!_pollingActive || _pollingPaused) break;
          if (!_shouldQueryPid(pid.id)) continue;
          final val = await _pollSinglePid(pid);
          if (val != null) {
            _updateSensor(pid.id, val);
            _computeDerivedMetrics();
            _updateAccelerationTimer();
            notifyListeners();
          }
        }

        // 2. Medium PIDs: poll only 1 per cycle so gauges stay fluid and never freeze!
        final activeMedium = mediumPids.where((p) => _shouldQueryPid(p.id)).toList();
        if (activeMedium.isNotEmpty && !_pollingPaused) {
          final pid = activeMedium[_pollCycle % activeMedium.length];
          final val = await _pollSinglePid(pid);
          if (val != null) {
            _updateSensor(pid.id, val);
            _computeDerivedMetrics();
          }
        }

        // 3. Slow PIDs: poll 1 every 2nd cycle (coolant, voltage, oil, cat temp, etc.)
        final activeSlow = slowPids.where((p) => _shouldQueryPid(p.id)).toList();
        if (activeSlow.isNotEmpty && _pollCycle % 2 == 0 && !_pollingPaused) {
          final pid = activeSlow[(_pollCycle ~/ 2) % activeSlow.length];
          final val = await _pollSinglePid(pid);
          if (val != null) _updateSensor(pid.id, val);
        }

        // Fallback battery voltage via ELM327 ATRV if 0142 not supported
        if (_pollCycle % 12 == 0 && !_shouldQueryPid('0142') && !_pollingPaused) {
          final v = await _controller!.readAdapterVoltage();
          if (v != null) {
            _updateSensor('0142', v);
            _vehicleInfo = _vehicleInfo.copyWith(adapterVoltage: v);
          }
        }

        _computeDerivedMetrics();
        _updateAccelerationTimer();

        _pollCycle++;
        notifyListeners();
        await Future<void>.delayed(const Duration(milliseconds: 30));
      } catch (_) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    _pollingActive = false;
  }

  Future<double?> _pollSinglePid(ObdPidDefinition pid) async {
    final val = await _controller!.readPid(pid);
    if (val != null) {
      _pidFailureCounts[pid.id] = 0;
      return val;
    }
    // Auto-blacklist unsupported/non-responding PIDs after 2 misses so Live Data never stalls
    if (pid.id != '010C' && pid.id != '010D') {
      final misses = (_pidFailureCounts[pid.id] ?? 0) + 1;
      _pidFailureCounts[pid.id] = misses;
      if (misses >= 2) {
        _blacklistedPids.add(pid.id);
      }
    }
    return null;
  }

  bool _shouldQueryPid(String pidId) {
    if (_blacklistedPids.contains(pidId)) return false;
    // If ECU returned supported PIDs bitmask, respect it (always allow core 010C/010D/0105)
    if (_vehicleInfo.supportedPids.isEmpty) return true;
    if (pidId == '010C' || pidId == '010D' || pidId == '0105') return true;
    return _vehicleInfo.supportedPids.contains(pidId);
  }

  void _updateSensor(String id, double value) {
    final current = _sensors[id];
    if (current == null) return;
    if (_chartPaused) {
      _sensors[id] = LiveSensorState(
        definition: current.definition,
        value: value,
        minSeen: current.minSeen == null
            ? value
            : (value < current.minSeen! ? value : current.minSeen),
        maxSeen: current.maxSeen == null
            ? value
            : (value > current.maxSeen! ? value : current.maxSeen),
        updatedAt: DateTime.now(),
        history: current.history,
      );
    } else {
      _sensors[id] = current.withValue(value);
    }
  }

  void _computeDerivedMetrics() {
    // 1. Turbo Boost / Vacuum (bar) = (MAP - BARO) / 100
    final mapKpa = _sensors['010B']?.value;
    if (mapKpa != null) {
      final baro = _sensors['0133']?.value ?? 101.3;
      final boostBar = (mapKpa - baro) / 100.0;
      _updateSensor('CALC_BOOST', boostBar);
    }

    // 2. Instant Fuel Consumption (L/100km) & Estimated HP from MAF
    final maf = _sensors['0110']?.value;
    final speed = _sensors['010D']?.value ?? 0.0;
    if (maf != null && maf > 0.2) {
      // Gasoline stoichiometric AFR 14.7, fuel density ~745 g/L
      final litersPerHour = (maf * 3600.0) / (14.7 * 745.0);
      final lPer100 = speed >= 4.0
          ? ((litersPerHour / speed) * 100.0).clamp(0.0, 35.0)
          : litersPerHour.clamp(0.0, 15.0);
      _updateSensor('CALC_FUEL_100', lPer100);

      // Rough real-time engine power estimate (~1.25 HP per g/s of airflow on gasoline)
      _updateSensor('CALC_HP', (maf * 1.25).clamp(0.0, 600.0));
    }

    // 3. Air-Fuel Ratio (AFR) from Wideband Lambda (0124/0134) or Commanded Lambda (0144)
    final lambdaVal = _sensors['0124']?.value ??
        _sensors['0134']?.value ??
        _sensors['0144']?.value;
    if (lambdaVal != null && lambdaVal > 0.4) {
      _updateSensor('CALC_AFR', (lambdaVal * 14.7).clamp(8.0, 25.0));
    }

    // 4. Live Engine Torque (Nm) from Actual Torque % (0162) * Reference Torque (0163)
    final actTorquePct = _sensors['0162']?.value;
    final refTorqueNm = _sensors['0163']?.value;
    if (actTorquePct != null && refTorqueNm != null && refTorqueNm > 0) {
      _updateSensor(
        'CALC_TORQUE_NM',
        ((actTorquePct * refTorqueNm) / 100.0).clamp(0.0, 1200.0),
      );
    }
  }

  // --- Diagnostics (DTC Scan, Clear, Freeze Frame, Readiness, VIN) ---
  Future<void> scanDtcs() async {
    if (!isConnected || _controller == null) return;
    _isScanningDtcs = true;
    _pollingPaused = true;
    notifyListeners();

    try {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final found = await _controller!.scanAllDtcs();
      _dtcs = found;
      _scanHistory.insert(
        0,
        ScanHistoryEntry(
          timestamp: DateTime.now(),
          vehicleName: _vehicleTitle,
          dtcCodes: found.map((e) => e.code).toList(),
          adapterName: _activeDevice?.name ?? 'ELM327',
        ),
      );
      if (_scanHistory.length > 30) _scanHistory.removeLast();

      final readiness = await _controller!.readReadiness();
      if (readiness != null) {
        _readinessMonitors = readiness.monitors;
        _vehicleInfo = _vehicleInfo.copyWith(
          milOn: readiness.milOn,
          dtcCountFromMil: readiness.dtcCount,
        );
      }

      if (found.isNotEmpty) {
        _freezeFrame = await _controller!.readFreezeFrame();
      } else {
        _freezeFrame = {};
      }
    } finally {
      _isScanningDtcs = false;
      _pollingPaused = false;
      notifyListeners();
    }
  }

  Future<({bool ok, String message})> clearDtcs() async {
    if (!isConnected || _controller == null) {
      return (ok: false, message: isKa ? 'OBD2 არ არის დაკავშირებული' : 'OBD2 not connected');
    }
    _pollingPaused = true;
    notifyListeners();
    try {
      // Wait for any in-flight PID read to finish cleanly on the serial bus
      await Future<void>.delayed(const Duration(milliseconds: 350));
      final res = await _controller!.clearDtcs();
      if (!res.ok) {
        if (res.conditionsNotMet) {
          return (
            ok: false,
            message: isKa
                ? 'ECU-მ უარყო წაშლა (7F 04 22): ჩააქრეთ ძრავა და დატოვეთ მხოლოდ ზამოკი ჩართული (Ignition ON, Engine OFF)!'
                : 'ECU rejected clear (7F 04 22): Turn engine OFF with Ignition ON and try again!',
          );
        }
        return (
          ok: false,
          message: isKa
              ? 'წაშლა ვერ დადასტურდა ECU-დან (პასუხი: ${res.rawResponse.trim()}). სცადეთ ჩამქრალ ძრავზე ჩართული ზამოკით.'
              : 'ECU did not confirm clear (raw: ${res.rawResponse.trim()}). Try Ignition ON, Engine OFF.',
        );
      }

      // Wait briefly and re-verify real ECU state so UI never lies about uncleared/permanent faults
      await Future<void>.delayed(const Duration(milliseconds: 650));
      final remaining = await _controller!.scanAllDtcs();
      _dtcs = remaining;
      final readiness = await _controller!.readReadiness();
      if (readiness != null) {
        _readinessMonitors = readiness.monitors;
        _vehicleInfo = _vehicleInfo.copyWith(
          milOn: readiness.milOn,
          dtcCountFromMil: readiness.dtcCount,
        );
      } else {
        _vehicleInfo = _vehicleInfo.copyWith(milOn: false, dtcCountFromMil: remaining.length);
      }
      if (remaining.isEmpty) {
        _freezeFrame = {};
        return (
          ok: true,
          message: isKa
              ? 'შეცდომები წარმატებით წაიშალა (ECU დადასტურება: 44)!'
              : 'Trouble codes cleared and verified (ECU confirmed: 44)!',
        );
      }

      final allPermanent = remaining.every((d) => d.type == DtcType.permanent);
      return (
        ok: true,
        message: allPermanent
            ? (isKa
                ? 'წაშლა შესრულდა, მაგრამ დარჩა მუდმივი (Mode 0A) კოდი — ის თავისით ქრება რემონტის შემდეგ სიარულით.'
                : 'Clear succeeded, but Permanent (Mode 0A) code(s) remain until drive cycles complete.')
            : (isKa
                ? 'ECU-მ წაშალა კოდები, მაგრამ ${remaining.length} აქტიური გაუმართაობა მყისიერად ხელახლა დაფიქსირდა.'
                : 'ECU accepted clear, but ${remaining.length} active fault(s) immediately returned.'),
      );
    } finally {
      _pollingPaused = false;
      notifyListeners();
    }
  }

  /// Scans ABS/ESP or Airbag/SRS over CAN UDS (Service 19 02).
  Future<void> scanModuleDtcs(DiagnosticModule module) async {
    if (module == DiagnosticModule.engine) {
      await scanDtcs();
      return;
    }
    if (!isConnected || _controller == null) return;
    _isScanningDtcs = true;
    _udsNotice = null;
    _pollingPaused = true;
    notifyListeners();

    try {
      await Future<void>.delayed(const Duration(milliseconds: 140));
      final res = await _controller!.scanUdsModuleDtcs(module, _brandProfile);
      if (module == DiagnosticModule.abs) {
        _absDtcs = res.codes;
        _absRespondedHeader = res.respondedHeader;
      } else {
        _airbagDtcs = res.codes;
        _airbagRespondedHeader = res.respondedHeader;
      }

      if (!res.adapterSupportsHeaders) {
        _udsNotice = isKa
            ? 'თქვენი ELM327 ადაპტერი არ უჭერს მხარს ATSH (CAN Header) ბრძანებას. ABS/Airbag-ისთვის საჭიროა ნორმალური ELM327 v1.5 (PIC18F25K80), Vgate ან OBDLink.'
            : 'Your ELM327 clone does not support ATSH CAN headers. ABS/Airbag scanning requires a genuine ELM327 v1.5 (PIC18F25K80), Vgate, or OBDLink adapter.';
      } else if (res.respondedHeader == null) {
        _udsNotice = isKa
            ? 'მოდულმა არ უპასუხა არჩეულ CAN მისამართზე. სცადეთ სხვა მარკის პროფილი ან ჩართეთ ზამოკი (IGNITION ON).'
            : 'Module did not respond on selected CAN address. Try another brand profile or ensure Ignition is ON.';
      } else {
        _scanHistory.insert(
          0,
          ScanHistoryEntry(
            timestamp: DateTime.now(),
            vehicleName: '$_vehicleTitle (${module.label(isKa)})',
            dtcCodes: res.codes.map((e) => e.code).toList(),
            adapterName: 'CAN ${res.respondedHeader}',
          ),
        );
      }
    } finally {
      _isScanningDtcs = false;
      _pollingPaused = false;
      notifyListeners();
    }
  }

  /// Clears ABS/ESP or Airbag/SRS trouble codes via UDS 14 FF FF FF.
  Future<({bool ok, String message})> clearModuleDtcs(DiagnosticModule module) async {
    if (module == DiagnosticModule.engine) return clearDtcs();
    if (!isConnected || _controller == null) {
      return (ok: false, message: isKa ? 'OBD2 არ არის დაკავშირებული' : 'OBD2 not connected');
    }
    _pollingPaused = true;
    notifyListeners();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final preferred =
          module == DiagnosticModule.abs ? _absRespondedHeader : _airbagRespondedHeader;
      final res = await _controller!.clearUdsModuleDtcs(
        module,
        _brandProfile,
        preferredHeader: preferred,
      );
      if (res.success) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        final recheck = await _controller!.scanUdsModuleDtcs(module, _brandProfile);
        if (module == DiagnosticModule.abs) {
          _absDtcs = recheck.codes;
        } else {
          _airbagDtcs = recheck.codes;
        }
        return (
          ok: true,
          message: recheck.codes.isEmpty
              ? (isKa
                  ? '${module.label(true)} შეცდომები წარმატებით წაიშალა!'
                  : '${module.label(false)} codes cleared!')
              : (isKa
                  ? '${module.label(true)} განულდა, მაგრამ ${recheck.codes.length} აქტიური ხარვეზი ისევ დაბრუნდა.'
                  : '${module.label(false)} cleared, but ${recheck.codes.length} active fault(s) returned.'),
        );
      }
      return (
        ok: false,
        message: isKa
            ? 'წაშლა ვერ მოხერხდა — შეამოწმეთ მარკის პროფილი, ჩამქრალი ძრავა (ზამოკი ჩართული) ან ადაპტერი.'
            : 'Clear failed — check brand profile, Ignition ON (Engine OFF), or adapter.',
      );
    } finally {
      _pollingPaused = false;
      notifyListeners();
    }
  }

  Future<String?> refreshVin() async {
    if (!isConnected || _controller == null) return null;
    _pollingPaused = true;
    notifyListeners();
    try {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final vin = await _controller!.readVin();
      if (vin != null) {
        _vehicleInfo = _vehicleInfo.copyWith(vin: vin);
        unawaited(decodeAndApplyVin(vin));
      }
      return vin;
    } finally {
      _pollingPaused = false;
      notifyListeners();
    }
  }

  Future<String> sendRawCommand(String command) async {
    if (!isConnected || _controller == null) {
      return 'NOT CONNECTED';
    }
    _pollingPaused = true;
    try {
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final resp = await _controller!.sendCommand(
        command,
        timeout: const Duration(seconds: 4),
        logToTerminal: true,
      );
      notifyListeners();
      return resp;
    } finally {
      _pollingPaused = false;
    }
  }

  // --- 0-100 km/h (0-60 mph) Acceleration Timer ---
  double get accelTargetSpeedKmh => _unitSystem == UnitSystem.metric ? 100.0 : 96.56;

  void armAccelerationTimer() {
    _accelState = AccelTimerState.armed;
    _accelStartTime = null;
    _accelElapsedSec = 0.0;
    notifyListeners();
  }

  void resetAccelerationTimer() {
    _accelState = AccelTimerState.idle;
    _accelStartTime = null;
    _accelElapsedSec = 0.0;
    notifyListeners();
  }

  void _updateAccelerationTimer() {
    final speedKmh = _sensors['010D']?.value ?? 0.0;
    if (_accelState == AccelTimerState.armed) {
      if (speedKmh >= 2.0) {
        _accelState = AccelTimerState.running;
        _accelStartTime = DateTime.now();
        _accelElapsedSec = 0.0;
      }
    } else if (_accelState == AccelTimerState.running && _accelStartTime != null) {
      _accelElapsedSec =
          DateTime.now().difference(_accelStartTime!).inMilliseconds / 1000.0;
      if (speedKmh >= accelTargetSpeedKmh) {
        _accelState = AccelTimerState.finished;
        _accelHistory.insert(
          0,
          AccelRunRecord(
            timestamp: DateTime.now(),
            seconds: _accelElapsedSec,
            targetSpeedKmh: accelTargetSpeedKmh,
          ),
        );
        if (_accelHistory.length > 10) _accelHistory.removeLast();
      } else if (speedKmh < 1.0 && _accelElapsedSec > 1.5) {
        // Aborted run
        _accelState = AccelTimerState.armed;
        _accelElapsedSec = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _pollingActive = false;
    _cleanupTransport();
    super.dispose();
  }
}
