# METOS Connect

**BLE field commissioning and diagnostics app for METOS 5 weather stations**

METOS Connect is a cross-platform mobile app (Flutter, Android/iOS) that lets field technicians, distribution partners and growers commission, configure and diagnose METOS 5 weather stations on site via Bluetooth Low Energy (BLE), without a laptop or USB cable.

The project is developed as the portfolio for the course *Project: Software Engineering (DLMCSPSE01)* at IU International University of Applied Sciences, with the approval of Pessl Instruments GmbH. After the course, the app will be published on Google Play and the App Store.

## Main features

| Feature | Requirement | Status |
|---|---|---|
| Scan for nearby devices and connect to a METOS station | FR-01, FR-02 | planned |
| System information and sensor overview with live readings | FR-03, FR-04 | planned |
| Configuration of intervals, cellular (APN) and LoRa settings, time sync | FR-05 | planned |
| Log retrieval and diagnostics | FR-06, FR-07 | planned |
| Demo mode with a simulated station (no hardware needed) | FR-08 | planned |
| Signal analyzer: live RSSI and distance estimation | FR-11 | planned |
| Offline data collection with store-and-forward upload | FR-09 | planned |

The full list of user stories is in [docs/02-Requirements/requirements.md](docs/02-Requirements/requirements.md).

## Build flavors

| Flavor | Scan list | Purpose |
|---|---|---|
| `test` | all nearby BLE devices (METOS devices marked and sorted to the top) | portfolio deliverable (.apk), testing the scan and signal analyzer without a METOS station |
| `release` | METOS devices only | store release |

## Repository structure

```
docs/
  01-Project-management/         project profile, plan, phase submissions
  02-Requirements/               user stories, non-functional requirements, glossary
  03-Architecture-documentation/ UML diagrams (PlantUML sources), architecture description, decision records
.github/workflows/               CI pipeline (static analysis and tests on every push)
```

The application source code (`lib/`, `test/`, platform folders) is added in the development phase.

## Documentation

- Project documentation (PDF): [docs/01-Project-management](docs/01-Project-management)
- Architecture: [docs/03-Architecture-documentation/architecture.md](docs/03-Architecture-documentation/architecture.md)
- Architecture decision records: [docs/03-Architecture-documentation/adr](docs/03-Architecture-documentation/adr)

## Installation and running

Installation and run instructions (Android .apk and building from source) will be added together with the first release.

## Author

Otávio da Rocha Lima – IU International University of Applied Sciences, M.Sc. Computer Science
