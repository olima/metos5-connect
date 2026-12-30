# ADR-0003: Build-time switch for the scan filter

- **Status:** accepted (amended 2026-12-28)
- **Date:** 2026-12-13
- **Related requirements:** FR-01, FR-11

## Context

The published app should only list METOS devices. For the portfolio and for testing, the scan and the signal analyzer must also work with ordinary BLE devices (phones, beacons), so that they can be tested without a METOS station.

## Options considered

1. **Two flavors (`test`, `release`) with one configuration value for the filter** – same code; the filter is decided at build time.
2. **Hidden developer setting in the release app** – one build; risk that end users enable it by accident.
3. **Two separate apps** – duplicated code.

## Decision

Option 1. The test build shows all BLE devices (METOS devices marked, a "METOS only" chip filters the list); the release build filters by the advertised name prefix `METOS`, already in the operating system's scan filter. Devices that are not METOS stations can be analyzed (RSSI) but not connected.

**Amendment (development phase):** the two builds differ in one boolean only. Instead of Gradle product flavors plus Xcode schemes, the switch is a Dart compile-time constant:

```
flutter run                                       # test build: all devices
flutter build apk --release --dart-define=METOS_ONLY=true   # store build
```

(`kMetosOnlyBuild` in `lib/data/ble/station_scanner.dart`). This keeps the Android and iOS projects at their defaults and gives the same result. Real flavors can still be introduced later if the store build needs a different app id or icon.

## Consequences

- The portfolio .apk is built without the define (all devices).
- The CI pipeline runs the tests once; the filter logic is a pure function and covered by unit tests.

## Amendment (29 Dec 2026)

After the UI review the store build also lists other Bluetooth devices, folded in one row at the end of the scan list, so the signal analyzer can be used with them in the field. The `METOS_ONLY` define stays available for a locked-down build and keeps the OS-level name filter.
