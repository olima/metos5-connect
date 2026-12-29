# Prototype code (reference only)

These files are the author's own code from the first BLE prototype
(March–April 2026), written before this portfolio project started. They are
kept here unchanged so the reuse is traceable:

| Prototype file | Reused in |
|---|---|
| `utils/ble_protocol.dart` (models) | `lib/domain/models/sensor.dart`, `sens_settings.dart`, `sys_info.dart`, `module_type.dart` |
| `utils/ble_protocol.dart` (request logic) | rewritten in `lib/data/protocol/metos_link.dart` and `frame_codec.dart` |
| `utils/lte_config.dart` | `lib/domain/models/lte_config.dart` |
| `utils/app_theme.dart` | `lib/app/theme.dart` |
| `utils/device_names.dart` | `lib/data/storage/local_store.dart` |
| `screens/*_screen.dart` | `lib/ui/...` (adapted to the `StationRepository` interface) |

The prototype was built on top of the `flutter_blue_plus` example app. The
parts that came from that example (scan screen, device screen, widgets,
`main.dart`, `snackbar.dart`, `utils.dart`, `extra.dart`) are **not**
included and **not** reused; the scan and station screens of METOS Connect
were written new for `universal_ble`.

This folder is excluded from the build and from `flutter analyze`
(see `analysis_options.yaml`).
