# ADR-0001: Flutter as cross-platform framework

- **Status:** accepted
- **Date:** 2026-12-13
- **Related requirements:** NFR-05, NFR-08

## Context

The app must run on Android and iOS (NFR-05, NFR-08) and is developed by a single developer next to a full-time job. It will be published in both stores after the course and later maintained by the Pessl Instruments software team.

## Options considered

1. **Flutter / Dart** – one codebase and one UI for both platforms; mature BLE plugins; the Pessl team already prototypes with Flutter.
2. **React Native** – one codebase; good BLE support (react-native-ble-plx); JavaScript bridge and a second language for the team.
3. **Native Kotlin + Swift** – best platform integration; two codebases, roughly double the effort.
4. **Kotlin Multiplatform** – shared business logic; the UI still has to be written twice; BLE libraries less mature.

## Decision

Flutter, because it gives one codebase and one UI with the least effort for a single developer and matches the team's existing know-how, which eases the handover after the course.

## Consequences

- Platform-specific BLE behaviour (Android manufacturer differences, iOS permissions) must be handled in the BLE plugin layer (risk R1).
- Native platform features that the plugins do not cover would need platform channels.
