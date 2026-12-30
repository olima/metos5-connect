// FR-01 Device discovery: nearby METOS devices, nearest first, as a list or
// as a radar of distances. FR-08 Demo mode: the simulated device is always
// offered at the top.
//
// Layout: canvas "METOS 5 Connect UI", boards "Scan · List" and "Scan · Radar".

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:universal_ble/universal_ble.dart';

import '../../app/theme.dart';
import '../../data/ble/ble_station_repository.dart';
import '../../data/ble/station_scanner.dart';
import '../../data/demo/simulated_station_repository.dart';
import '../../data/storage/local_store.dart';
import '../../domain/signal/distance_estimator.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';
import '../signal/signal_analyzer_screen.dart';
import '../station/station_screen.dart';
import 'radar_view.dart';
import 'scan_button.dart';

enum _View { list, radar }

class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with WidgetsBindingObserver {
  /// A device not heard for this long shows no live signal or distance.
  static const _staleAfter = Duration(seconds: 15);

  /// After this long without any METOS device the list says so.
  static const _nothingFoundAfter = Duration(seconds: 30);

  /// Same model and defaults as the signal analyzer (vegetation, A = −60 dBm).
  static final _estimator = DistanceEstimator.forEnvironment(SignalEnvironment.vegetation);

  final _scanner = StationScanner();
  List<ScanEntry> _entries = [];
  final Map<String, String> _customNames = {};
  StreamSubscription<List<ScanEntry>>? _resultSub;
  StreamSubscription<AvailabilityState>? _availSub;
  AvailabilityState _availability = AvailabilityState.unknown;
  Timer? _ticker;
  String? _error;
  DateTime? _scanStartedAt;

  _View _view = _View.list;
  String? _radarSelected;
  bool _showOthers = false;

  /// True while a device or the signal analyzer is open on top of the list.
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
    // Refreshes the "seen x s ago" labels and the radar.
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
    if (s == AvailabilityState.poweredOn && !_scanner.isScanning && !_childOpen) _startScan();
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
      _scanStartedAt ??= DateTime.now();
    } catch (e) {
      setState(() => _error = 'Scan not possible: $e');
    }
    if (mounted) setState(() {});
  }

  Future<void> _stopScan() async {
    try {
      await _scanner.stop();
    } catch (_) {}
    _scanStartedAt = null;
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

  void _connect(ScanEntry e) => _openStation(BleStationRepository(e.device));

  String _displayName(ScanEntry e) {
    final custom = _customNames[e.id];
    return (custom != null && custom.isNotEmpty) ? custom : e.name;
  }

  bool _stale(ScanEntry e) => DateTime.now().difference(e.lastSeen) > _staleAfter;

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final scanning = _scanner.isScanning;
    final btReady = _availability == AvailabilityState.poweredOn;
    return Scaffold(
      appBar: McTopBar(
        leading: const LogoButton(),
        center: McSegmented<_View>(
          height: 40,
          semanticLabel: 'Scan view',
          options: const [(_View.list, 'List'), (_View.radar, 'Radar')],
          selected: _view,
          onChanged: (v) => setState(() => _view = v),
        ),
        // Keeps the segmented control centred now that the scan button
        // lives at the bottom.
        trailing: const [SizedBox(width: 40)],
      ),
      body: _view == _View.list ? _listView(scanning) : _radarView(scanning),
      // In the radar the centre of the radar is the scan button.
      floatingActionButton: _view == _View.list
          ? ScanButton(
              scanning: scanning,
              onPressed: btReady ? (scanning ? _stopScan : _startScan) : null,
            )
          : null,
    );
  }

  Widget _radarView(bool scanning) => Column(children: [
        ..._banners(),
        Expanded(
          child: RadarView(
            entries: _entries.where((e) => !_stale(e)).toList(),
            estimator: _estimator,
            displayName: _displayName,
            selectedId: _radarSelected,
            onSelect: (id) => setState(() => _radarSelected = id),
            onConnect: _connect,
            onAnalyze: _openAnalyzer,
            scanning: scanning,
            bluetoothReady: _availability == AvailabilityState.poweredOn,
            onToggleScan: _availability == AvailabilityState.poweredOn
                ? (scanning ? _stopScan : _startScan)
                : null,
          ),
        ),
      ]);

  Widget _listView(bool scanning) {
    final c = context.mc;
    final metos = _entries.where((e) => e.isMetos).toList();
    final others = _entries.where((e) => !e.isMetos).toList();
    final waitedLong = _scanStartedAt != null &&
        DateTime.now().difference(_scanStartedAt!) > _nothingFoundAfter;

    return RefreshIndicator(
      color: c.brand,
      // Clears the list only: restarting the native scan here would hit
      // Android's limit of 5 scan starts per 30 s and stop all results.
      onRefresh: () async {
        _scanner.clear();
        _scanStartedAt = _scanner.isScanning ? DateTime.now() : null;
        if (!_scanner.isScanning) await _startScan();
      },
      child: ListView(
        // Bottom space so the scan button never covers the last card.
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 112),
        children: [
          _statusRow(scanning),
          ..._banners(),
          const SizedBox(height: 4),
          _demoCard(),
          const SizedBox(height: 16),
          Row(children: [
            Text('METOS devices', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.text)),
            const SizedBox(width: 8),
            CountPill('${metos.length}'),
            const Spacer(),
            if (metos.length > 1) Text('nearest first', style: TextStyle(fontSize: 12.5, color: c.textMuted)),
          ]),
          const SizedBox(height: 12),
          if (metos.isEmpty && scanning && !waitedLong) _searching(),
          if (metos.isEmpty && waitedLong)
            const StateCard(
              tone: Tone.neutral,
              icon: Icons.search_off,
              title: 'No METOS device found yet.',
              message: 'Go closer than 10 m and check that the device has power.',
            ),
          if (metos.isEmpty && !scanning && _availability == AvailabilityState.poweredOn)
            Text('Tap the scan button to search for devices.', style: TextStyle(color: c.textMuted)),
          for (final e in metos) ...[_deviceCard(e), const SizedBox(height: 12)],
          if (others.isNotEmpty) _othersSection(others),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
            child: Text(
              "Can't see your device? It appears within about 10 s when the phone is less than "
              '10 m away. Pull down to clear the list.',
              style: TextStyle(fontSize: 12.5, height: 1.5, color: c.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusRow(bool scanning) {
    final c = context.mc;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
      child: Row(children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: scanning ? c.brand : c.textTertiary, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Text(scanning ? 'Scanning for devices…' : 'Scan stopped',
            style: TextStyle(fontSize: 13, color: c.textMuted)),
      ]),
    );
  }

  Widget _searching() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(children: [
          const LinearProgressIndicator(minHeight: 3),
          const SizedBox(height: 10),
          Text(
            'Searching… A METOS 5 device advertises about every 10 s to save energy.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: context.mc.textMuted),
          ),
        ]),
      );

  List<Widget> _banners() {
    final list = <Widget>[];
    switch (_availability) {
      case AvailabilityState.poweredOff:
        list.add(const StateCard(
          tone: Tone.warm,
          icon: Icons.bluetooth_disabled,
          title: 'Bluetooth is off.',
          message: 'Turn it on to find devices.',
        ));
      case AvailabilityState.unauthorized:
        list.add(StateCard(
          tone: Tone.neutral,
          icon: Icons.lock_outline,
          title: 'Allow nearby devices',
          message: 'so the app can find METOS devices.',
          actionLabel: 'Allow',
          onAction: _startScan,
        ));
      case AvailabilityState.unsupported:
        list.add(const StateCard(
          tone: Tone.error,
          icon: Icons.error_outline,
          title: 'No Bluetooth LE.',
          message: 'This phone cannot connect to METOS devices.',
        ));
      default:
        break;
    }
    if (_error != null) {
      list.add(StateCard(tone: Tone.error, icon: Icons.error_outline, title: 'Scan failed.', message: _error));
    }
    return [
      for (final w in list) Padding(padding: const EdgeInsets.only(bottom: 8), child: w),
    ];
  }

  Widget _demoCard() {
    final c = context.mc;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(McRadius.card),
        border: Border.all(color: c.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(McRadius.card),
          onTap: () => _openStation(SimulatedStationRepository()),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c.brandTint, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.play_arrow_rounded, color: c.brand),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Demo device', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text)),
                  Text('Try every function without hardware', style: TextStyle(fontSize: 13, color: c.textMuted)),
                ]),
              ),
              Icon(Icons.chevron_right, color: c.textTertiary),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _deviceCard(ScanEntry e) {
    final c = context.mc;
    final ago = DateTime.now().difference(e.lastSeen).inSeconds;
    final stale = _stale(e);
    final name = _displayName(e);
    final custom = name != e.name;
    final weak = !stale && e.rssi < kWeakRssi;
    final meters = _estimator.distance(e.rssi.toDouble());

    return McCard(
      onTap: () => _connect(e),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // METOS names carry the serial number: never cut, scaled down instead.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(name,
                    maxLines: 1,
                    softWrap: false,
                    style: (custom ? const TextStyle() : kTabular).copyWith(
                        fontSize: custom ? 17 : 15, fontWeight: FontWeight.w700, color: c.text)),
              ),
              if (custom)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(e.name, maxLines: 1, style: kTabular.copyWith(fontSize: 12.5, color: c.textMuted)),
                ),
              if (weak) ...[
                const SizedBox(height: 8),
                const Pill('Weak signal · move closer', tone: Tone.warm, icon: Icons.error_outline),
              ],
            ]),
          ),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            if (!stale)
              Text('≈ ${formatMeters(meters)}',
                  style: kTabular.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: c.text)),
            const SizedBox(height: 4),
            SignalBars(rssi: stale ? null : e.rssi),
          ]),
        ]),
        const SizedBox(height: 10),
        Divider(height: 1, color: c.borderSubtle),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Text(
              stale ? 'seen $ago s ago' : '${e.rssi} dBm · ${ago <= 1 ? 'now' : 'seen $ago s ago'}',
              style: kTabular.copyWith(fontSize: 12.5, color: c.textMuted),
            ),
          ),
          IconButton(
            tooltip: 'Signal analyzer',
            onPressed: () => _openAnalyzer(e),
            icon: Icon(Icons.radar, color: c.text2, size: 20),
          ),
          OutlinedButton(
            onPressed: () => _connect(e),
            style: OutlinedButton.styleFrom(
              foregroundColor: c.brand,
              minimumSize: const Size(44, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(McRadius.control)),
              textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
            ),
            child: const Text('Connect ›'),
          ),
        ]),
      ]),
    );
  }

  Widget _othersSection(List<ScanEntry> others) {
    final c = context.mc;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Material(
        color: c.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _showOthers = !_showOthers),
          child: Semantics(
            button: true,
            expanded: _showOthers,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(color: c.borderSubtle, shape: BoxShape.circle),
                    child: Icon(Icons.bluetooth, size: 18, color: c.textMuted),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${others.length} other Bluetooth device${others.length == 1 ? '' : 's'}',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.text)),
                      Text('Not METOS · open one for the signal analyzer',
                          style: TextStyle(fontSize: 13, color: c.textMuted)),
                    ]),
                  ),
                  Text(_showOthers ? 'Hide ▴' : 'Show ▾',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.brand)),
                ]),
              ),
            ),
          ),
        ),
      ),
      if (_showOthers) ...[
        const SizedBox(height: 8),
        ListBox(children: [
          for (final e in others)
            InkWell(
              onTap: () => _openAnalyzer(e),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(children: [
                    Expanded(
                      child: Text(_displayName(e),
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text)),
                    ),
                    Text('${e.rssi} dBm', style: kTabular.copyWith(fontSize: 12.5, color: c.textMuted)),
                    const SizedBox(width: 10),
                    SignalBars(rssi: _stale(e) ? null : e.rssi, size: 18),
                    const SizedBox(width: 6),
                    Icon(Icons.chevron_right, color: c.textTertiary),
                  ]),
                ),
              ),
            ),
        ]),
      ],
    ]);
  }
}

