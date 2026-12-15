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
        upper.contains('?') ||
        upper.contains('ERROR');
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
  /// Handles both single-frame and ISO-TP multi-frame (0:, 1:, 2:) CAN payloads.
  static List<String> parseDtcCodes(String raw, {required int responseModeByte}) {
    if (isErrorResponse(raw)) return [];
    final modeHex = responseModeByte.toRadixString(16).toUpperCase().padLeft(2, '0');
    final lines = cleanLines(raw);
    final hexStream = StringBuffer();

    final hasIsoTp = lines.any((l) => RegExp(r'^[0-9A-Fa-f]:').hasMatch(l));
    if (hasIsoTp) {
      for (final line in lines) {
        final match = RegExp(r'^[0-9A-Fa-f]:\s*(.*)$').firstMatch(line);
        if (match != null) {
          hexStream.write(match.group(1)!.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase());
        }
      }
    } else {
      for (final line in lines) {
        final compact = line.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
        if (compact.contains(modeHex)) {
          hexStream.write(compact);
        }
      }
    }

    var fullHex = hexStream.toString();
    final idx = fullHex.indexOf(modeHex);
    if (idx == -1) return [];
    fullHex = fullHex.substring(idx + 2);

    // On CAN (ISO 15765-4), the byte immediately after 43/47/4A is often the DTC count.
    // Heuristic: if fullHex length is odd in bytes (e.g. 1 + 2*N bytes), strip leading count byte.
    final bytes = _hexToBytes(fullHex);
    int offset = 0;
    if (bytes.length >= 3 && bytes.length.isOdd && bytes[0] <= 20) {
      offset = 1;
    }

    final codes = <String>{};
    for (int i = offset; i + 1 < bytes.length; i += 2) {
      final b1 = bytes[i];
      final b2 = bytes[i + 1];
      if (b1 == 0x00 && b2 == 0x00) continue;
      final code = decodeTwoByteDtc(b1, b2);
      if (code != null) codes.add(code);
    }
    return codes.toList();
  }

  /// Decodes UDS Service 0x19 Sub-function 0x02 (ReadDTCInformation) responses.
  /// Format: 59 02 <statusMask> [<DTC_HI> <DTC_MID> <DTC_LO> <status>]...
  static List<String> parseUdsDtcs(String raw) {
    if (isErrorResponse(raw)) return [];
    final lines = cleanLines(raw);
    final hexStream = StringBuffer();

    final hasIsoTp = lines.any((l) => RegExp(r'^[0-9A-Fa-f]:').hasMatch(l));
    if (hasIsoTp) {
      for (final line in lines) {
        final m = RegExp(r'^[0-9A-Fa-f]:\s*(.*)$').firstMatch(line);
        if (m != null) {
          hexStream.write(
            m.group(1)!.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase(),
          );
        }
      }
    } else {
      for (final line in lines) {
        final compact = line.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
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

  /// Checks if a UDS ClearDiagnosticInformation (14 FF FF FF) command succeeded (response 0x54).
  static bool isUdsClearSuccess(String raw) {
    if (isErrorResponse(raw)) return false;
    final compact = raw.replaceAll(RegExp(r'[^0-9A-Fa-f]'), '').toUpperCase();
    if (compact.contains('7F14')) return false; // UDS Negative Response
    return compact.contains('54');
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
