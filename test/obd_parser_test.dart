import 'package:flutter_test/flutter_test.dart';

import 'package:apex_obd_scanner/obd/models/dtc_code.dart';
import 'package:apex_obd_scanner/obd/protocol/dtc_database.dart';
import 'package:apex_obd_scanner/obd/protocol/obd_parser.dart';
import 'package:apex_obd_scanner/obd/protocol/obd_pid_registry.dart';
import 'package:apex_obd_scanner/obd/services/vin_decoder_service.dart';

void main() {
  group('ObdParser SAE J1979 decoding', () {
    test('decodes Engine RPM (010C) with and without spaces', () {
      final pid = ObdPidRegistry.byId['010C']!;
      final b1 = ObdParser.extractModePayload('41 0C 1A F8', expectedModeResponse: 0x41, expectedPid: 0x0C)!;
      final b2 = ObdParser.extractModePayload('SEARCHING...\r\n410C1AF8\r\n>', expectedModeResponse: 0x41, expectedPid: 0x0C)!;
      expect(pid.decode!(b1), closeTo(1726.0, 0.01));
      expect(pid.decode!(b2), closeTo(1726.0, 0.01));
    });

    test('decodes Coolant Temp (0105) including negative Celsius', () {
      final pid = ObdPidRegistry.byId['0105']!;
      final warm = ObdParser.extractModePayload('410582', expectedModeResponse: 0x41, expectedPid: 0x05)!;
      final cold = ObdParser.extractModePayload('41051E', expectedModeResponse: 0x41, expectedPid: 0x05)!;
      expect(pid.decode!(warm), 90.0); // 130 - 40
      expect(pid.decode!(cold), -10.0); // 30 - 40
    });

    test('decodes Supported PIDs bitmask from 0100', () {
      final supported = ObdParser.parseSupportedPids('4100BE3FA813', 0x00);
      expect(supported.contains('010C'), isTrue);
      expect(supported.contains('010D'), isTrue);
      expect(supported.contains('0105'), isTrue);
      expect(supported.contains('0120'), isTrue);
    });

    test('decodes Mode 03 DTCs including P, C, B, U prefixes', () {
      final codes = ObdParser.parseDtcCodes('43 03 01 71 02 99 C1 00', responseModeByte: 0x43);
      expect(codes, containsAll(['P0171', 'P0299', 'U0100']));
    });

    test('decodes ISO-TP multi-frame Mode 09 PID 02 VIN', () {
      const rawVin = '014\r\n'
          '0: 49 02 01 57 42 41\r\n'
          '1: 50 48 35 43 35 35 42\r\n'
          '2: 41 31 32 33 34 35 36';
      expect(ObdParser.parseVin(rawVin), 'WBAPH5C55BA123456');
    });

    test('parses ATRV adapter voltage', () {
      expect(ObdParser.parseAdapterVoltage('14.2V\r\n>'), closeTo(14.2, 0.001));
    });

    test('looks up bilingual Georgian/English DTC descriptions', () {
      final dtc = DtcDatabase.lookup('P0171', DtcType.stored);
      expect(dtc.titleEn, contains('Too Lean'));
      expect(dtc.titleKa, contains('ღარიბი'));
      expect(dtc.causesKa, isNotEmpty);
    });

    test('decodes extended SAE J1979 live sensors (O2, Catalyst, Lambda, Fuel Rate, Odometer)', () {
      final o2 = ObdPidRegistry.byId['0114']!;
      final o2Bytes = ObdParser.extractModePayload('41148C80', expectedModeResponse: 0x41, expectedPid: 0x14)!;
      expect(o2.decode!(o2Bytes), closeTo(0.70, 0.01));

      final cat = ObdPidRegistry.byId['013C']!;
      final catBytes = ObdParser.extractModePayload('413C16A8', expectedModeResponse: 0x41, expectedPid: 0x3C)!;
      expect(cat.decode!(catBytes), closeTo(540.0, 0.1)); // 0x16A8 = 5800 -> 580 - 40 = 540°C

      final fuelRate = ObdPidRegistry.byId['015E']!;
      final frBytes = ObdParser.extractModePayload('415E00A0', expectedModeResponse: 0x41, expectedPid: 0x5E)!;
      expect(fuelRate.decode!(frBytes), closeTo(8.0, 0.01)); // 160 / 20 = 8.0 L/h

      final odo = ObdPidRegistry.byId['01A6']!;
      final odoBytes = ObdParser.extractModePayload('41A60013026C', expectedModeResponse: 0x41, expectedPid: 0xA6)!;
      expect(odo.decode!(odoBytes), closeTo(124580.4, 0.1));

      expect(ObdPidRegistry.all.length, greaterThanOrEqualTo(65));
    });

    test('decodes VIN WMI and ISO 3779 Model Year offline', () {
      final bmw = VinDecoderService.decodeOffline('WBAPH5C55BA123456');
      expect(bmw.make, 'BMW');
      expect(bmw.year, 2011);
      expect(bmw.bodyType, VehicleBodyType.sedan);

      final suv = VinDecoderService.decodeOffline('5UXCR6C09L9B12345');
      expect(suv.make, 'BMW SUV');
      expect(suv.year, 2020);
      expect(suv.bodyType, VehicleBodyType.suv);
    });

    test('decodes UDS 19 02 ABS and Airbag DTCs and UDS 14 clear response', () {
      final absCodes = ObdParser.parseUdsDtcs('59 02 FF 40 35 00 2F 52 41 00 2F');
      expect(absCodes, containsAll(['C0035', 'C1241']));

      final srsCodes = ObdParser.parseUdsDtcs('0: 59 02 FF 98 01 00\r\n1: 2F 80 50 00 2F');
      expect(srsCodes, containsAll(['B1801', 'B0050']));

      expect(ObdParser.isUdsClearSuccess('54\r\n>'), isTrue);
      expect(ObdParser.isUdsClearSuccess('7F 14 22'), isFalse);

      final clockSpring = DtcDatabase.lookup('B1801', DtcType.stored);
      expect(clockSpring.titleKa, contains('შლეიფი'));
    });

    test('never creates fake DTCs from multi-ECU 43 00 or adapter error text', () {
      expect(ObdParser.parseDtcCodes('43 00\r\n43 00\r\n>', responseModeByte: 0x43), isEmpty);
      expect(ObdParser.parseDtcCodes('7E8 02 43 00\r\n7E9 02 43 00', responseModeByte: 0x43), isEmpty);
      expect(ObdParser.parseDtcCodes('SEARCHING...\r\nUNABLE TO CONNECT', responseModeByte: 0x43), isEmpty);
      expect(ObdParser.parseDtcCodes('BUS BUSY\r\nBUFFER FULL', responseModeByte: 0x43), isEmpty);
      expect(ObdParser.parseDtcCodes('7F 03 11', responseModeByte: 0x43), isEmpty);
      expect(ObdParser.parseDtcCodes('7F 0A 11', responseModeByte: 0x4A), isEmpty);
      // 29-bit CAN (Alfa Romeo / FCA) padded single-frame DTC response
      expect(
        ObdParser.parseDtcCodes('18DAF110 05 43 01 04 20 00', responseModeByte: 0x43),
        contains('P0420'),
      );
    });

    test('strictly validates Mode 04 clear responses', () {
      expect(ObdParser.parseClearMode04Result('44\r\n>').ok, isTrue);
      expect(ObdParser.parseClearMode04Result('7E8 01 44').ok, isTrue);
      final rejected = ObdParser.parseClearMode04Result('7F 04 22');
      expect(rejected.ok, isFalse);
      expect(rejected.conditionsNotMet, isTrue);
      expect(ObdParser.parseClearMode04Result('NO DATA').ok, isFalse);
      expect(ObdParser.parseClearMode04Result('TIMEOUT').ok, isFalse);
    });
  });
}
