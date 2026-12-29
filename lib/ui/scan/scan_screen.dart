// FR-01 Device discovery: nearby stations sorted by signal strength.
// FR-08 Demo mode: the simulated station is always listed first.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:universal_ble/universal_ble.dart';

import '../../app/theme.dart';
import '../../data/ble/ble_station_repository.dart';
import '../../data/ble/station_scanner.dart';
import '../../data/demo/simulated_station_repository.dart';
import '../../data/storage/local_store.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';
import '../signal/signal_analyzer_screen.dart';
import '../station/station_screen.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  final _scanner = StationScanner();
  List<ScanEntry> _entries = [];
  final Map<String, String> _customNames = {};
  StreamSubscription<List<ScanEntry>>? _resultSub;
  StreamSubscription<AvailabilityState>? _availSub;
  AvailabilityState _availability = AvailabilityState.unknown;
  Timer? _ticker;
  String? _error;

  /// True while a station or the signal analyzer is open on top of the list.
  bool _childOpen = false;

  /// The scan was running when the app went to the background.
  bool _resumeScan = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resultSub = _scanner.results.listen((list) {
      if (!mounted) return;
      setState(() => _entries = list);
      for (final e in list) {
        if (!_customNames.containsKey(e.id)) _loadName(e.id);
      }
    });
    _availSub = StationScanner.availability.listen(_onAvailability);
    StationScanner.getAvailability().then(_onAvailability);
    // Refreshes the "seen x s ago" labels.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _scanner.isScanning) setState(() {});
    });
  }

  Future<void> _loadName(String id) async {
    _customNames[id] = '';
    final n = await DeviceNames.getName(id);
    if (n != null && mounted) setState(() => _customNames[id] = n);
  }

  void _onAvailability(AvailabilityState s) {
    if (!mounted) return;
    setState(() => _availability = s);
    if (s == AvailabilityState.poweredOn && !_scanner.isScanning) _startScan();
    if (s != AvailabilityState.poweredOn && _scanner.isScanning) _stopScan();
  }

  // Low-latency scanning costs battery: stop it while the app is in the
  // background and continue when it comes back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _resumeScan = _scanner.isScanning;
      if (_resumeScan) _stopScan();
    } else if (state == AppLifecycleState.resumed) {
      if (_resumeScan && !_childOpen && _availability == AvailabilityState.poweredOn) {
        _startScan();
      }
      _resumeScan = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _resultSub?.cancel();
    _availSub?.cancel();
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _startScan() async {
    setState(() => _error = null);
    try {
      await _scanner.start();
    } catch (e) {
      setState(() => _error = 'Scan not possible: $e');
    }
    if (mounted) setState(() {});
  }

  Future<void> _stopScan() async {
    try {
      await _scanner.stop();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _openStation(StationRepository repo) async {
    // Android: scanning while connecting lowers the connection success rate.
    await _stopScan();
    if (!mounted) return;
    _childOpen = true;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => StationScreen(station: repo),
    ));
    _childOpen = false;
    await repo.dispose();
    _customNames.remove(repo.id); // the name may have been changed
    if (mounted && _availability == AvailabilityState.poweredOn) _startScan();
  }

  Future<void> _openAnalyzer(ScanEntry e) async {
    // Scan mode: the scan keeps running and feeds the analyzer.
    if (!_scanner.isScanning) await _startScan();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SignalAnalyzerScreen.scanMode(
        scanner: _scanner,
        deviceId: e.id,
        deviceName: _displayName(e),
      ),
    ));
  }

  String _displayName(ScanEntry e) {
    final custom = _customNames[e.id];
    return (custom != null && custom.isNotEmpty) ? custom : e.name;
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final scanning = _scanner.isScanning;
    return Scaffold(
      appBar: const MetosAppBar(),
      floatingActionButton: _availability == AvailabilityState.poweredOn
          ? FloatingActionButton.extended(
              backgroundColor: scanning ? kColorBad : kMetosGreen,
              foregroundColor: Colors.white,
              onPressed: scanning ? _stopScan : _startScan,
              icon: Icon(scanning ? Icons.stop : Icons.bluetooth_searching),
              label: Text(scanning ? 'STOP' : 'SCAN'),
            )
          : null,
      body: RefreshIndicator(
        color: context.green,
        // Clears the list only: restarting the native scan here would hit
        // Android's limit of 5 scan starts per 30 s and stop all results.
        onRefresh: () async {
          _scanner.clear();
          if (!_scanner.isScanning) await _startScan();
        },
        child: ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            if (_availability != AvailabilityState.poweredOn &&
                _availability != AvailabilityState.unknown)
              _bluetoothBanner(),
            if (_error != null) _errorCard(_error!),
            const SectionLabel('Demo'),
            _demoTile(),
            Row(
              children: [
                const Expanded(child: SectionLabel('Nearby devices')),
                if (!kMetosOnlyBuild)
                  Padding(
                    padding: const EdgeInsets.only(right: 16, top: 8),
                    child: FilterChip(
                      label: const Text('METOS only'),
                      selected: _scanner.metosOnly,
                      onSelected: (v) => setState(() {
                        _scanner.metosOnly = v;
                        _scanner.refresh();
                      }),
                    ),
                  ),
              ],
            ),
            if (scanning && _entries.isEmpty) _hint(),
            if (!scanning && _entries.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Press SCAN to search for stations.',
                    textAlign: TextAlign.center, style: TextStyle(color: context.textMuted)),
              ),
            ..._entries.map(_deviceTile),
          ],
        ),
      ),
    );
  }

  Widget _hint() => Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
        child: Column(
          children: [
            LinearProgressIndicator(color: context.green),
            const SizedBox(height: 12),
            Text(
              'Searching… A METOS 5 station advertises about every 10 seconds '
              'to save energy, so it can take up to ~12 s until it appears.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: context.textMuted),
            ),
          ],
        ),
      );

  Widget _bluetoothBanner() {
    final text = switch (_availability) {
      AvailabilityState.poweredOff => 'Bluetooth is off. Switch it on to find stations.',
      AvailabilityState.unauthorized =>
        'Bluetooth permission missing. Allow "Nearby devices" for METOS Connect in the system settings.',
      AvailabilityState.unsupported => 'This device does not support Bluetooth LE.',
      _ => 'Bluetooth is not ready.',
    };
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      color: kColorWarn.withValues(alpha: 0.15),
      child: ListTile(
        leading: const Icon(Icons.bluetooth_disabled, color: kColorWarn),
        title: Text(text, style: const TextStyle(fontSize: 13)),
        trailing: _availability == AvailabilityState.unauthorized
            ? TextButton(onPressed: _startScan, child: const Text('ALLOW'))
            : null,
      ),
    );
  }

  Widget _errorCard(String text) => Card(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        color: kColorBad.withValues(alpha: 0.12),
        child: ListTile(
          leading: const Icon(Icons.error_outline, color: kColorBad),
          title: Text(text, style: const TextStyle(fontSize: 13)),
        ),
      );

  Widget _demoTile() => Card(
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: context.green.withValues(alpha: 0.12),
            child: Icon(Icons.science_outlined, color: context.green),
          ),
          title: const Text('Demo station', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('Simulated METOS 5 — try all functions without hardware'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openStation(SimulatedStationRepository()),
        ),
      );

  Widget _deviceTile(ScanEntry e) {
    final ago = DateTime.now().difference(e.lastSeen).inSeconds;
    final stale = ago > 15;
    final name = _displayName(e);
    final nameStyle = TextStyle(fontWeight: FontWeight.w600, color: context.textPrimary);
    return Card(
      child: ListTile(
        leading: SizedBox(width: 28, child: Center(child: SignalBars(rssi: stale ? null : e.rssi))),
        // METOS names carry the serial number: always shown in full, never cut.
        // The text is scaled down instead if the screen is too narrow.
        title: e.isMetos
            ? FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(name, maxLines: 1, softWrap: false, style: nameStyle),
              )
            : Text(name, overflow: TextOverflow.ellipsis, style: nameStyle),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Row(children: [
              if (e.isMetos) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: context.green.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('METOS',
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: context.green)),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  '${e.rssi} dBm · ${ago <= 1 ? 'now' : 'seen $ago s ago'}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: context.textMuted),
                ),
              ),
            ]),
            // A custom name replaces the advertised name in the title;
            // the serial number then stays visible here, in full.
            if (name != e.name)
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(e.name,
                    maxLines: 1, softWrap: false,
                    style: TextStyle(fontSize: 12, color: context.textMuted)),
              ),
          ],
        ),
        trailing: IconButton(
          tooltip: 'Signal analyzer',
          icon: Icon(Icons.radar, color: context.green),
          onPressed: () => _openAnalyzer(e),
        ),
        // Commands only make sense for METOS stations; other devices open the analyzer.
        onTap: e.isMetos
            ? () => _openStation(BleStationRepository(e.device))
            : () => _openAnalyzer(e),
      ),
    );
  }
}
