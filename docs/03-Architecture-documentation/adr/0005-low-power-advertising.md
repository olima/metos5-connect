# ADR-0005: Low-power advertising of the station

- **Status:** accepted
- **Date:** 2026-12-28
- **Related requirements:** FR-01, FR-02, NFR-02

## Context

The METOS 5 station runs on battery and solar power. Its BLE module advertises permanently, but only every 8.1–10.24 s, to keep the energy consumption low. The firmware closes a connection after 120 s without a valid frame from the app.

Measured in the spike (Samsung Galaxy S20 FE, Android 13, Dec 2026):

| Run | Attempts | Time to connect |
|---|---|---|
| 1 | 3 | 11.9 s |
| 2 | 4 | 21.4 s |

Failed attempts ended after ~5 s with Android GATT error 133 (connection could not be established).

## Options considered

1. **Shorter advertising interval** – faster discovery, but higher consumption over the whole lifetime of the station.
2. **Advertising only after a button press on the station** – needs a visit to the station's housing; changes the hardware workflow.
3. **Keep the interval; make the app tolerant** – retries, longer deadline, clear feedback.

## Decision

Option 3. The app

- keeps trying to connect for up to 45 s (four advertising intervals), with an explicit timeout per attempt and a disconnect between attempts (`BleStationRepository.connect`);
- shows the attempt and the elapsed time and explains that several attempts are normal;
- scans in Android's low-latency mode (`AndroidScanMode.lowLatency`). The default low-power mode listens only about 10 % of the time and missed most of the rare advertising packets: in field use the station sometimes did not appear at all, especially right after a disconnect. The scan runs only while the device list or the signal analyzer is open and stops when the app goes to the background;
- does not restart the native scan on pull-to-refresh (Android blocks more than 5 scan starts in 30 s) and keeps devices seen in the last 2 minutes in the list across scan restarts;
- in the signal analyzer, sends a cheap `GET_MODULE_INFO` every 60 s so that the 120 s inactivity timeout does not close the link while the technician is measuring. Outside the analyzer the station may close an idle link, which saves energy.

## Consequences

- FR-01 (discovery) and NFR-02 (connection time) are specified with the measured values instead of the "< 5 s" of the concept.
- The connection time depends on the phone; it is measured again on iOS and documented in the test report.
