# METOS 5 Connect v0.2.0

**Released:** 29 Dec 2026 · **Commit:** `2723364` · **Phase:** 2 (development), first tested build

The first version tested end to end on a real METOS 5 device (firmware v2.09, WiFi module) and on a Samsung Android phone. The UI is still the one carried over from the BLE prototype; it is replaced in v0.3.0 by the METOS design language.

## What is in this version

| Area | Feature | Requirement |
|---|---|---|
| Scan | Nearby BLE devices with signal bars, METOS devices marked, "METOS only" filter, demo station at the top | FR-01, FR-08 |
| Connection | Connect with MTU negotiation (247), connection state, connect time and attempts, disconnect | FR-02 |
| Station info | Firmware version and build date, hardware version and ID, scheduler intervals, GNSS position | FR-03 |
| Sensors | Sensor list (channel, short name, value type, unit, bit size) and rebuild of the sensor map over BLE | FR-04 |
| Sensor test | Measures all inputs on request; battery and solar panel shown as level and mV | FR-04, FR-07 |
| Sensor settings | Rain, reed and SENS-1…n input types and resolutions | FR-05 |
| Network | Transfer protocol, custom server with failover to the METOS server, WiFi SSID and password | FR-05 |
| Signal analyzer | Filtered RSSI, 60 s chart, distance estimate with proximity classes and environment factor | FR-11 |
| Maintenance | Restart the device (with confirmation), rename the device on the phone | — |
| Demo mode | Simulated METOS 5 for every screen above, no hardware needed | FR-08 |

Changes in this version, compared with the prototype:

- **Sensor map rebuild over BLE** (`NEW_SENS_CFG 0x0E`): after a change of the sensor settings the device rebuilds its sensor map without the service terminal. See ADR-0005 and the firmware change list kept outside the repository.
- **Scan reliability:** low-latency scan mode, a scan list that keeps devices seen in the last 2 minutes, scanning stops in the background, and pull to refresh clears the list instead of restarting the scan (Android allows at most 5 scan starts in 30 s).
- **Clean disconnect:** the app always releases the connection; the device closes an idle connection after 2 minutes.
- **CI:** Flutter pinned to 3.41.4; `flutter analyze` and `flutter test` run on every push.

## Known limits (input for v0.3.0 and Phase 3)

- The UI does not follow the METOS design language yet: mixed styles, the word "station" on screen, and buttons such as STOP in red although red is reserved for errors.
- Values without spaces can break mid-word, and some screens put the main action in a floating button that covers content.
- Not implemented yet: log retrieval (FR-06), editing the measuring intervals and time sync (part of FR-05), offline data upload (FR-09), guided commissioning (FR-10), German UI (FR-12).

## Requirements refined with this version

The field tests of v0.2.0 led to version 1.2 of the [requirements](../../02-Requirements/requirements.md):

- **FR-11:** four proximity classes (< 0.5 m, 0.5–3 m, 3–10 m, > 10 m) instead of three, as used by the app.
- **NFR-09:** test points moved inside the new classes (0.3, 1.5, 6 and 20 m).
- **NFR-02:** connection target ≤ 10 s instead of < 5 s, because the device advertises only about every 10 s (ADR-0005). Measured: 5.7 s with 1 attempt.

## Screenshots

Taken on 29 Dec 2026 with device METOS5-05000107.

| | | |
|---|---|---|
| ![Scan list](screenshots/01-scan-list.png) | ![Station](screenshots/02-station.png) | ![Station info](screenshots/03-station-info.png) |
| Scan list | Station | Station info |
| ![Sensor list](screenshots/04-sensor-list.png) | ![Sensor test](screenshots/05-sensor-test-empty.png) | ![Sensor test running](screenshots/06-sensor-test-running.png) |
| Sensor list | Sensor test, before | Sensor test, running |
| ![Sensor test result](screenshots/07-sensor-test-result.png) | ![Sensor settings](screenshots/08-sensor-settings.png) | ![WiFi configuration](screenshots/09-wifi-configuration.png) |
| Sensor test, result | Sensor settings | WiFi configuration |
| ![Signal analyzer](screenshots/10-signal-analyzer.png) | ![Restart](screenshots/11-restart-dialog.png) | |
| Signal analyzer | Restart dialog | |
