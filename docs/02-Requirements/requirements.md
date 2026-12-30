# Requirements

Source of truth for the requirements of METOS Connect (version 1.3, refined in Phase 2 with field tests and the UI review). Each user story is tracked as a GitHub issue on the project board; acceptance criteria are checked before an issue is closed (definition of done).

Priorities follow MoSCoW (Must, Should, Could, Won't).

## Functional requirements (user stories)

| ID | Title | Priority | User story | Acceptance criteria |
|---|---|---|---|---|
| FR-01 | Device discovery | Must | As a field technician, I want to see all nearby METOS stations with their signal strength, so that I can select the station I am standing at. | Station appears within 10 s at ≤ 10 m. METOS devices are marked and sorted to the top. Other nearby BLE devices are listed too, folded in one row at the end. In demo mode, the simulated station is always listed. |
| FR-02 | Connect & session | Must | As a field technician, I want to connect to the selected station and see the connection state, so that I know when I can work with it. | Connection established within the NFR-02 target (≤ 10 s) with MTU negotiation; connection state always visible; clean disconnect and reconnect. Devices that are not METOS stations can be analyzed (FR-11) but not connected. |
| FR-03 | System information | Must | As a field technician, I want to see the firmware version, serial number, battery status, signal quality and uptime of the station, so that I can check its health at a glance. | Displayed values match the station response. A frame with an invalid checksum is rejected and an error is shown instead of wrong values. |
| FR-04 | Sensor overview | Must | As a field technician, I want to see which sensors the station has detected and their current readings, so that I can verify that all sensors are installed correctly. | Connected sensors appear with plausible live values; an expected but missing sensor is shown as "not detected". |
| FR-05 | Edit configuration | Must | As a distribution partner, I want to change the logging and transmission intervals, the cellular (APN) and LoRa settings and synchronize the station time, so that I can commission a station without a laptop. | Written values are read back identically after a reconnect (write-then-verify). Invalid inputs are rejected with an explanation before anything is sent. |
| FR-06 | Log retrieval | Must | As a support technician, I want to download the device logs, filter them by severity and share them, so that I can analyze a problem or forward it to METOS support. | Complete transfer verified by record count and checksum; an interrupted transfer resumes; logs can be exported via the system share dialog. |
| FR-07 | Diagnostics | Must | As a field technician, I want to run a diagnostic check of communication and sensors, so that I can find the cause of a fault on site. | Induced faults (disconnected sensor, no cellular registration) are reported correctly with a hint on what to check. |
| FR-08 | Demo mode | Must | As a reviewer without METOS hardware, I want to start the app with a simulated station, so that I can try every feature without a physical device. | Reachable within two taps from the start screen; the flows of FR-02 to FR-07 and FR-11 work with the simulated station, including one fault scenario. |
| FR-09 | Offline data collection & upload | Should | As a grower at a site without network coverage, I want the app to collect the station's measurement data and upload it later, so that no data is lost. | Data collected in airplane mode is uploaded exactly once after the phone is online again; the upload queue survives an app restart. |
| FR-10 | Guided commissioning | Should | As a first-time user, I want a step-by-step wizard for installing a station, so that I do not forget any step. | A first-time user completes connect → verify sensors → configure → test communication without documentation in ≤ 5 minutes (NFR-01). |
| FR-11 | Signal analyzer & distance estimation | Should | As a field technician, I want to see the live signal strength and the estimated distance of a selected device, so that I can locate a station and judge the link quality. | Smoothed RSSI value and time chart; distance estimated with the log-distance path-loss model (calibrated reference power at 1 m, adjustable environment factor), shown with a proximity class (immediate < 0.5 m, near 0.5–3 m, medium 3–10 m, far > 10 m) and labeled as an estimate; works with any BLE device; meets NFR-09. |
| FR-12 | Multi-language UI | Could | As a German-speaking user, I want to use the app in my language, so that I understand all settings and messages. | Complete flow available in English and German. |
| FR-13 | Firmware update via BLE | Won't | As a field technician, I want to update the station firmware via the app. | Not part of this project (out of scope); documented as future work. |

## Non-functional requirements

| ID | Category | Requirement and target value |
|---|---|---|
| NFR-01 | Usability | The GUI is self-explanatory for the target group: a technician commissions a station in ≤ 5 minutes; touch targets and contrast suitable for outdoor use; no laptop or manual required for standard flows. |
| NFR-02 | Performance | BLE connection established in ≤ 10 s after tapping Connect, at ≤ 10 m under normal conditions. The METOS 5 advertises only about every 10 s to save energy (ADR-0005), so the app may have to wait for the next advertisement before it can connect. The UI remains responsive (no frame drops > 100 ms) during log transfers. |
| NFR-03 | Reliability | All protocol frames are checksum-validated; interrupted log and data transfers resume without data loss; the app never leaves a station in an inconsistent configuration state (write-then-verify). |
| NFR-04 | Security | BLE pairing/bonding required before configuration writes; no credentials stored in plain text; no secrets in the repository. Remaining hardening is documented as technical debt and resolved before the store release. |
| NFR-05 | Compatibility | Android 10+ (deliverable .apk); codebase iOS-capable (iOS 15+) through Flutter. |
| NFR-06 | Offline capability | All station-facing features work without internet connectivity; only the upload to FieldClimate requires a connection. |
| NFR-07 | Maintainability | Layered architecture with the protocol codec isolated behind an interface; unit test coverage ≥ 70 % for the codec and use-case layer; documented public APIs; CI enforcing static analysis. |
| NFR-08 | Portability | Single Flutter codebase for Android and iOS; no platform-specific business logic outside thin adapters. |
| NFR-09 | Accuracy (signal analyzer) | After calibration, the proximity class is correct in at least 80 % of readings at 0.3, 1.5, 6 and 20 m line of sight (one point inside each class of FR-11). The UI always labels the distance as an estimate. |

## Change log

| Version | Date | Change |
|---|---|---|
| 1.0 | 13 Dec 2026 | Requirements of portfolio part 1 (structured sentences). |
| 1.1 | 15 Dec 2026 | Functional requirements rewritten as user stories with acceptance criteria after tutor feedback. |
| 1.2 | 29 Dec 2026 | Refined after the first field tests with v0.2.0. FR-11: four proximity classes (< 0.5, 0.5–3, 3–10, > 10 m) instead of three, because near the device the commissioning needs finer steps and the 1–5 m class was too wide to guide the technician. NFR-09: test points moved inside the new classes. NFR-02 and FR-02: target changed from < 5 s to ≤ 10 s, because the low-power advertising interval of the device (about 10 s, ADR-0005) bounds the time to the first connection; measured 5.7 s with 1 attempt. |
| 1.3 | 30 Dec 2026 | FR-01 and FR-11: every build lists other BLE devices, folded in one row, instead of METOS devices only in the release build. The UI review for v0.3.0 showed that the signal analyzer is also useful with other devices in the field (ADR-0003). |
