// Demo mode (FR-08): the simulated station behaves like the real one.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metos_connect/data/demo/simulated_station_repository.dart';
import 'package:metos_connect/domain/models/models.dart';
import 'package:metos_connect/domain/station_exception.dart';
import 'package:metos_connect/domain/station_repository.dart';
import 'package:metos_connect/ui/common/common_widgets.dart';
import 'package:metos_connect/ui/station/station_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SimulatedStationRepository', () {
    late SimulatedStationRepository s;
    setUp(() => s = SimulatedStationRepository(
        seed: 1, latency: Duration.zero, connectStep: Duration.zero));
    tearDown(() => s.dispose());

    test('commands need a connection', () async {
      await expectLater(s.getSysInfo(), throwsA(isA<StationNotConnectedException>()));
    });

    test('connect goes through connecting -> preparing -> ready', () async {
      final phases = <LinkPhase>[];
      final sub = s.linkState.listen((l) => phases.add(l.phase));
      await s.connect();
      await Future<void>.delayed(Duration.zero);
      expect(phases, [LinkPhase.connecting, LinkPhase.connecting, LinkPhase.preparing, LinkPhase.ready]);
      expect(s.linkInfo.connectAttempts, 2);
      await sub.cancel();
    });

    test('returns the data of the real station', () async {
      await s.connect();
      final info = await s.getSysInfo();
      expect(info.serial, '05000107');
      expect(await s.getModuleInfo(), ModuleType.lteIot);
      final sensors = await s.getSensorList();
      expect(sensors.map((e) => e.shortName), ['BATTR', 'SOLPN']);
    });

    test('settings are stored and read back', () async {
      await s.connect();
      final st = await s.getSensSettings()
        ..analogSens1Offset = 42;
      await s.setSensSettings(st);
      expect((await s.getSensSettings()).analogSens1Offset, 42);

      final cfg = await s.getConfig()
        ..apnName = 'internet';
      await s.setConfig(cfg);
      expect((await s.getConfig()).apnName, 'internet');
      await s.resetConfig();
      expect((await s.getConfig()).apnName, '');
    });

    test('rebuilding the sensor map keeps the demo sensors', () async {
      await s.connect();
      final r = await s.rebuildSensorMap();
      expect(r.unchanged, isTrue);
      expect(r.sensorCount, 2);
      expect(r.discardedRecords, 0);
    });

    test('simulated RSSI stays in a plausible range', () async {
      await s.connect();
      for (var i = 0; i < 50; i++) {
        final r = await s.readRssi();
        expect(r, inInclusiveRange(-100, -30));
      }
    });

    test('reboot closes the connection', () async {
      await s.connect();
      await s.reboot();
      expect(s.currentLinkState.phase, LinkPhase.disconnected);
    });
  });

  testWidgets('device screen connects to the demo device and opens device info',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = SimulatedStationRepository(seed: 2, latency: const Duration(milliseconds: 10));
    await tester.pumpWidget(MaterialApp(
      scaffoldMessengerKey: messengerKey,
      home: StationScreen(station: repo),
    ));

    expect(find.text('Connecting…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4)); // demo connect takes ~3.1 s
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Connected · ready'), findsOneWidget);
    expect(find.text('Run sensor test'), findsOneWidget);
    expect(find.text('Network'), findsOneWidget);

    await tester.tap(find.text('Device info'));
    await tester.pump(); // push route
    await tester.pump(const Duration(milliseconds: 500)); // animation + latency
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('05000107'), findsOneWidget);
    expect(find.text('v2.09'), findsOneWidget);

    // Unmount and let the remaining timers run out.
    await tester.pumpWidget(const SizedBox());
    await repo.dispose();
    await tester.pump(const Duration(seconds: 5));
  });
}
