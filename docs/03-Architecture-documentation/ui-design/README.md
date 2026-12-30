# UI design

How the user interface of METOS 5 Connect was designed for v0.3.0. The decision and the alternatives are in [ADR-0006](../adr/0006-metos-design-language-ui.md).

## Process

1. **Test of v0.2.0** on a METOS 5 device; the problems are listed in the [v0.2.0 release notes](../../04-Releases/v0.2.0/README.md#known-limits-input-for-v030-and-phase-3).
2. **Prototypes** of all screens, based on the design language of the METOS mobile apps.
3. **Implementation** in Flutter: first tokens and shared widgets, then the screens.
4. **Review on the phone** and changes, see below.

## Changes after the review on the phone

| Found in the review | Change |
|---|---|
| The scan button in the top bar was not noticed as the main action | Round floating button in the list; in the radar, the centre of the radar is the button |
| The radar page scrolled, so radar and device card were never visible together | Fixed layout: the radar takes the space that is left |
| Device names were cut off near the centre of the radar | The label moves to a free side of the dot |
| Long IDs broke in the middle ("METOS5-0500010 / 7") | Values without spaces stay on one line |
| The bright green of the main buttons did not fit the brand | METOS green with white text |
| Dark mode was green on green, the selected device was hard to see | Neutral charcoal surfaces, bright label on the selected device |

## Prototypes and requirements

These images are **design prototypes with example data**, not screenshots of the app.

| | | |
|---|---|---|
| ![Scan list](prototypes/01-scan-list.png) | ![Scan radar](prototypes/02-scan-radar.png) | ![Connecting](prototypes/03-connecting.png) |
| Scan, list (FR-01, FR-08) | Scan, radar (FR-01, FR-11) | Connecting (FR-02, NFR-02) |
| ![Device](prototypes/04-device.png) | ![Sensor test](prototypes/05-sensor-test.png) | ![Sensor settings](prototypes/06-sensor-settings.png) |
| Device (FR-02) | Sensor test (FR-04, FR-07) | Sensor settings (FR-05) |
| ![Network](prototypes/07-network-wifi.png) | ![Device info](prototypes/08-device-info.png) | ![Signal analyzer](prototypes/09-signal-analyzer.png) |
| Network, WiFi (FR-05) | Device info (FR-03) | Signal analyzer (FR-11) |
| ![States](prototypes/10-empty-and-error-states.png) | ![Dark mode](prototypes/11-scan-dark.png) | |
| Empty and error states (NFR-01) | Dark mode (NFR-01) | |

The app differs from the prototypes in some details. For example, the device info screen also shows the measuring intervals and the position, but not the app version, the sensor test lists the inputs that need attention first, and loading is shown with a progress indicator instead of grey placeholders.
