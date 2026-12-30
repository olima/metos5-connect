// Signal analyzer with the demo device: readings arrive once per second and
// a distance estimate is shown.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:metos_connect/data/demo/simulated_station_repository.dart';
import 'package:metos_connect/ui/common/common_widgets.dart';
import 'package:metos_connect/ui/signal/signal_analyzer_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('signal analyzer shows a distance estimate', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = SimulatedStationRepository(
        seed: 3, latency: Duration.zero, connectStep: Duration.zero);
    await tester.runAsync(repo.connect);

    await tester.pumpWidget(MaterialApp(
      scaffoldMessengerKey: messengerKey,
      home: SignalAnalyzerScreen.connected(station: repo, deviceName: 'METOS5-DEMO'),
    ));
    expect(find.text('Waiting for the first reading…'), findsOneWidget);

    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 50)); // simulated RSSI read
    }
    expect(find.textContaining('Estimated distance'), findsOneWidget);
    expect(find.textContaining('≈ '), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  });
}
