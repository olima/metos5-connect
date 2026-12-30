// BLE scan for nearby devices.
//
// Every build lists all BLE devices: METOS devices as cards, the others
// folded in one row at the end of the list (decision of 29 Dec 2026, which
// replaces the METOS-only store build of ADR-0003). The others are useful
// for the signal analyzer.
//
// `--dart-define=METOS_ONLY=true` still hides the others (and filters in the
// OS), e.g. for a locked-down company build.

import 'dart:async';

import 'package:universal_ble/universal_ble.dart';

const bool kMetosOnlyBuild = bool.fromEnvironment('METOS_ONLY');

/// One device seen during a scan.
class ScanEntry {
  final BleDevice device;
  final int rssi;
  final DateTime lastSeen;

  /// Advertising packets received from this device in the current scan.
  final int packets;

  const ScanEntry(this.device, this.rssi, this.lastSeen, this.packets);

  String get id => device.deviceId;
  String get name => (device.name?.isNotEmpty ?? false) ? device.name! : 'Unknown device';
  bool get isMetos => isMetosName(device.name);

  static bool isMetosName(String? name) => (name ?? '').toUpperCase().startsWith('METOS');
}

class StationScanner {
  final _entries = <String, ScanEntry>{};
  final _controller = StreamController<List<ScanEntry>>.broadcast();
  final _rssiController = StreamController<ScanEntry>.broadcast();
  StreamSubscription<BleDevice>? _sub;
  bool _scanning = false;
  bool metosOnly;

  StationScanner({this.metosOnly = kMetosOnlyBuild});


  bool get isScanning => _scanning;

  /// Current list, sorted by signal strength (strongest first).
  Stream<List<ScanEntry>> get results => _controller.stream;

  /// Every single advertising packet (used by the signal analyzer when not connected).
  Stream<ScanEntry> get packets => _rssiController.stream;

  /// Devices not seen for this long are dropped from the list. Entries are
  /// kept across scan restarts (e.g. after leaving a station), so a station
  /// that was just used stays visible while it restarts advertising.
  static const staleAfter = Duration(minutes: 2);

  List<ScanEntry> get current {
    final now = DateTime.now();
    _entries.removeWhere((_, e) => now.difference(e.lastSeen) > staleAfter);
    final list = _entries.values.where((e) => !metosOnly || e.isMetos).toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    return list;
  }

  static Stream<AvailabilityState> get availability => UniversalBle.availabilityStream;

  static Future<AvailabilityState> getAvailability() =>
      UniversalBle.getBluetoothAvailabilityState();

  Future<void>? _starting;

  /// Starts scanning (asks for the Bluetooth permissions first).
  /// Concurrent calls share one start.
  Future<void> start() {
    if (_scanning) return Future.value();
    return _starting ??= _start().whenComplete(() => _starting = null);
  }

  Future<void> _start() async {
    await UniversalBle.requestPermissions();
    _sub ??= UniversalBle.scanStream.listen(_onDevice);
    await UniversalBle.startScan(
      // The OS-level filter saves energy in the store build.
      scanFilter: kMetosOnlyBuild ? ScanFilter(withNamePrefix: ['METOS']) : null,
      // Android's default scan mode (low power) listens only ~10 % of the time.
      // The station advertises only every ~10 s (ADR-0005), so most of its
      // packets were missed and it could take minutes to appear. Low latency
      // listens continuously (also the flutter_blue_plus default). The scan
      // only runs while the scan list or the signal analyzer is open.
      platformConfig: PlatformConfig(
        android: AndroidOptions(scanMode: AndroidScanMode.lowLatency),
      ),
    );
    _scanning = true;
    _publish();
  }

  Future<void> stop() async {
    if (!_scanning) return;
    _scanning = false;
    try {
      await UniversalBle.stopScan();
    } finally {
      _publish();
    }
  }

  void _onDevice(BleDevice d) {
    if (!_scanning) return;
    final old = _entries[d.deviceId];
    // Keep the name: some packets (scan responses) come without it.
    if ((d.name == null || d.name!.isEmpty) && old != null) d.name = old.device.name;
    final e = ScanEntry(d, d.rssi ?? old?.rssi ?? -100, DateTime.now(), (old?.packets ?? 0) + 1);
    _entries[d.deviceId] = e;
    _rssiController.add(e);
    _publish();
  }

  void refresh() => _publish();

  /// Empties the list without restarting the scan. Android blocks apps that
  /// start a scan more than 5 times in 30 s, so a "refresh" must not
  /// stop and start the native scan.
  void clear() {
    _entries.clear();
    _publish();
  }

  void _publish() {
    if (!_controller.isClosed) _controller.add(current);
  }

  Future<void> dispose() async {
    await stop();
    await _sub?.cancel();
    await _controller.close();
    await _rssiController.close();
  }
}
