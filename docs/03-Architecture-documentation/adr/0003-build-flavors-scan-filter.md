# ADR-0003: Build flavors for the scan filter

- **Status:** accepted
- **Date:** 2026-12-13
- **Related requirements:** FR-01, FR-11

## Context

The published app should only list METOS devices. For the portfolio and for testing, the scan and the signal analyzer must also work with ordinary BLE devices (phones, beacons), so that they can be tested without a METOS station.

## Options considered

1. **Two flavors (`test`, `release`) with one configuration value for the filter** – same code; the filter is decided at build time.
2. **Hidden developer setting in the release app** – one build; risk that end users enable it by accident.
3. **Two separate apps** – duplicated code.

## Decision

Option 1. The `test` flavor shows all BLE devices (METOS devices marked and sorted to the top); the `release` flavor filters by the advertised METOS service UUID and device name. Devices that are not METOS stations can be analyzed (RSSI) but not connected.

## Consequences

- The CI pipeline builds and tests both flavors.
- The portfolio .apk is built from the `test` flavor.
