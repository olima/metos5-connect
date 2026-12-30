# METOS Connect

**BLE field commissioning and diagnostics app for METOS 5 weather stations**

METOS Connect is a cross-platform mobile app (Flutter, Android/iOS) that lets field technicians, distribution partners and growers commission, configure and diagnose METOS 5 weather stations on site via Bluetooth Low Energy (BLE), without a laptop or USB cable.

The project is developed as the portfolio for the course *Project: Software Engineering (DLMCSPSE01)* at IU International University of Applied Sciences, with the approval of Pessl Instruments GmbH. After the course, the app will be published on Google Play and the App Store.

## Main features

| Feature | Requirement | Status |
|---|---|---|
| Scan for nearby devices and connect to a METOS station | FR-01, FR-02 | implemented |
| System information and sensor overview, sensor test | FR-03, FR-04 | implemented |
| Sensor settings, LTE/WiFi configuration, factory reset, restart | FR-05 | implemented |
| Rebuild the sensor map after changing sensor settings | FR-05 | implemented (firmware with command 0x0E) |
| Log retrieval and diagnostics | FR-06, FR-07 | planned |
| Demo mode with a simulated station (no hardware needed) | FR-08 | implemented |
| Radar view of nearby devices by estimated distance | FR-01, FR-11 | implemented |
| Signal analyzer: live RSSI, filtering, distance estimation with calibration | FR-11 | implemented (field test pending) |
| Offline data collection with store-and-forward upload | FR-09 | planned |

The full list of user stories is in [docs/02-Requirements/requirements.md](docs/02-Requirements/requirements.md).

## Scan filter (test build / store build)

Every build, the store build included, lists METOS devices as cards and the
other Bluetooth devices folded in one row at the end (decision of 29 Dec 2026).
The others can be opened in the signal analyzer but not connected.

| Build | Scan list | Command |
|---|---|---|
| default (test and store) | METOS devices first, other devices folded | `flutter run` / `flutter build apk --release` |
| locked down (optional) | METOS devices only | `flutter build apk --release --dart-define=METOS_ONLY=true` |

See [ADR-0003](docs/03-Architecture-documentation/adr/0003-build-flavors-scan-filter.md).

## Repository structure

```
lib/
  app/        theme, colors
  domain/     models, StationRepository interface, signal analysis (pure Dart)
  data/       protocol codec + request layer, BLE adapter (universal_ble),
              demo station, local storage
  ui/         screens: scan, station, sensors, configuration, signal analyzer
test/         unit and widget tests (no Bluetooth needed)
prototype/    reference copy of the author's 2026 prototype code (not built)
docs/
  01-Project-management/         project profile, plan, phase submissions
  02-Requirements/               user stories, non-functional requirements, glossary
  03-Architecture-documentation/ UML diagrams (PlantUML sources), architecture, decision records, UI design
  04-Releases/                   release notes with screenshots
.github/workflows/               CI pipeline (static analysis and tests on every push)
```

## Documentation

- Project documentation (PDF): [docs/01-Project-management](docs/01-Project-management)
- Architecture: [docs/03-Architecture-documentation/architecture.md](docs/03-Architecture-documentation/architecture.md)
- Architecture decision records: [docs/03-Architecture-documentation/adr](docs/03-Architecture-documentation/adr)
- UI design and prototypes: [docs/03-Architecture-documentation/ui-design](docs/03-Architecture-documentation/ui-design)
- Release notes: [docs/04-Releases](docs/04-Releases), changes: [CHANGELOG.md](CHANGELOG.md)

## Installation and running

### Requirements

- Flutter 3.41 (Dart 3.11) or newer, Android SDK 36
- Android phone with Bluetooth LE, or an iPhone (the iOS build needs a Mac with Xcode)
- A METOS 5 station with BLE firmware 2.09 or newer — **or the demo station** built into the app

### Run from source

```
flutter pub get
flutter test              # unit and widget tests
flutter run               # on a connected phone (USB debugging on)
```

### Build the Android app (.apk)

```
flutter build apk --release
# -> build/app/outputs/flutter-apk/app-release.apk
```

### First steps in the app

1. Allow "Nearby devices" (Bluetooth) when asked.
2. Tap **Demo device** to try all functions without hardware, or tap a device marked **METOS**.
3. The station advertises about every 10 s to save energy; connecting can take 10–25 s and several attempts — the app retries automatically.
4. In the device screen: device info, sensor list, sensor test, sensor settings, LTE/WiFi configuration, signal analyzer, restart.
5. Signal analyzer: hold the phone 1 m from the station and tap **At 1 m** once to calibrate the distance estimate.

## Author

Otávio da Rocha Lima – IU International University of Applied Sciences, M.Sc. Computer Science
