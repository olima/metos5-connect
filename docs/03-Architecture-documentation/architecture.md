# Architecture

This document describes the software and system architecture of METOS Connect. It is updated with every release; the detailed rationale of individual decisions is recorded in the [architecture decision records](adr).

## System context

![System context](diagrams/context.png)

METOS Connect acts as BLE central towards the METOS 5 station (GATT peripheral) and as HTTPS client towards the FieldClimate platform. All station-facing functions work offline; the cloud interface is only used for the store-and-forward upload (FR-09). In the test build, other BLE devices are only observed through their advertising packets (RSSI); no connection is made.

## Building block view

![UML component diagram](diagrams/components.png)

The app uses a layered architecture:

| Layer | Components | Responsibility |
|---|---|---|
| Presentation | Scan & Connect UI, Station Dashboard UI, Configuration UI, Logs & Diagnostics UI, Signal Analyzer UI, Data Upload UI | Flutter screens and widgets; no business logic |
| Application & domain | State Controllers (Riverpod), Use Cases, Domain Models, Signal Analyzer | Workflows, validation, distance estimation; no dependency on Flutter or I/O libraries |
| Infrastructure | BLE Station Repository, Simulated Station Repository, Local Storage, Sync Module | All input and output: BLE, database, HTTP |

Dependencies point strictly downward, and use cases depend only on interfaces (`IStationRepository`, `ISignalAnalyzer`, `ILocalStore`, `ISyncService`). The BLE and the simulated repository are interchangeable implementations of `IStationRepository` (see [ADR-0002](adr/0002-station-repository-interface.md)).

## Status in v0.3.0

The diagram shows the target architecture. Not everything in it is built yet:

| Part | Status |
|---|---|
| BLE and simulated repository behind one interface (`StationRepository`), protocol codec, signal analysis | implemented |
| Scan, device, configuration and signal analyzer UI ([UI design](ui-design/README.md)) | implemented |
| Local storage | device names and calibration only (`shared_preferences`) |
| State controllers with Riverpod, use cases as separate classes | not implemented; screens use `StatefulWidget` and call the repository interface |
| Logs UI, data upload UI, sync module | planned (FR-06, FR-09) |

## Diagram sources

The diagrams are written in PlantUML (`diagrams/*.puml`) and versioned together with the code. To regenerate the images:

```
java -jar plantuml.jar -tpng docs/03-Architecture-documentation/diagrams/*.puml
```
