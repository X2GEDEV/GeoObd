import '../models/dtc_code.dart';

class ObdParser {
  /// Cleans raw ELM327 output by removing prompts, status banners, and whitespace.
  static List<String> cleanLines(String raw) {
    return raw
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.replaceAll('>', '').trim())
        .where((line) =>
            line.isNotEmpty &&
            !line.toUpperCase().startsWith('SEARCHING') &&
            !line.toUpperCase().startsWith('BUS INIT') &&
            !line.toUpperCase().startsWith('STOPPED'))
        .toList();
  }

  static bool isErrorResponse(String raw) {
    final upper = raw.toUpperCase();
    return upper.contains('NO DATA') ||
        upper.contains('UNABLE TO CONNECT') ||
        upper.contains('CAN ERROR') ||
        upper.contains('BUS ERROR') ||
        upper.contains('BUS BUSY') ||
        upper.contains('DATA ERROR') ||
        upper.contains('FB ERROR') ||
        upper.contains('BUFFER FULL') ||
        upper.contains('LV RESET') ||
        upper.contains('ACT ALERT') ||
        upper.contains('LP ALERT') ||
        upper.contains('STOPPED') ||
        upper.contains('TIMEOUT') ||
        upper.contains('NOT CONNECTED') ||
        upper.contains('DISPOSED') ||
        upper.contains('?') ||
        upper.contains('ERROR');
  }

  /// Returns true only if the line consists purely of hexadecimal characters and whitespace.
  /// Prevents English adapter status/error text from ever being parsed as fake DTCs.
  static bool _isPureHexLine(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return false;
    return RegExp(r'^[0-9A-Fa-f\s]+$').hasMatch(trimmed);
  }

  /// Extracts payload bytes for a Mode 01/02 response such as "41 0C 1A F8" or "410C1AF8".
  static List<int>? extractModePayload(
    String raw, {
    required int expectedModeResponse, // e.g. 0x41 for Mode 01
    required int expectedPid, // e.g. 0x0C
  }) {
    if (isErrorResponse(raw)) return null;
    final modeHex = expectedModeResponse.toRadixString(16).toUpperCase().padLeft(2, '0');
    final pidHex = expectedPid.toRadixString(16).toUpperCase().padLeft(2, '0');
    final marker = '$modeHex$pidHex';

    for (final line in cleanLines(raw)) {
      final compact = line.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
      final idx = compact.indexOf(marker);
      if (idx == -1) continue;
      final payloadHex = compact.substring(idx + marker.length);
      if (payloadHex.length < 2) continue;
      return _hexToBytes(payloadHex);
    }
    return null;
  }

  /// Parses supported PIDs bitmask from 0100 / 0120 / 0140 responses.
  static Set<String> parseSupportedPids(String raw, int basePid) {
    final bytes = extractModePayload(
      raw,
      expectedModeResponse: 0x41,
      expectedPid: basePid,
    );
    if (bytes == null || bytes.length < 4) return {};

    final supported = <String>{};
    for (int byteIdx = 0; byteIdx < 4; byteIdx++) {
      final value = bytes[byteIdx];
      for (int bit = 0; bit < 8; bit++) {
        if ((value & (1 << (7 - bit))) != 0) {
          final pidNumber = basePid + (byteIdx * 8) + bit + 1;
          final hexPid = pidNumber.toRadixString(16).toUpperCase().padLeft(2, '0');
          supported.add('01$hexPid');
        }
      }
    }
    return supported;
  }

  /// Parses adapter voltage from ATRV response like "14.2V" or "12.6V".
  static double? parseAdapterVoltage(String raw) {
    final match = RegExp(r'(\d{1,2}\.\d{1,2})').firstMatch(raw);
    if (match == null) return null;
    return double.tryParse(match.group(1)!);
  }

  /// Parses Mode 03 (0x43), Mode 07 (0x47), or Mode 0A (0x4A) DTC strings.
  /// Strictly rejects non-hex adapter error text and parses each ECU response independently
  /// so multi-ECU replies (e.g. Engine "43 00" + TCM "43 00") never combine into fake DTCs.
  static List<String> parseDtcCodes(String raw, {required int responseModeByte}) {
    if (isErrorResponse(raw)) return [];
    final modeHex = responseModeByte.toRadixString(16).toUpperCase().padLeft(2, '0');
    final reqModeHex = (responseModeByte - 0x40).toRadixString(16).toUpperCase().padLeft(2, '0');
    final lines = cleanLines(raw);
    final codes = <String>{};

    // Split into ISO-TP multi-frame groups (0:, 1:, 2:) vs single-frame ECU lines.
    final isoGroups = <StringBuffer>[];
    final singleLines = <String>[];

    for (final line in lines) {
      final isoMatch = RegExp(r'^([0-9A-Fa-f]):\s*(.*)$').firstMatch(line);
      if (isoMatch != null) {
        final frameIndex = isoMatch.group(1)!.toUpperCase();
        final payload = isoMatch.group(2)!.trim();
        if (!_isPureHexLine(payload)) continue;
        if (frameIndex == '0' || isoGroups.isEmpty) {
          isoGroups.add(StringBuffer());
        }
        isoGroups.last.write(payload.replaceAll(RegExp(r'\s+'), '').toUpperCase());
      } else {
        if (!_isPureHexLine(line)) continue;
        final compact = line.replaceAll(RegExp(r'\s+'), '').toUpperCase();
        // Skip bare ISO-TP length headers like "00A" or "014"
        if (compact.length <= 3) continue;
        // Skip UDS/OBD negative responses like 7F0311 / 7F0711 / 7F0A11
        if (compact.contains('7F$reqModeHex')) continue;
        singleLines.add(compact);
      }
    }

    // 1. Parse each ISO-TP multi-frame ECU response independently
    for (final buf in isoGroups) {
      _extractDtcsFromSingleEcuHex(buf.toString(), modeHex, codes, isCanIsoTp: true);
    }

    // 2. Parse each single-frame ECU line independently (never concatenate different ECUs!)
    for (final compact in singleLines) {
      _extractDtcsFromSingleEcuHex(compact, modeHex, codes, isCanIsoTp: false);
    }

    return codes.toList();
  }

  static void _extractDtcsFromSingleEcuHex(
    String compactHex,
    String modeHex,
    Set<String> outCodes, {
    required bool isCanIsoTp,
  }) {
    var hex = compactHex;
    // Strip optional 29-bit CAN header (e.g. 18DAF110 06 43...) or 11-bit CAN header (7E8 06 43...)
    if (hex.startsWith('18DAF1') && hex.length >= 12) {
      hex = hex.substring(8);
    } else if (hex.startsWith('7E') && hex.length >= 6 && hex.substring(3).contains(modeHex)) {
      final afterHeader = hex.substring(3);
      final modePos = afterHeader.indexOf(modeHex);
      if (modePos == 0 || modePos == 2) {
        hex = afterHeader.substring(modePos);
      }
    }

    final idx = hex.indexOf(modeHex);
    if (idx == -1 || idx.isOdd) return;
    final payloadHex = hex.substring(idx + 2);
    if (payloadHex.length < 2) return;

    final bytes = _hexToBytes(payloadHex);
    if (bytes.isEmpty) return;

    // If all bytes are 0x00, ECU reports zero trouble codes
    if (bytes.every((b) => b == 0x00)) return;

    // Detect CAN format (ISO 15765-4): first byte after 43/47/4A is exact DTC count N.
    // Handles both exact odd-length frames (e.g. 43 01 03 00) AND even-length padded frames
    // (e.g. 43 01 03 00 00 where trailing 00 is CAN padding).
    int offset = 0;
    int maxPairs = bytes.length ~/ 2;

    if (isCanIsoTp || bytes.length.isOdd) {
      final count = bytes[0];
      if (count == 0) return;
      if (count <= 40 && (bytes.length - 1) >= count * 2) {
        offset = 1;
        maxPairs = count;
      }
    } else if (bytes.length >= 4 &&
        bytes[0] >= 1 &&
        bytes[0] <= 20 &&
        bytes.last == 0x00 &&
        (bytes.length - 2) == bytes[0] * 2) {
      // Even-length CAN frame with 1 trailing zero padding byte (e.g. 43 01 04 20 00)
      offset = 1;
      maxPairs = bytes[0];
    } else if (bytes.length == 2 && bytes[0] == 0x00) {
      return;
    }

    int decodedCount = 0;
    for (int i = offset; i + 1 < bytes.length && decodedCount < maxPairs; i += 2) {
      final b1 = bytes[i];
      final b2 = bytes[i + 1];
      if ((b1 == 0x00 && b2 == 0x00) || (b1 == 0xFF && b2 == 0xFF)) continue;
      final code = decodeTwoByteDtc(b1, b2);
      if (code != null && RegExp(r'^[PCBU][0-3][0-9A-F]{3}$').hasMatch(code)) {
        outCodes.add(code);
        decodedCount++;
      }
    }
  }

  /// Decodes UDS Service 0x19 Sub-function 0x02 (ReadDTCInformation) responses.
  /// Format: 59 02 <statusMask> [<DTC_HI> <DTC_MID> <DTC_LO> <status>]...
  static List<String> parseUdsDtcs(String raw) {
    if (isErrorResponse(raw)) return [];
    final lines = cleanLines(raw);
    final hexStream = StringBuffer();

    final hasIsoTp = lines.any((l) => RegExp(r'^[0-9A-Fa-f]:').hasMatch(l));
    for (final line in lines) {
      final m = RegExp(r'^([0-9A-Fa-f]):\s*(.*)$').firstMatch(line);
      if (m != null) {
        final payload = m.group(2)!.trim();
        if (!_isPureHexLine(payload)) continue;
        hexStream.write(payload.replaceAll(RegExp(r'\s+'), '').toUpperCase());
      } else if (!hasIsoTp) {
        if (!_isPureHexLine(line)) continue;
        final compact = line.replaceAll(RegExp(r'\s+'), '').toUpperCase();
        if (compact.contains('7F19')) continue;
        if (compact.length > 4) hexStream.write(compact);
      }
    }

    final fullHex = hexStream.toString();
    final idx = fullHex.indexOf('5902');
    if (idx == -1) return [];

    // Skip "5902" + 1-byte statusAvailabilityMask (6 hex chars total)
    if (fullHex.length < idx + 6) return [];
    final payloadHex = fullHex.substring(idx + 6);
    final bytes = _hexToBytes(payloadHex);

    final codes = <String>{};
    // Each UDS DTC record is 4 bytes: [DTC_HI, DTC_MID, DTC_LO (FTB), Status]
    for (int i = 0; i + 3 < bytes.length; i += 4) {
      final b1 = bytes[i];
      final b2 = bytes[i + 1];
      if (b1 == 0x00 && b2 == 0x00) continue;
      final code = decodeTwoByteDtc(b1, b2);
      if (code != null) codes.add(code);
    }
    return codes.toList();
  }

  /// Checks if Mode 04 (Clear DTCs) succeeded with a genuine positive response 0x44.
  /// Rejects negative responses (7F 04 XX), timeouts, and error text.
  static ({bool ok, bool conditionsNotMet, String raw}) parseClearMode04Result(String raw) {
    if (isErrorResponse(raw)) {
      return (ok: false, conditionsNotMet: false, raw: raw);
    }
    final lines = cleanLines(raw);
    bool hasPositive44 = false;
    bool hasConditionsNotMet = false;

    for (final line in lines) {
      if (!_isPureHexLine(line)) continue;
      final compact = line.replaceAll(RegExp(r'\s+'), '').toUpperCase();
      if (compact.contains('7F0422') || compact.contains('7F04')) {
        hasConditionsNotMet = true;
      } else if (compact == '44' ||
          compact.startsWith('44') ||
          (compact.startsWith('7E') && compact.contains('44'))) {
        hasPositive44 = true;
      }
    }

    return (
      ok: hasPositive44 && !hasConditionsNotMet,
      conditionsNotMet: hasConditionsNotMet,
      raw: raw,
    );
  }

  /// Checks if a UDS ClearDiagnosticInformation (14 FF FF FF) command succeeded (response 0x54).
  static bool isUdsClearSuccess(String raw) {
    if (isErrorResponse(raw)) return false;
    for (final line in cleanLines(raw)) {
      if (!_isPureHexLine(line)) continue;
      final compact = line.replaceAll(RegExp(r'\s+'), '').toUpperCase();
      if (compact.contains('7F14')) return false;
      if (compact == '54' || compact.startsWith('54') || compact.endsWith('54')) {
        return true;
      }
    }
    return false;
  }

  /// Decodes two standard OBD-II DTC bytes into P/C/B/U + 4 hex digits.
  static String? decodeTwoByteDtc(int b1, int b2) {
    if (b1 == 0 && b2 == 0) return null;
    const prefixes = ['P', 'C', 'B', 'U'];
    final prefix = prefixes[(b1 >> 6) & 0x03];
    final digit1 = (b1 >> 4) & 0x03;
    final digit2 = b1 & 0x0F;
    final digit3 = (b2 >> 4) & 0x0F;
    final digit4 = b2 & 0x0F;
    return '$prefix'
        '${digit1.toRadixString(16).toUpperCase()}'
        '${digit2.toRadixString(16).toUpperCase()}'
        '${digit3.toRadixString(16).toUpperCase()}'
        '${digit4.toRadixString(16).toUpperCase()}';
  }

  /// Parses Mode 09 PID 02 (VIN) from ISO-TP multi-frame CAN or KWP hex output.
  static String? parseVin(String raw) {
    if (isErrorResponse(raw)) return null;
    final lines = cleanLines(raw);
    final hexBuffer = StringBuffer();

    for (final line in lines) {
      final frameMatch = RegExp(r'^[0-9A-Fa-f]:\s*(.*)$').firstMatch(line);
      final cleaned = (frameMatch != null ? frameMatch.group(1)! : line)
          .replaceAll(RegExp(r'[^0-9A-Fa-f]'), '')
          .toUpperCase();
      // Skip bare length lines like "014"
      if (cleaned.length <= 4) continue;
      hexBuffer.write(cleaned);
    }

    final fullHex = hexBuffer.toString();
    final idx = fullHex.indexOf('4902');
    if (idx == -1) return null;

    var payload = fullHex.substring(idx + 4);
    // Strip leading message count byte (typically 01)
    if (payload.startsWith('01')) {
      payload = payload.substring(2);
    }
    final bytes = _hexToBytes(payload);
    final chars = StringBuffer();
    for (final b in bytes) {
      if (b >= 0x30 && b <= 0x5A) {
        final c = String.fromCharCode(b);
        if (RegExp(r'[A-HJ-NPR-Z0-9]').hasMatch(c)) {
          chars.write(c);
        }
      }
      if (chars.length == 17) break;
    }
    final vin = chars.toString();
    return vin.length == 17 ? vin : null;
  }

  /// Parses Mode 01 PID 01 (MIL status, DTC count, I/M Readiness monitors).
  static ({bool milOn, int dtcCount, List<ReadinessMonitor> monitors})? parseMonitorStatus(
    String raw,
  ) {
    final bytes = extractModePayload(
      raw,
      expectedModeResponse: 0x41,
      expectedPid: 0x01,
    );
    if (bytes == null || bytes.length < 4) return null;

    final a = bytes[0];
    final b = bytes[1];
    final c = bytes[2];
    final d = bytes[3];

    final milOn = (a & 0x80) != 0;
    final dtcCount = a & 0x7F;

    // Bit definitions per SAE J1979 for spark ignition engines
    final monitors = <ReadinessMonitor>[
      ReadinessMonitor(
        nameEn: 'Misfire Monitoring',
        nameKa: 'აფეთქების გამოტოვება (Misfire)',
        supported: (b & 0x01) != 0,
        ready: (b & 0x10) == 0,
      ),
      ReadinessMonitor(
        nameEn: 'Fuel System',
        nameKa: 'საწვავის სისტემა',
        supported: (b & 0x02) != 0,
        ready: (b & 0x20) == 0,
      ),
      ReadinessMonitor(
        nameEn: 'Comprehensive Components',
        nameKa: 'ძირითადი კომპონენტები',
        supported: (b & 0x04) != 0,
        ready: (b & 0x40) == 0,
      ),
      ReadinessMonitor(
        nameEn: 'Catalyst Monitor',
        nameKa: 'კატალიზატორი',
        supported: (c & 0x01) != 0,
        ready: (d & 0x01) == 0,
      ),
      ReadinessMonitor(
        nameEn: 'Evaporative System (EVAP)',
        nameKa: 'საწვავის ორთქლის სისტემა (EVAP)',
        supported: (c & 0x04) != 0,
        ready: (d & 0x04) == 0,
      ),
      ReadinessMonitor(
        nameEn: 'Oxygen Sensor (O2)',
        nameKa: 'ჟანგბადის სენსორი (ლამბდა)',
        supported: (c & 0x20) != 0,
        ready: (d & 0x20) == 0,
      ),
      ReadinessMonitor(
        nameEn: 'O2 Sensor Heater',
        nameKa: 'ლამბდა სენსორის გამათბობელი',
        supported: (c & 0x40) != 0,
        ready: (d & 0x40) == 0,
      ),
      ReadinessMonitor(
        nameEn: 'EGR / VVT System',
        nameKa: 'EGR / VVT სისტემა',
        supported: (c & 0x80) != 0,
        ready: (d & 0x80) == 0,
      ),
    ];

    return (milOn: milOn, dtcCount: dtcCount, monitors: monitors);
  }

  static List<int> _hexToBytes(String hex) {
    final result = <int>[];
    for (int i = 0; i + 1 < hex.length; i += 2) {
      final parsed = int.tryParse(hex.substring(i, i + 2), radix: 16);
      if (parsed != null) result.add(parsed);
    }
    return result;
  }
}
