# ADR-0002: Station access behind the IStationRepository interface

- **Status:** accepted
- **Date:** 2026-12-13
- **Related requirements:** FR-08, NFR-07; risks R2, R3

## Context

The BLE protocol of the METOS 5 is still experimental and may change (R2). Reviewers and the CI pipeline have no METOS hardware (R3), but must be able to use and test every feature (FR-08).

## Options considered

1. **Use cases call the BLE plugin directly** – least code; protocol changes spread across the app; no testing without hardware.
2. **Interface `IStationRepository` with two implementations** (BLE and simulated) – one extra abstraction; protocol knowledge in one place; full app usable without hardware.
3. **Mock BLE peripheral on a second device** – realistic, but reviewers would need extra hardware.

## Decision

Option 2. Use cases only depend on `IStationRepository`. `BleStationRepository` contains the connection manager, the protocol codec and the RSSI stream; `SimulatedStationRepository` provides the demo mode with realistic data. The implementation is selected through dependency injection (Riverpod provider override).

## Consequences

- Protocol changes affect only the BLE repository and the codec.
- Use cases, controllers and screens can be unit- and widget-tested against the simulated repository.
- The simulated repository must be kept in sync with new features, otherwise the demo mode falls behind.
