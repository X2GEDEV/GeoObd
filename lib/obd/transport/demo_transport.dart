import 'dart:async';
import 'dart:math' as math;

import '../models/connection_device.dart';
import 'obd_transport.dart';

/// Physics-driven virtual ELM327 v2.3 ECU simulator.
/// Responds with authentic SAE J1979 OBD-II hexadecimal frames so the exact
/// same Elm327Controller and ObdParser code runs end-to-end without a physical car.
class DemoObdTransport implements ObdTransport {
  final _dataController = StreamController<String>.broadcast();
  final _stateController = StreamController<bool>.broadcast();

  bool _connected = false;
  Timer? _simTimer;
  double _t = 0.0;
  DemoScenario scenario = DemoScenario.cityDrive;

  // Live simulated vehicle physics state
  double _rpm = 820;
  double _speed = 0;
  double _throttle = 14;
  double _load = 22;
  double _mapKpa = 34;
  double _coolant = 86;
  double _oilTemp = 91;
  double _intakeTemp = 29;
  double _ambientTemp = 21;
  double _maf = 3.8;
  double _timing = 12.5;
  double _stft = 1.6;
  double _ltft = 2.3;
  double _voltage = 14.18;
  double _fuelLevel = 68;
  double _railPressure = 4200;
  int _runTimeSec = 412;
  int _distSinceClearKm = 1840;

  // Simulated DTC storage matching GeoOBD demo (P0420, P0300 — can be cleared with Mode 04!)
  List<String> _storedDtcs = ['0420', '0300']; // P0420, P0300
  List<String> _pendingDtcs = [];
  // Simulated UDS ABS & Airbag DTCs (can be scanned via 1902 and cleared via 14FFFFFF!)
  List<String> _absUdsDtcs = ['4035002F', '5241002F']; // C0035 (0x4035), C1241 (0x5241)
  List<String> _airbagUdsDtcs = ['9801002F', '8050002F']; // B1801 (0x9801), B0050 (0x8050)
  String _activeCanHeader = '7DF';

  @override
  AdapterTransportType get transportType => AdapterTransportType.demo;

  @override
  bool get isConnected => _connected;

  @override
  Stream<String> get incomingData => _dataController.stream;

  @override
  Stream<bool> get connectionStateStream => _stateController.stream;

  static const ObdDeviceInfo demoDevice = ObdDeviceInfo(
    id: 'demo_elm327_v23',
    name: 'ELM327 (GeoOBD Sim)',
    subtitle: 'ELM327 v2.3 • ISO 15765-4 CAN',
    type: AdapterTransportType.demo,
  );

  void injectSampleFaults() {
    _storedDtcs = ['0420', '0300'];
    _pendingDtcs = ['0171'];
    _absUdsDtcs = ['4035002F', '5241002F'];
    _airbagUdsDtcs = ['9801002F', '8050002F'];
  }

  @override
  Future<void> connect(ObdDeviceInfo device) async {
    await Future<void>.delayed(const Duration(milliseconds: 220));
    _connected = true;
    _stateController.add(true);
    _simTimer?.cancel();
    _simTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _stepPhysics(0.1);
    });
  }

  void _stepPhysics(double dt) {
    _t += dt;
    if ((_t * 10).round() % 10 == 0) _runTimeSec++;

    final wave1 = math.sin(_t * 0.55);
    final wave2 = math.sin(_t * 1.45);
    final jitter = math.sin(_t * 7.3) * 0.5;

    switch (scenario) {
      case DemoScenario.idle:
        _targetStep(
          rpm: 780 + wave2 * 28 + jitter * 12,
          speed: 0,
          throttle: 12.5 + wave1 * 0.8,
          mapKpa: 32 + wave2 * 2.5,
          load: 19 + wave2 * 2,
          coolant: 89 + wave1 * 1.5,
          oil: 92 + wave1 * 1.5,
        );
        break;
      case DemoScenario.cityDrive:
        final accelPhase = (math.sin(_t * 0.38) + 1) / 2; // 0..1
        final gearMod = (_t * 0.45) % 1.0;
        final targetSpeed = (accelPhase * 74).clamp(0.0, 82.0);
        final targetRpm = targetSpeed < 2
            ? 810.0 + jitter * 15
            : (1450 + gearMod * 2650 + accelPhase * 900).clamp(800.0, 5600.0);
        _targetStep(
          rpm: targetRpm,
          speed: targetSpeed,
          throttle: 14 + accelPhase * 42 + gearMod * 12,
          mapKpa: 38 + accelPhase * 115 + gearMod * 25,
          load: 24 + accelPhase * 55,
          coolant: 91 + accelPhase * 3,
          oil: 97 + accelPhase * 5,
        );
        break;
      case DemoScenario.highwayCruise:
        _targetStep(
          rpm: 2350 + wave1 * 210 + jitter * 18,
          speed: 118 + wave1 * 11,
          throttle: 29 + wave1 * 6,
          mapKpa: 108 + wave1 * 24,
          load: 44 + wave1 * 8,
          coolant: 90 + wave1 * 1.2,
          oil: 101 + wave1 * 2,
        );
        break;
      case DemoScenario.sportAttack:
        // Realistic 0 -> 145 km/h launch cycle every 14 seconds for testing 0-100 timer!
        final cycle = _t % 14.0;
        if (cycle < 2.2) {
          // Stopped at launch line
          _targetStep(
            rpm: 950 + jitter * 25,
            speed: 0,
            throttle: 13,
            mapKpa: 34,
            load: 22,
            coolant: 94,
            oil: 107,
          );
        } else if (cycle < 10.5) {
          // Hard full-throttle pull through 1st, 2nd, 3rd gear
          final pull = (cycle - 2.2) / 8.3; // 0..1
          final speedNow = (math.pow(pull, 0.86) * 152).toDouble();
          final gearRpm = speedNow < 52
              ? 2400 + (speedNow / 52) * 4500
              : speedNow < 98
                  ? 4100 + ((speedNow - 52) / 46) * 2850
                  : 4600 + ((speedNow - 98) / 54) * 2350;
          _targetStep(
            rpm: gearRpm.clamp(2200.0, 7150.0),
            speed: speedNow,
            throttle: 92 + jitter * 2,
            mapKpa: 215 + math.sin(_t * 3) * 18,
            load: 94 + jitter * 2,
            coolant: 96 + pull * 4,
            oil: 111 + pull * 6,
          );
        } else {
          // Braking back down to 0
          final brake = 1.0 - ((cycle - 10.5) / 3.5);
          _targetStep(
            rpm: (900 + brake * 2200).clamp(850.0, 3500.0),
            speed: (brake * 150).clamp(0.0, 150.0),
            throttle: 12,
            mapKpa: 28,
            load: 16,
            coolant: 96,
            oil: 112,
          );
        }
        break;
    }

    _maf = ((_rpm / 1000.0) * (_mapKpa / 100.0) * 12.8).clamp(2.4, 245.0);
    _timing = (10 + (_rpm / 320.0) - (_load * 0.14)).clamp(-5.0, 42.0);
    _stft = (1.5 + wave2 * 3.2).clamp(-12.0, 12.0);
    _ltft = 2.8 + wave1 * 0.6;
    _intakeTemp = (27 + (_mapKpa - 100).clamp(0, 140) * 0.14).clamp(18.0, 62.0);
    _voltage = _rpm > 650 ? (14.15 + wave1 * 0.12) : 12.55;
    _railPressure = (3200 + _load * 145).clamp(2800.0, 18500.0);
  }

  void _targetStep({
    required double rpm,
    required double speed,
    required double throttle,
    required double mapKpa,
    required double load,
    required double coolant,
    required double oil,
  }) {
    const smooth = 0.28;
    _rpm += (rpm - _rpm) * smooth;
    _speed += (speed - _speed) * (speed == 0 ? 0.5 : smooth);
    if (_speed < 0.8 && speed == 0) _speed = 0;
    _throttle += (throttle - _throttle) * smooth;
    _mapKpa += (mapKpa - _mapKpa) * smooth;
    _load += (load - _load) * smooth;
    _coolant += (coolant - _coolant) * 0.05;
    _oilTemp += (oil - _oilTemp) * 0.05;
  }

  @override
  Future<void> write(String command) async {
    if (!_connected) throw StateError('Demo transport is disconnected');
    final cmd = command.trim().toUpperCase().replaceAll(' ', '');

    // Realistic tiny ELM327 CAN round-trip latency (18–32ms)
    await Future<void>.delayed(const Duration(milliseconds: 22));
    if (!_connected) return;

    final response = _buildResponse(cmd);
    _dataController.add('$response\r\n>');
  }

  String _buildResponse(String cmd) {
    // ELM327 AT Commands (including CAN Header ATSH & Receive Filter ATCRA for UDS ABS/SRS)
    if (cmd == 'ATZ') return 'ELM327 v2.3 (ApexSim)';
    if (cmd == 'ATI') return 'ELM327 v2.3';
    if (cmd.startsWith('ATSH')) {
      _activeCanHeader = cmd.substring(4);
      return 'OK';
    }
    if (cmd.startsWith('ATCRA') ||
        cmd.startsWith('ATCP') ||
        cmd == 'ATD' ||
        cmd.startsWith('ATE') ||
        cmd.startsWith('ATL') ||
        cmd.startsWith('ATS') ||
        cmd.startsWith('ATH') ||
        cmd.startsWith('ATSP')) {
      return 'OK';
    }
    if (cmd == '1003') return '5003003201F4'; // UDS Extended Session OK

    // UDS Service 19 02 (ReadDTCInformation) for ABS & Airbag modules (11-bit + 29-bit FCA)
    if (cmd.startsWith('1902')) {
      const absHeaders = {'7B0', '760', '713', '7D1', '740', '7E4', '6F1', 'DA28F1', 'DA20F1'};
      const airbagHeaders = {'780', '715', '7D2', '737', '752', 'DA58F1', 'DA60F1'};
      if (absHeaders.contains(_activeCanHeader)) {
        if (_absUdsDtcs.isEmpty) return '5902FF';
        return '5902FF${_absUdsDtcs.join()}';
      }
      if (airbagHeaders.contains(_activeCanHeader)) {
        if (_airbagUdsDtcs.isEmpty) return '5902FF';
        return '5902FF${_airbagUdsDtcs.join()}';
      }
      return 'NO DATA';
    }

    // UDS Service 14 FF FF FF (ClearDiagnosticInformation) for ABS & Airbag modules
    if (cmd == '14FFFFFF') {
      const absHeaders = {'7B0', '760', '713', '7D1', '740', '7E4', '6F1', 'DA28F1', 'DA20F1'};
      const airbagHeaders = {'780', '715', '7D2', '737', '752', 'DA58F1', 'DA60F1'};
      if (absHeaders.contains(_activeCanHeader)) {
        _absUdsDtcs = [];
        return '54';
      }
      if (airbagHeaders.contains(_activeCanHeader)) {
        _airbagUdsDtcs = [];
        return '54';
      }
      return 'NO DATA';
    }
    if (cmd == 'ATDP') return 'AUTO, ISO 15765-4 (CAN 11/500)';
    if (cmd == 'ATDPN') return 'A6';
    if (cmd == 'ATRV') return '${_voltage.toStringAsFixed(1)}V';

    // Mode 01 Supported PIDs bitmasks (report all 70+ standard SAE J1979 PIDs as supported in Demo)
    if (cmd == '0100') return '4100FFFFFFFF';
    if (cmd == '0120') return '4120FFFFFFFF';
    if (cmd == '0140') return '4140FFFFFFFF';
    if (cmd == '0160') return '4160FFFFFFFF';
    if (cmd == '0180') return '418000000001';
    if (cmd == '01A0') return '41A004000000'; // 01A6 Odometer supported

    // Mode 01 PID 01: MIL + Readiness
    if (cmd == '0101') {
      final hasStored = _storedDtcs.isNotEmpty;
      final a = (hasStored ? 0x80 : 0x00) | (_storedDtcs.length & 0x7F);
      // B: Misfire/Fuel/Comp supported (0x07), all ready (high nibble 0)
      // C: Cat/EVAP/O2/Heater/EGR supported (0xE5), D: EVAP pending (0x04)
      return '4101${_hex2(a)}07E504';
    }

    // Mode 01 Live PIDs (Complete SAE J1979 Set)
    if (cmd == '010C') {
      final raw = (_rpm * 4).round().clamp(0, 65535);
      return '410C${_hex4(raw)}';
    }
    if (cmd == '010D') return '410D${_hex2(_speed.round().clamp(0, 255))}';
    if (cmd == '0105') return '4105${_hex2((_coolant + 40).round().clamp(0, 255))}';
    if (cmd == '015C') return '415C${_hex2((_oilTemp + 40).round().clamp(0, 255))}';
    if (cmd == '010F') return '410F${_hex2((_intakeTemp + 40).round().clamp(0, 255))}';
    if (cmd == '0146') return '4146${_hex2((_ambientTemp + 40).round().clamp(0, 255))}';
    if (cmd == '010B') return '410B${_hex2(_mapKpa.round().clamp(10, 255))}';
    if (cmd == '0133') return '4133${_hex2(101)}'; // 101 kPa sea-level baro
    if (cmd == '0111') return '4111${_hex2((_throttle * 255 / 100).round().clamp(0, 255))}';
    if (cmd == '0145') return '4145${_hex2(((_throttle - 10).clamp(0, 100) * 255 / 100).round())}';
    if (cmd == '0147') return '4147${_hex2((_throttle * 255 / 100).round().clamp(0, 255))}';
    if (cmd == '0148') return '4148${_hex2(((_throttle * 0.96) * 255 / 100).round().clamp(0, 255))}';
    if (cmd == '0149') return '4149${_hex2(((_throttle * 0.92) * 255 / 100).round().clamp(0, 255))}';
    if (cmd == '014A') return '414A${_hex2(((_throttle * 0.46) * 255 / 100).round().clamp(0, 255))}';
    if (cmd == '014C') return '414C${_hex2((_throttle * 255 / 100).round().clamp(0, 255))}';
    if (cmd == '0104') return '4104${_hex2((_load * 255 / 100).round().clamp(0, 255))}';
    if (cmd == '0143') return '4143${_hex4((_load * 1.45 * 255 / 100).round().clamp(0, 65535))}';
    if (cmd == '0110') return '4110${_hex4((_maf * 100).round().clamp(0, 65535))}';
    if (cmd == '0166') return '416601${_hex4((_maf * 32).round().clamp(0, 65535))}';
    if (cmd == '016F') return '416F${_hex2((98 + math.sin(_t) * 2).round().clamp(0, 255))}';
    if (cmd == '0170') return '417001${_hex4((_mapKpa / 0.03125).round().clamp(0, 65535))}';
    if (cmd == '010E') return '410E${_hex2(((_timing + 64) * 2).round().clamp(0, 255))}';
    if (cmd == '0106') return '4106${_hex2(((_stft * 128 / 100) + 128).round().clamp(0, 255))}';
    if (cmd == '0107') return '4107${_hex2(((_ltft * 128 / 100) + 128).round().clamp(0, 255))}';
    if (cmd == '0108') return '4108${_hex2((((_stft - 0.6) * 128 / 100) + 128).round().clamp(0, 255))}';
    if (cmd == '0109') return '4109${_hex2((((_ltft - 0.4) * 128 / 100) + 128).round().clamp(0, 255))}';
    if (cmd == '010A') return '410A${_hex2((380 / 3).round())}'; // 380 kPa LPFP
    if (cmd == '0122') return '4122${_hex4((360 / 0.079).round())}';
    if (cmd == '0123') return '4123${_hex4((_railPressure / 10).round().clamp(0, 65535))}';
    if (cmd == '0159') return '4159${_hex4(((_railPressure + 100) / 10).round().clamp(0, 65535))}';
    if (cmd == '0142') return '4142${_hex4((_voltage * 1000).round().clamp(0, 65535))}';
    if (cmd == '015B') return '415B${_hex2((74 * 255 / 100).round())}'; // 74% HV SOC
    if (cmd == '012F') return '412F${_hex2((_fuelLevel * 255 / 100).round().clamp(0, 255))}';
    if (cmd == '0152') return '4152${_hex2((5 * 255 / 100).round())}'; // E5 fuel
    if (cmd == '015D') return '415D${_hex4(((-12 * 128) + 26880).round())}';
    if (cmd == '015E') {
      final lph = (_maf * 3600.0) / (14.7 * 745.0);
      return '415E${_hex4((lph * 20).round().clamp(0, 65535))}';
    }
    if (cmd == '0144') {
      final lam = _load > 80 ? 0.88 : (1.00 + math.sin(_t * 1.8) * 0.015);
      return '4144${_hex4((lam * 65536 / 2).round().clamp(0, 65535))}';
    }

    // O2 Narrowband & Wideband Lambda Sensors
    if (cmd == '0114') {
      final v = 0.45 + math.sin(_t * 3.8) * 0.36; // Realistic switching 0.09..0.81V
      return '4114${_hex2((v * 200).round().clamp(0, 255))}80';
    }
    if (cmd == '0115') {
      final v = 0.68 + math.sin(_t * 0.6) * 0.04; // Steady downstream post-cat ~0.68V
      return '4115${_hex2((v * 200).round().clamp(0, 255))}80';
    }
    if (cmd == '0116') return '4116${_hex2((0.62 * 200).round())}80';
    if (cmd == '0118') {
      final v = 0.46 + math.cos(_t * 3.5) * 0.34;
      return '4118${_hex2((v * 200).round().clamp(0, 255))}80';
    }
    if (cmd == '0119') return '4119${_hex2((0.66 * 200).round())}80';
    if (cmd == '0124' || cmd == '0134') {
      final lam = 0.995 + math.sin(_t * 2.2) * 0.025;
      return '41${cmd.substring(2)}${_hex4((lam * 32768).round())}8000';
    }
    if (cmd == '0125' || cmd == '0128') {
      final lam = 1.002 + math.cos(_t * 1.4) * 0.018;
      return '41${cmd.substring(2)}${_hex4((lam * 32768).round())}8000';
    }

    // EGR & EVAP
    if (cmd == '012C') return '412C${_hex2(((_load > 75 ? 0 : 18) * 255 / 100).round())}';
    if (cmd == '012D') return '412D${_hex2(((-1.2 * 128 / 100) + 128).round())}';
    if (cmd == '012E') return '412E${_hex2((24 * 255 / 100).round())}';
    if (cmd == '0132') return '4132${_hex4((-180 * 4) & 0xFFFF)}'; // -180 Pa slight vacuum
    if (cmd == '0153') return '4153${_hex4((99.4 * 200).round())}';

    // Catalyst, EGT & DPF Temperatures
    if (cmd == '013C') {
      final t = 480 + _load * 2.4;
      return '413C${_hex4(((t + 40) * 10).round())}';
    }
    if (cmd == '013D') {
      final t = 472 + _load * 2.3;
      return '413D${_hex4(((t + 40) * 10).round())}';
    }
    if (cmd == '013E') {
      final t = 430 + _load * 1.9;
      return '413E${_hex4(((t + 40) * 10).round())}';
    }
    if (cmd == '013F') {
      final t = 425 + _load * 1.8;
      return '413F${_hex4(((t + 40) * 10).round())}';
    }
    if (cmd == '0178') {
      final t = 520 + _load * 2.7;
      return '417801${_hex4(((t + 40) * 10).round())}';
    }
    if (cmd == '017C') {
      final t = 340 + _load * 1.8;
      return '417C${_hex4(((t + 40) * 10).round())}';
    }

    // Torque % & Reference Torque (350 Nm for 2.0T)
    if (cmd == '0161') return '4161${_hex2(((_throttle * 0.92).round() + 125).clamp(0, 255))}';
    if (cmd == '0162') return '4162${_hex2(((_load * 0.88).round() + 125).clamp(0, 255))}';
    if (cmd == '0163') return '4163${_hex4(350)}';

    // Trip, MIL & Odometer
    if (cmd == '011F') return '411F${_hex4(_runTimeSec.clamp(0, 65535))}';
    if (cmd == '0121') return '4121${_hex4(_storedDtcs.isEmpty ? 0 : 42)}';
    if (cmd == '0130') return '4130${_hex2(28)}';
    if (cmd == '0131') return '4131${_hex4(_distSinceClearKm.clamp(0, 65535))}';
    if (cmd == '014D') return '414D${_hex4(_storedDtcs.isEmpty ? 0 : 54)}';
    if (cmd == '014E') return '414E${_hex4(1420)}';
    if (cmd == '01A6') return '41A6${(1245804).toRadixString(16).toUpperCase().padLeft(8, '0')}'; // 124,580.4 km

    // Mode 02 Freeze Frame
    if (cmd == '020C') return '420C${_hex4(2850 * 4)}';
    if (cmd == '020D') return '420D${_hex2(68)}';
    if (cmd == '0205') return '4205${_hex2(93 + 40)}';
    if (cmd == '0204') return '4204${_hex2((76 * 255 / 100).round())}';
    if (cmd == '020B') return '420B${_hex2(168)}';

    // Mode 03 Stored DTCs
    if (cmd == '03') {
      if (_storedDtcs.isEmpty) return '4300';
      return '43${_hex2(_storedDtcs.length)}${_storedDtcs.join()}';
    }

    // Mode 07 Pending DTCs
    if (cmd == '07') {
      if (_pendingDtcs.isEmpty) return '4700';
      return '47${_hex2(_pendingDtcs.length)}${_pendingDtcs.join()}';
    }

    // Mode 0A Permanent DTCs
    if (cmd == '0A') return '4A00';

    // Mode 04 Clear DTCs
    if (cmd == '04') {
      _storedDtcs = [];
      _pendingDtcs = [];
      _distSinceClearKm = 0;
      return '44';
    }

    // Mode 09 PID 02 VIN (WBAPH5C55BA123456 in ISO-TP multi-frame hex)
    if (cmd == '0902') {
      return '014\r\n'
          '0: 49 02 01 57 42 41\r\n'
          '1: 50 48 35 43 35 35 42\r\n'
          '2: 41 31 32 33 34 35 36';
    }

    return 'NO DATA';
  }

  String _hex2(int v) => v.toRadixString(16).toUpperCase().padLeft(2, '0');
  String _hex4(int v) => v.toRadixString(16).toUpperCase().padLeft(4, '0');

  @override
  Future<void> disconnect() async {
    _simTimer?.cancel();
    _simTimer = null;
    _connected = false;
    _stateController.add(false);
  }

  @override
  void dispose() {
    disconnect();
    _dataController.close();
    _stateController.close();
  }
}
