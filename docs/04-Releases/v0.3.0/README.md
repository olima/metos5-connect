# METOS 5 Connect v0.3.0

**Released:** 30 Dec 2026 · **Phase:** 2 (development), new user interface

This version replaces the UI of the BLE prototype with a new one based on the METOS mobile design language. The BLE protocol and the supported firmware (2.09 or newer) are the same as in [v0.2.0](../v0.2.0/README.md).

## What is new

| Area | Change | Requirement |
|---|---|---|
| Scan | METOS devices as cards with estimated distance, nearest first; other Bluetooth devices folded in one row | FR-01 |
| Radar | New second view of the scan: devices by estimated distance, scan button in the centre | FR-01, FR-11 |
| Connecting | Steps, attempt and elapsed time are visible; explains why several attempts are normal | FR-02, NFR-02 |
| Device | One main action (sensor test); the other functions in the groups Diagnose and Configure | FR-02 |
| Sensor test | Inputs that need attention come first, then power and the other readings | FR-04, FR-07 |
| Sensor settings, network | Changes are listed before saving; WiFi can be set to "With password" (8–63 characters, checked before sending) or "Open" | FR-05 |
| Device info | "Copy details for support" puts all data on the clipboard | FR-03 |
| Signal analyzer | Shows if the signal is getting stronger, and the quality of the connection | FR-11 |
| All screens | Design tokens, Inter font, light and dark mode, one style for empty and error states | NFR-01 |

## Before and after

Left: screenshots of v0.2.0. Right: **design prototypes of v0.3.0 with example data**, not screenshots.

| v0.2.0 | v0.3.0 (prototype) |
|---|---|
| ![Scan list, v0.2.0](../v0.2.0/screenshots/01-scan-list.png) | ![Scan list, prototype](../../03-Architecture-documentation/ui-design/prototypes/01-scan-list.png) |
| ![Station, v0.2.0](../v0.2.0/screenshots/02-station.png) | ![Device, prototype](../../03-Architecture-documentation/ui-design/prototypes/04-device.png) |
| ![Signal analyzer, v0.2.0](../v0.2.0/screenshots/10-signal-analyzer.png) | ![Signal analyzer, prototype](../../03-Architecture-documentation/ui-design/prototypes/09-signal-analyzer.png) |

All prototypes, the design process and the changes after the review are in [UI design](../../03-Architecture-documentation/ui-design/README.md); the decision is [ADR-0006](../../03-Architecture-documentation/adr/0006-metos-design-language-ui.md).

## Requirements changed with this version

[Requirements](../../02-Requirements/requirements.md) version 1.3: every build lists other Bluetooth devices too, so the signal analyzer can be used with them (FR-01, FR-11). Before, the store build was planned to list METOS devices only.

## Known limits

- Log retrieval (FR-06), editing the measuring intervals and time sync (part of FR-05), offline data upload (FR-09), guided commissioning (FR-10) and the German UI (FR-12) are not implemented yet.
- The accuracy of the distance estimate (NFR-09) and the usability target (NFR-01) have not been measured yet.
- Hints in dark mode have a contrast of 4.0:1, slightly below WCAG AA.
