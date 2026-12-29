// Decoders/encoders against payloads recorded from a real METOS 5 station
// (S/N 05000107, firmware 2.09, station log of 28 Dec 2026).

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:metos_connect/domain/models/models.dart';

Uint8List hex(String s) {
  final c = s.replaceAll(RegExp(r'\s'), '');
  return Uint8List.fromList(
      [for (var i = 0; i < c.length; i += 2) int.parse(c.substring(i, i + 2), radix: 16)]);
}

void main() {
  // Payload of the 0x88 SYS_INFO_RESP frame (header removed).
  final sysInfo = hex('0209 0505 1D00 AA010000 50000000 07010005'
      '323032362D31312D32302031343A33343A3030000000'
      '4D65746F732076352E30204C5445496F542053746174696F6E20202020202020000000000000'
      '01 2C010000 2C010000 58020000 00000000 00000000 00000000 00');

  group('SysInfo', () {
    test('real station payload', () {
      final s = SysInfo.fromBytes(sysInfo);
      expect(s.fwVersion, 'v2.09');
      expect(s.hwVersion, 'v5.05');
      expect(s.serial, '05000107');
      expect(s.fwRevision, '2026-11-20 14:34:00');
      expect(s.deviceDesc, 'Metos v5.0 LTEIoT Station');
      expect(s.measRunning, isTrue);
      expect(s.measInterval, 300);
      expect(s.logInterval, 300);
      expect(s.transmitInterval, 600);
      expect(s.gnssValid, isFalse);
    });

    test('encode/decode round trip', () {
      final a = SysInfo.fromBytes(sysInfo);
      final b = SysInfo.fromBytes(a.toBytes());
      expect(b.serial, a.serial);
      expect(b.fwRevision, a.fwRevision);
      expect(b.transmitInterval, a.transmitInterval);
    });

    test('too short payload is rejected', () {
      expect(() => SysInfo.fromBytes(Uint8List(40)), throwsFormatException);
    });
  });

  group('SensorInfo', () {
    final list = hex('02'
        '0100 0700 424154545200 6D560000000000000000 00 02 00 01'
        '0200 1E00 534F4C504E00 6D560000000000000000 00 02 00 01');

    test('real sensor list (battery + solar panel)', () {
      final s = SensorInfo.listFromBytes(list);
      expect(s, hasLength(2));
      expect(s[0].shortName, 'BATTR');
      expect(s[0].unit, 'mV');
      expect(s[0].sensCode, 0x0007);
      expect(s[0].attributes.label, 'LAST');
      expect(s[1].shortName, 'SOLPN');
      expect(s[1].channel, 2);
    });

    test('round trip', () {
      expect(SensorInfo.listToBytes(SensorInfo.listFromBytes(list)), list);
    });

    test('count larger than the data does not overrun', () {
      final cut = Uint8List.fromList([5, ...list.sublist(1, 25)]);
      expect(SensorInfo.listFromBytes(cut), hasLength(1));
    });
  });

  group('SensorMeas', () {
    test('round trip incl. negative value and division factor', () {
      const m = SensorMeas(
          channel: 3, sensCode: 0x0010, status: 0, rawValue: -125, valueType: 2,
          shortName: 'HCAT', unit: '°C', divFactor: 10);
      final back = SensorMeas.listFromBytes(SensorMeas.listToBytes([m])).single;
      expect(back.rawValue, -125);
      expect(back.value, -12.5);
      expect(back.divFactor, 10);
      expect(back.shortName, 'HCAT');
    });

    test('division factor 0 is treated as 1', () {
      const m = SensorMeas(
          channel: 1, sensCode: 7, status: 0, rawValue: 6300, valueType: 0,
          shortName: 'BATTR', unit: 'mV', divFactor: 0);
      expect(SensorMeas.listFromBytes(SensorMeas.listToBytes([m])).single.divFactor, 1);
    });
  });

  group('SensSettings', () {
    final real = hex('000101000000 E8030000 00000000 E8030000 00000000 0101010100 00010000'
        'E8030000 00000000 E8030000 00000000 00');

    test('real settings', () {
      final s = SensSettings.fromBytes(real);
      expect(s.rainGaugeRes, 1);
      expect(s.analogSens1ScaleEnd, 1000);
      expect(s.uswsType, 1);
      expect(s.temp2Type, 1);
      expect(s.frostMonitoring, isFalse);
    });

    test('round trip is byte-identical (48 bytes)', () {
      expect(SensSettings.fromBytes(real).toBytes(), real);
    });

    test('bytes 10..13 = analog sensor 1 offset (payload test of the spike)', () {
      final s = SensSettings.fromBytes(real)..analogSens1Offset = 0x0D0A0A0D;
      expect(s.toBytes().sublist(10, 14), [0x0D, 0x0A, 0x0A, 0x0D]);
    });
  });

  group('LteConfig', () {
    test('encodes to 317 bytes and back', () {
      final c = LteConfig(
        apnName: 'iot.1nce.net',
        login: 'user',
        password: 'p@ss',
        rat: LteRat.onlyCatM1,
        customRemoteAddress: 'data.example.org',
        customRemotePort: 5000,
        wifiSsid: 'Orchard-AP',
        simSelection: LteSim.eSim,
      );
      final b = c.toBytes();
      expect(b.length, LteConfig.byteLength);
      final d = LteConfig.fromBytes(b);
      expect(d.apnName, 'iot.1nce.net');
      expect(d.rat, LteRat.onlyCatM1);
      expect(d.customRemotePort, 5000);
      expect(d.wifiSsid, 'Orchard-AP');
      expect(d.simSelection, LteSim.eSim);
      expect(d.ipAddr, '80.122.185.10');
    });

    test('too long strings are cut and keep the 0 terminator', () {
      final c = LteConfig(apnName: 'x' * 100);
      final d = LteConfig.fromBytes(c.toBytes());
      expect(d.apnName.length, 63);
    });
  });

  group('SensorMapResult', () {
    test('parses a new map with discarded records', () {
      // restored = 0, 12 sensors, 300 records (0x012C) not uploaded
      final r = SensorMapResult.fromBytes(Uint8List.fromList([0, 12, 0x2C, 0x01, 0, 0]));
      expect(r.unchanged, isFalse);
      expect(r.sensorCount, 12);
      expect(r.pendingRecords, 300);
      expect(r.discardedRecords, 300);
    });

    test('an unchanged map discards nothing', () {
      final r = SensorMapResult.fromBytes(Uint8List.fromList([1, 2, 5, 0, 0, 0]));
      expect(r.unchanged, isTrue);
      expect(r.discardedRecords, 0);
    });

    test('round trip and short payload', () {
      const r = SensorMapResult(unchanged: false, sensorCount: 200, pendingRecords: 70000);
      final back = SensorMapResult.fromBytes(r.toBytes());
      expect(back.sensorCount, 200);
      expect(back.pendingRecords, 70000);
      expect(() => SensorMapResult.fromBytes(Uint8List(5)), throwsFormatException);
    });
  });

  test('ModuleType from value', () {
    expect(ModuleType.fromValue(0), ModuleType.lteIot);
    expect(ModuleType.fromValue(1), ModuleType.wifi);
    expect(ModuleType.fromValue(-1), ModuleType.unknown);
    expect(ModuleType.fromValue(42), ModuleType.unknown);
  });
}
