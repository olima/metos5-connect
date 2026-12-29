# ADR-0004: BLE library universal_ble

- **Status:** accepted
- **Date:** 2026-12-26
- **Related requirements:** FR-01, FR-02, FR-11, NFR-02, NFR-07

## Context

The concept (Phase 1) named `flutter_blue_plus`, which the author's 2026 prototype used. Since version 2.x its license requires a paid commercial license for for-profit companies. METOS Connect will be published by Pessl Instruments, a for-profit company, and is free for its users.

## Options considered

| Library | License | Notes |
|---|---|---|
| flutter_blue_plus 2.x | commercial for companies | prototype library; license cost and terms |
| flutter_reactive_ble | BSD-3 | Android/iOS only; reactive API; slower release cadence |
| **universal_ble 3.x** | BSD-3 | Android, iOS, macOS, Windows, Linux, Web; connect with timeout, MTU, RSSI, scan filter by name prefix; actively maintained |
| own platform channels | — | full control, but high effort for two platforms |

## Decision

`universal_ble` 3.5.1. It was verified in a spike (Dec 2026) against a real METOS 5 station: MTU 247, 256 of 256 sequence numbers and binary payloads with 0x0A/0x0D bytes transferred correctly after the firmware fix.

## Consequences

- universal_ble 3.x requires the Android Gradle Plugin 9 with built-in Kotlin: AGP 9.1.1, Gradle 9.3.1, `android.builtInKotlin=true`, `android.newDsl=false` (see `android/`).
- All BLE calls are inside `BleStationRepository`; the rest of the app only knows `StationRepository` (ADR-0002), so the library can be exchanged again.
- The protocol layer (`frame_codec.dart`, `metos_link.dart`) does not depend on the BLE library and is unit-tested with a fake transport.
