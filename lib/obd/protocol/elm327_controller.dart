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

  /// Reads and decodes a single Mode 01 PID.
  Future<double?> readPid(ObdPidDefinition pid) async {
    if (pid.isDerived || pid.command.isEmpty || pid.decode == null) return null;
    final raw = await sendCommand(
      pid.command,
      timeout: const Duration(milliseconds: 1200),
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
  /// Always ensures standard OBD-II headers (7DF) before querying and deduplicates codes.
  Future<List<DtcCode>> scanAllDtcs() async {
    await _restoreStandardObdHeaders();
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
  /// Strictly verifies positive response 0x44; retries direct Engine ECU 7E0 if broadcast 7DF fails.
  Future<({bool ok, bool conditionsNotMet, String rawResponse})> clearDtcs() async {
    await _restoreStandardObdHeaders();
    final broadcastRaw = await sendCommand(
      '04',
      timeout: const Duration(seconds: 4),
      logToTerminal: true,
    );
    final res1 = ObdParser.parseClearMode04Result(broadcastRaw);
    if (res1.ok || res1.conditionsNotMet) {
      return (ok: res1.ok, conditionsNotMet: res1.conditionsNotMet, rawResponse: broadcastRaw);
    }

    // Fallback: some ECUs ignore functional broadcast 7DF for Mode 04 and require physical 7E0
    try {
      final shResp = await sendCommand('ATSH7E0', timeout: const Duration(milliseconds: 1200));
      if (!shResp.contains('?') && !shResp.toUpperCase().contains('ERROR')) {
        final directRaw = await sendCommand(
          '04',
          timeout: const Duration(seconds: 4),
          logToTerminal: true,
        );
        final res2 = ObdParser.parseClearMode04Result(directRaw);
        if (res2.ok || res2.conditionsNotMet) {
          return (ok: res2.ok, conditionsNotMet: res2.conditionsNotMet, rawResponse: directRaw);
        }

        // Secondary fallback: UDS ClearDiagnosticInformation (14 FF FF FF) on Engine ECU 7E0
        final udsRaw = await sendCommand(
          '14FFFFFF',
          timeout: const Duration(seconds: 3),
          logToTerminal: true,
        );
        if (ObdParser.isUdsClearSuccess(udsRaw)) {
          return (ok: true, conditionsNotMet: false, rawResponse: udsRaw);
        }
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

  /// Scans ABS/ESP or Airbag/SRS module DTCs over CAN UDS (Service 0x19 0x02).
  /// Always restores standard OBD-II CAN headers (ATSH 7DF / ATCRA) on exit.
  Future<({List<DtcCode> codes, String? respondedHeader, bool adapterSupportsHeaders})>
      scanUdsModuleDtcs(
    DiagnosticModule module,
    VehicleBrandProfile brand,
  ) async {
    final targets = UdsModuleProfiles.targetsFor(module, brand);
    final foundCodes = <String>{};
    String? activeHeader;
    bool supportsHeaders = true;

    try {
      for (final target in targets) {
        final shResp = await sendCommand(
          'ATSH${target.txHeader}',
          timeout: const Duration(milliseconds: 1200),
          logToTerminal: true,
        );
        if (shResp.contains('?') || shResp.toUpperCase().contains('ERROR')) {
          supportsHeaders = false;
          break;
        }
        if (target.rxFilter != null) {
          await sendCommand(
            'ATCRA${target.rxFilter}',
            timeout: const Duration(milliseconds: 1000),
          );
        } else {
          await sendCommand('ATCRA', timeout: const Duration(milliseconds: 1000));
        }

        if (target.sessionCmd != null) {
          await sendCommand(
            target.sessionCmd!,
            timeout: const Duration(milliseconds: 1200),
          );
        }

        final raw = await sendCommand(
          target.readDtcCmd,
          timeout: const Duration(milliseconds: 2200),
          logToTerminal: true,
        );

        final compact = raw.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
        if (compact.contains('5902')) {
          activeHeader = target.txHeader;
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
  /// Note: Clears soft/electrical faults; Airbag Crash Data stored in EEPROM cannot be cleared via OBD.
  Future<({bool success, String? respondedHeader})> clearUdsModuleDtcs(
    DiagnosticModule module,
    VehicleBrandProfile brand, {
    String? preferredHeader,
  }) async {
    final targets = UdsModuleProfiles.targetsFor(module, brand);
    final ordered = <UdsTargetConfig>[
      if (preferredHeader != null)
        ...targets.where((t) => t.txHeader == preferredHeader),
      ...targets.where((t) => t.txHeader != preferredHeader),
    ];

    bool cleared = false;
    String? headerUsed;

    try {
      for (final target in ordered) {
        final shResp = await sendCommand(
          'ATSH${target.txHeader}',
          timeout: const Duration(milliseconds: 1200),
          logToTerminal: true,
        );
        if (shResp.contains('?') || shResp.toUpperCase().contains('ERROR')) {
          break;
        }
        if (target.rxFilter != null) {
          await sendCommand('ATCRA${target.rxFilter}', timeout: const Duration(milliseconds: 1000));
        } else {
          await sendCommand('ATCRA', timeout: const Duration(milliseconds: 1000));
        }
        if (target.sessionCmd != null) {
          await sendCommand(target.sessionCmd!, timeout: const Duration(milliseconds: 1200));
        }

        final raw = await sendCommand(
          target.clearDtcCmd,
          timeout: const Duration(milliseconds: 2500),
          logToTerminal: true,
        );
        if (ObdParser.isUdsClearSuccess(raw)) {
          cleared = true;
          headerUsed = target.txHeader;
          break;
        }
      }
    } finally {
      await _restoreStandardObdHeaders();
    }

    return (success: cleared, respondedHeader: headerUsed);
  }

  Future<void> _restoreStandardObdHeaders() async {
    try {
      await sendCommand('ATCRA', timeout: const Duration(milliseconds: 1000));
      await sendCommand('ATSH7DF', timeout: const Duration(milliseconds: 1000));
    } catch (_) {}
  }

  void dispose() {
    _incomingSub?.cancel();
    if (_activeCompleter != null && !_activeCompleter!.isCompleted) {
      _activeCompleter!.complete('DISPOSED');
    }
  }
}
