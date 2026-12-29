# Changelog

All notable changes to METOS 5 Connect. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/). Release notes with screenshots are in [docs/04-Releases](docs/04-Releases).

## [Unreleased]

### Changed
- New UI based on the METOS mobile design language: Inter font, design tokens for light and dark mode, floating top bar, cards and lists.

## [0.2.0] - 2026-12-29

First version tested end to end on a METOS 5 device. [Release notes](docs/04-Releases/v0.2.0/README.md)

### Added
- Rebuild of the sensor map over BLE (`NEW_SENS_CFG`), started from the sensor list and after saving the sensor settings.
- Signal analyzer with filtered RSSI, chart and distance estimate (FR-11).
- Demo mode with a simulated METOS 5 (FR-08).

### Fixed
- Device sometimes missing from the scan list after a disconnect: low-latency scan mode, 2 min list retention, no scan restart on pull to refresh.
- The app always releases the BLE connection when leaving a device.

### Changed
- CI pinned to Flutter 3.41.4.
- Requirements v1.2: FR-11 proximity classes, NFR-02 connection target and NFR-09 test points refined with the field tests.

[Unreleased]: https://github.com/olima/metos5-connect/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/olima/metos5-connect/releases/tag/v0.2.0
