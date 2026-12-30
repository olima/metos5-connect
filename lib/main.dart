// METOS Connect — commissioning, configuration and diagnosis of
// METOS 5 weather stations over Bluetooth LE.
//
// Architecture (see docs/03-Architecture-documentation):
//   ui/      screens (Flutter widgets)
//   domain/  models, StationRepository port, signal analysis (pure Dart)
//   data/    protocol codec + link, BLE adapter (universal_ble), demo station

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:universal_ble/universal_ble.dart';

import 'app/theme.dart';
import 'ui/common/common_widgets.dart';
import 'ui/scan/scan_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  UniversalBle.setLogLevel(BleLogLevel.none);
  // The bundled Inter font is SIL OFL: list it on the licence page.
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/inter/OFL.txt');
    yield LicenseEntryWithLineBreaks(const ['Inter font'], text);
  });
  runApp(const MetosConnectApp());
}

class MetosConnectApp extends StatelessWidget {
  const MetosConnectApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeNotifier,
        builder: (context, mode, _) => MaterialApp(
          title: 'METOS 5 Connect',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: messengerKey,
          theme: lightTheme(),
          darkTheme: darkTheme(),
          themeMode: mode,
          home: const ScanScreen(),
        ),
      );
}
