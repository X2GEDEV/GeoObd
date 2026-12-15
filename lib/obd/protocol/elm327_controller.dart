import 'dart:async';

import '../models/dtc_code.dart';
import '../models/obd_pid.dart';
import '../models/vehicle_info.dart';
import '../transport/obd_transport.dart';
import 'dtc_database.dart';
import 'obd_parser.dart';
import 'uds_module_profiles.dart';

class TerminalEntry {
  final DateTime timestamp;
  final String command;
  final String response;
  final int latencyMs;

  const TerminalEntry({
    required this.timestamp,
    required this.command,
    required this.response,
    required this.latencyMs,
  });
}

/// Manages serialized ELM327 AT & OBD-II communication over any [ObdTransport].
/// Guarantees prompt ('>') synchronization so overlapping commands never corrupt responses.
class Elm327Controller {
  final ObdTransport transport;

  final _buffer = StringBuffer();
  StreamSubscription<String>? _incomingSub;
  Completer<String>? _activeCompleter;
  Future<void> _queueTail = Future<void>.value();

  final List<TerminalEntry> terminalLog = [];
  int lastLatencyMs = 0;

  /// Detected ELM327 protocol code from ATDPN (e.g. '6' = 11-bit CAN, '7' = 29-bit CAN).
  String _protocolCode = '';
  bool _headersModified = false;

  bool get is29BitCan => _protocolCode.endsWith('7') || _protocolCode.endsWith('9');
  bool get is11BitCan => _protocolCode.endsWith('6') || _protocolCode.endsWith('8');

  Elm327Controller(this.transport) {
    _incomingSub = transport.incomingData.listen(_onChunk);
  }

  void _onChunk(String chunk) {
    _buffer.write(chunk);
    final current = _buffer.toString();
    if (current.contains('>')) {
      final promptIndex = current.indexOf('>');
      final completeMessage = current.substring(0, promptIndex).trim();
      final remainder = current.substring(promptIndex + 1);
      _buffer.clear();
      if (remainder.isNotEmpty) {
        _buffer.write(remainder);
      }
      final completer = _activeCompleter;
      _activeCompleter = null;
      if (completer != null && !completer.isCompleted) {
        completer.complete(completeMessage);
      }
    }
  }

  /// Sends a single AT or OBD-II command and awaits the ELM327 '>' prompt.
  Future<String> sendCommand(
    String command, {
    Duration timeout = const Duration(milliseconds: 2500),
    bool logToTerminal = false,
  }) {
    final completer = Completer<String>();
    _queueTail = _queueTail.then((_) async {
      final sw = Stopwatch()..start();
      try {
        final result = await _sendExclusive(command, timeout);
        sw.stop();
        lastLatencyMs = sw.elapsedMilliseconds;
        if (logToTerminal) {
          terminalLog.add(
            TerminalEntry(
              timestamp: DateTime.now(),
              command: command.trim(),
              response: result.isEmpty ? '(empty)' : result,
              latencyMs: lastLatencyMs,
            ),
          );
          if (terminalLog.length > 120) {
            terminalLog.removeAt(0);
          }
        }
        if (!completer.isCompleted) completer.complete(result);
      } catch (e) {
        sw.stop();
        if (logToTerminal) {
          terminalLog.add(
            TerminalEntry(
              timestamp: DateTime.now(),
              command: command.trim(),
              response: 'ERR: $e',
              latencyMs: sw.elapsedMilliseconds,
            ),
          );
        }
        if (!completer.isCompleted) completer.completeError(e);
      }
    });
    return completer.future;
  }

  Future<String> _sendExclusive(String command, Duration timeout) async {
    if (!transport.isConnected) {
      throw StateError('OBD adapter is disconnected');
    }
    _buffer.clear();
    final responseCompleter = Completer<String>();
    _activeCompleter = responseCompleter;

    final normalized = '${command.trim()}\r';
    await transport.write(normalized);

    try {
      return await responseCompleter.future.timeout(timeout);
    } on TimeoutException {
      _activeCompleter = null;
      final partial = _buffer.toString().trim();
      _buffer.clear();
      return partial.isNotEmpty ? partial : 'TIMEOUT';
    }
  }

  /// Runs the full ELM327 initialization handshake & queries vehicle metadata.
  Future<VehicleInfo> initializeAdapter() async {
    final resetResp = await sendCommand(
      'ATZ',
      timeout: const Duration(milliseconds: 3500),
      logToTerminal: true,
    );
    await sendCommand('ATE0', logToTerminal: true); // Echo off
    await sendCommand('ATL0', logToTerminal: true); // Linefeeds off
    await sendCommand('ATS0', logToTerminal: true); // Spaces off for speed
    await sendCommand('ATH0', logToTerminal: true); // Headers off
    await sendCommand('ATSP0', logToTerminal: true); // Auto protocol detect

    final protoResp = await sendCommand('ATDP', logToTerminal: true);
    final protoNumResp = await sendCommand('ATDPN', logToTerminal: true);
    _protocolCode = ObdParser.cleanLines(protoNumResp).join('').trim().toUpperCase();
    _headersModified = false;
    final voltResp = await sendCommand('ATRV', logToTerminal: true);

    // Query supported Mode 01 PIDs bitmasks across all standard SAE J1979 banks (00..A0)
    final supported = <String>{};
    const banks = <(String, int, String?)>[
      ('0100', 0x00, null),
      ('0120', 0x20, '0120'),
      ('0140', 0x40, '0140'),
      ('0160', 0x60, '0160'),
      ('0180', 0x80, '0180'),
      ('01A0', 0xA0, '01A0'),
    ];
    for (final (cmd, base, requiredFlag) in banks) {
      if (requiredFlag != null && !supported.contains(requiredFlag)) break;
      final resp = await sendCommand(
        cmd,
        timeout: const Duration(seconds: 3),
        logToTerminal: true,
      );
      supported.addAll(ObdParser.parseSupportedPids(resp, base));
    }

    // Check MIL status (0101)
    bool milOn = false;
    int dtcCount = 0;
    final monRaw = await sendCommand('0101');
    final mon = ObdParser.parseMonitorStatus(monRaw);
    if (mon != null) {
      milOn = mon.milOn;
      dtcCount = mon.dtcCount;
    }

    // Try reading VIN (Mode 09 PID 02)
    String? vin;
    try {
      final vinRaw = await sendCommand(
        '0902',
        timeout: const Duration(milliseconds: 3000),
        logToTerminal: true,
      );
      vin = ObdParser.parseVin(vinRaw);
    } catch (_) {}

    final adapterLine = ObdParser.cleanLines(resetResp).firstWhere(
      (l) => l.toUpperCase().contains('ELM'),
      orElse: () => resetResp.isEmpty ? 'ELM327' : resetResp,
    );

    return VehicleInfo(
      vin: vin,
      adapterVersion: adapterLine,
      protocolName: ObdParser.cleanLines(protoResp).join(' '),
      adapterVoltage: ObdParser.parseAdapterVoltage(voltResp),
      milOn: milOn,
      dtcCountFromMil: dtcCount,
      supportedPids: supported,
    );
  }

  /// Reads and decodes a single Mode 01 PID with snappy timeout so Live Data never freezes.
  Future<double?> readPid(ObdPidDefinition pid) async {
    if (pid.isDerived || pid.command.isEmpty || pid.decode == null) return null;
    final raw = await sendCommand(
      pid.command,
      timeout: const Duration(milliseconds: 650),
    );
    if (raw == 'TIMEOUT' || ObdParser.isErrorResponse(raw)) return null;

    final pidHex = pid.command.substring(2);
    final pidNum = int.tryParse(pidHex, radix: 16);
    if (pidNum == null) return null;

    final bytes = ObdParser.extractModePayload(
      raw,
      expectedModeResponse: 0x41,
      expectedPid: pidNum,
    );
    if (bytes == null || bytes.isEmpty) return null;
    return pid.decode!(bytes);
  }

  /// Reads Adapter Voltage via ATRV (works even if ECU doesn't support 0142).
  Future<double?> readAdapterVoltage() async {
    final raw = await sendCommand('ATRV');
    return ObdParser.parseAdapterVoltage(raw);
  }

  /// Scans Stored (Mode 03), Pending (Mode 07), and Permanent (Mode 0A) DTCs.
  /// If standard OBD-II returns empty on a CAN vehicle (e.g. Alfa Romeo / FCA 29-bit ECM),
  /// also probes Engine ECU via UDS 19 02 so Check Engine faults are never missed!
  Future<List<DtcCode>> scanAllDtcs() async {
    if (_headersModified) {
      await _restoreStandardObdHeaders();
    }
    final seen = <String>{};
    final results = <DtcCode>[];

    final storedRaw = await sendCommand('03', timeout: const Duration(seconds: 4), logToTerminal: true);
    for (final code in ObdParser.parseDtcCodes(storedRaw, responseModeByte: 0x43)) {
      if (seen.add(code)) {
        results.add(DtcDatabase.lookup(code, DtcType.stored));
      }
    }

    final pendingRaw = await sendCommand('07', timeout: const Duration(seconds: 4), logToTerminal: true);
    for (final code in ObdParser.parseDtcCodes(pendingRaw, responseModeByte: 0x47)) {
      if (seen.add(code)) {
        results.add(DtcDatabase.lookup(code, DtcType.pending));
      }
    }

    final permRaw = await sendCommand('0A', timeout: const Duration(seconds: 4), logToTerminal: true);
    for (final code in ObdParser.parseDtcCodes(permRaw, responseModeByte: 0x4A)) {
      if (seen.add(code)) {
        results.add(DtcDatabase.lookup(code, DtcType.permanent));
      }
    }

    // Fallback: some modern Euro-6 / FCA (Alfa Romeo Giulia) ECMs store manufacturer-level
    // Check Engine codes under UDS Service 19 02 on physical Engine ECU (18DA10F1 or 7E0).
    if (results.isEmpty && (is29BitCan || is11BitCan)) {
      try {
        _headersModified = true;
        if (is29BitCan) {
          await sendCommand('ATCP18', timeout: const Duration(milliseconds: 900));
          await sendCommand('ATSHDA10F1', timeout: const Duration(milliseconds: 900), logToTerminal: true);
          await sendCommand('ATCRA18DAF110', timeout: const Duration(milliseconds: 900));
        } else {
          await sendCommand('ATSH7E0', timeout: const Duration(milliseconds: 900), logToTerminal: true);
          await sendCommand('ATCRA7E8', timeout: const Duration(milliseconds: 900));
        }
        final udsRaw = await sendCommand('19028F', timeout: const Duration(milliseconds: 2200), logToTerminal: true);
        for (final code in ObdParser.parseUdsDtcs(udsRaw)) {
          if (seen.add(code)) {
            results.add(DtcDatabase.lookup(code, DtcType.stored));
          }
        }
      } finally {
        await _restoreStandardObdHeaders();
      }
    }

    return results;
  }

  /// Reads Freeze Frame snapshot (Mode 02) for core engine telemetry.
  Future<Map<String, double>> readFreezeFrame() async {
    final snapshot = <String, double>{};
    final queries = <(String, int, double Function(List<int>))>[
      ('020C', 0x0C, (b) => b.length >= 2 ? ((b[0] * 256) + b[1]) / 4.0 : 0),
      ('020D', 0x0D, (b) => b.isNotEmpty ? b[0].toDouble() : 0),
      ('0205', 0x05, (b) => b.isNotEmpty ? (b[0] - 40).toDouble() : 0),
      ('0204', 0x04, (b) => b.isNotEmpty ? (b[0] * 100.0) / 255.0 : 0),
      ('020B', 0x0B, (b) => b.isNotEmpty ? b[0].toDouble() : 0),
    ];

    for (final (cmd, pidNum, decoder) in queries) {
      final raw = await sendCommand(cmd, timeout: const Duration(milliseconds: 1200));
      final bytes = ObdParser.extractModePayload(
        raw,
        expectedModeResponse: 0x42,
        expectedPid: pidNum,
      );
      if (bytes != null && bytes.isNotEmpty) {
        snapshot[cmd] = decoder(bytes);
      }
    }
    return snapshot;
  }

  /// Reads I/M Emissions Readiness monitors (Mode 01 PID 01).
  Future<({bool milOn, int dtcCount, List<ReadinessMonitor> monitors})?> readReadiness() async {
    final raw = await sendCommand('0101', logToTerminal: true);
    return ObdParser.parseMonitorStatus(raw);
  }

  /// Clears stored DTCs and resets Check Engine Light (Mode 04).
  /// Works cleanly on BOTH 11-bit CAN (7DF / 7E0) and 29-bit CAN (18DB33F1 / 18DA10F1, e.g. Alfa Romeo).
  Future<({bool ok, bool conditionsNotMet, String rawResponse})> clearDtcs() async {
    if (_headersModified) {
      await _restoreStandardObdHeaders();
    }
    final broadcastRaw = await sendCommand(
      '04',
      timeout: const Duration(seconds: 4),
      logToTerminal: true,
    );
    final res1 = ObdParser.parseClearMode04Result(broadcastRaw);
    if (res1.ok || res1.conditionsNotMet) {
      return (ok: res1.ok, conditionsNotMet: res1.conditionsNotMet, rawResponse: broadcastRaw);
    }

    // Fallback: physical Engine ECU address (18DA10F1 on 29-bit CAN, 7E0 on 11-bit CAN)
    try {
      _headersModified = true;
      if (is29BitCan) {
        await sendCommand('ATCP18', timeout: const Duration(milliseconds: 900));
        await sendCommand('ATSHDA10F1', timeout: const Duration(milliseconds: 1000), logToTerminal: true);
        await sendCommand('ATCRA18DAF110', timeout: const Duration(milliseconds: 900));
      } else {
        await sendCommand('ATSH7E0', timeout: const Duration(milliseconds: 1000), logToTerminal: true);
        await sendCommand('ATCRA7E8', timeout: const Duration(milliseconds: 900));
      }

      final directRaw = await sendCommand('04', timeout: const Duration(seconds: 4), logToTerminal: true);
      final res2 = ObdParser.parseClearMode04Result(directRaw);
      if (res2.ok || res2.conditionsNotMet) {
        return (ok: res2.ok, conditionsNotMet: res2.conditionsNotMet, rawResponse: directRaw);
      }

      final udsRaw = await sendCommand('14FFFFFF', timeout: const Duration(seconds: 3), logToTerminal: true);
      if (ObdParser.isUdsClearSuccess(udsRaw)) {
        return (ok: true, conditionsNotMet: false, rawResponse: udsRaw);
      }
    } finally {
      await _restoreStandardObdHeaders();
    }

    return (ok: false, conditionsNotMet: false, rawResponse: broadcastRaw);
  }

  Future<String?> readVin() async {
    final raw = await sendCommand('0902', timeout: const Duration(seconds: 4), logToTerminal: true);
    return ObdParser.parseVin(raw);
  }

  /// Scans ABS/ESP or Airbag/SRS module DTCs over 11-bit or 29-bit CAN UDS (Service 0x19 0x02).
  /// Properly applies ATCP (CAN Priority) for 29-bit FCA/Alfa Romeo/Honda modules and restores
  /// the vehicle's exact default OBD-II headers afterwards.
  Future<({List<DtcCode> codes, String? respondedHeader, bool adapterSupportsHeaders})>
      scanUdsModuleDtcs(
    DiagnosticModule module,
    VehicleBrandProfile brand,
  ) async {
    final targets = UdsModuleProfiles.targetsFor(
      module,
      brand,
      is29BitVehicle: is29BitCan,
    );
    final foundCodes = <String>{};
    String? activeHeader;
    bool supportsHeaders = true;

    try {
      _headersModified = true;
      for (final target in targets) {
        if (target.is29Bit && target.canPriority != null) {
          await sendCommand(
            'ATCP${target.canPriority}',
            timeout: const Duration(milliseconds: 900),
          );
        }
        final shResp = await sendCommand(
          'ATSH${target.txHeader}',
          timeout: const Duration(milliseconds: 1100),
          logToTerminal: true,
        );
        if (shResp.contains('?') || shResp.toUpperCase().contains('ERROR')) {
          if (!target.is29Bit) {
            supportsHeaders = false;
            break;
          }
          continue;
        }
        if (target.rxFilter != null) {
          await sendCommand(
            'ATCRA${target.rxFilter}',
            timeout: const Duration(milliseconds: 900),
          );
        } else {
          await sendCommand('ATCRA', timeout: const Duration(milliseconds: 900));
        }

        if (target.sessionCmd != null) {
          await sendCommand(
            target.sessionCmd!,
            timeout: const Duration(milliseconds: 1100),
          );
        }

        final raw = await sendCommand(
          target.readDtcCmd,
          timeout: const Duration(milliseconds: 2200),
          logToTerminal: true,
        );

        final compact = raw.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
        if (compact.contains('5902')) {
          activeHeader = target.is29Bit
              ? '${target.canPriority ?? '18'}${target.txHeader}'
              : target.txHeader;
          foundCodes.addAll(ObdParser.parseUdsDtcs(raw));
          if (brand != VehicleBrandProfile.autoScan || foundCodes.isNotEmpty) {
            break;
          }
        }
      }
    } finally {
      await _restoreStandardObdHeaders();
    }

    final dtcList = foundCodes
        .map((c) => DtcDatabase.lookup(c, DtcType.stored))
        .toList();
    return (
      codes: dtcList,
      respondedHeader: activeHeader,
      adapterSupportsHeaders: supportsHeaders,
    );
  }

  /// Clears ABS/ESP or Airbag/SRS trouble codes via UDS ClearDiagnosticInformation (14 FF FF FF).
  Future<({bool success, String? respondedHeader})> clearUdsModuleDtcs(
    DiagnosticModule module,
    VehicleBrandProfile brand, {
    String? preferredHeader,
  }) async {
    final targets = UdsModuleProfiles.targetsFor(
      module,
      brand,
      is29BitVehicle: is29BitCan,
    );
    final ordered = <UdsTargetConfig>[
      if (preferredHeader != null)
        ...targets.where((t) =>
            t.txHeader == preferredHeader ||
            '${t.canPriority ?? ''}${t.txHeader}' == preferredHeader),
      ...targets.where((t) =>
          t.txHeader != preferredHeader &&
          '${t.canPriority ?? ''}${t.txHeader}' != preferredHeader),
    ];

    bool cleared = false;
    String? headerUsed;

    try {
      _headersModified = true;
      for (final target in ordered) {
        if (target.is29Bit && target.canPriority != null) {
          await sendCommand('ATCP${target.canPriority}', timeout: const Duration(milliseconds: 900));
        }
        final shResp = await sendCommand(
          'ATSH${target.txHeader}',
          timeout: const Duration(milliseconds: 1100),
          logToTerminal: true,
        );
        if (shResp.contains('?') || shResp.toUpperCase().contains('ERROR')) {
          continue;
        }
        if (target.rxFilter != null) {
          await sendCommand('ATCRA${target.rxFilter}', timeout: const Duration(milliseconds: 900));
        } else {
          await sendCommand('ATCRA', timeout: const Duration(milliseconds: 900));
        }
        if (target.sessionCmd != null) {
          await sendCommand(target.sessionCmd!, timeout: const Duration(milliseconds: 1100));
        }

        final raw = await sendCommand(
          target.clearDtcCmd,
          timeout: const Duration(milliseconds: 2500),
          logToTerminal: true,
        );
        if (ObdParser.isUdsClearSuccess(raw)) {
          cleared = true;
          headerUsed = target.is29Bit
              ? '${target.canPriority ?? '18'}${target.txHeader}'
              : target.txHeader;
          break;
        }
      }
    } finally {
      await _restoreStandardObdHeaders();
    }

    return (success: cleared, respondedHeader: headerUsed);
  }

  /// Safely restores default OBD-II CAN headers without breaking 29-bit CAN vehicles (Alfa/FCA/Honda).
  Future<void> _restoreStandardObdHeaders() async {
    try {
      await sendCommand('ATCRA', timeout: const Duration(milliseconds: 900));
      if (is29BitCan) {
        await sendCommand('ATCP18', timeout: const Duration(milliseconds: 900));
        await sendCommand('ATSHDB33F1', timeout: const Duration(milliseconds: 900));
      } else if (is11BitCan) {
        await sendCommand('ATSH7DF', timeout: const Duration(milliseconds: 900));
      } else {
        // Non-CAN or unknown protocol: reset to ELM defaults and re-apply fast settings
        await sendCommand('ATD', timeout: const Duration(milliseconds: 1200));
        await sendCommand('ATE0', timeout: const Duration(milliseconds: 900));
        await sendCommand('ATL0', timeout: const Duration(milliseconds: 900));
        await sendCommand('ATS0', timeout: const Duration(milliseconds: 900));
        await sendCommand('ATH0', timeout: const Duration(milliseconds: 900));
        await sendCommand('ATSP0', timeout: const Duration(milliseconds: 900));
      }
      _headersModified = false;
    } catch (_) {}
  }

  void dispose() {
    _incomingSub?.cancel();
    if (_activeCompleter != null && !_activeCompleter!.isCompleted) {
      _activeCompleter!.complete('DISPOSED');
    }
  }
}
