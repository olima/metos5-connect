// FR-11 Signal analyzer: live RSSI, smoothing and distance estimate.
//
// Two sources:
//  * connected  — RSSI of the open connection, read once per second
//  * scan mode  — RSSI of every advertising packet (any BLE device, no connection;
//                 a METOS 5 station only advertises about every 10 s)
//
// Distance: log-distance path loss model (domain/signal/distance_estimator.dart)
// with per-station calibration at 1 m stored on the phone.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/ble/station_scanner.dart';
import '../../data/storage/local_store.dart';
import '../../domain/signal/distance_estimator.dart';
import '../../domain/signal/rssi_filter.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';
import 'rssi_chart.dart';

class SignalAnalyzerScreen extends StatefulWidget {
  final StationRepository? station;
  final StationScanner? scanner;
  final String deviceId;
  final String deviceName;

  SignalAnalyzerScreen.connected({super.key, required StationRepository this.station, required this.deviceName})
      : scanner = null,
        deviceId = station.id;

  const SignalAnalyzerScreen.scanMode(
      {super.key, required StationScanner this.scanner, required this.deviceId, required this.deviceName})
      : station = null;

  bool get isConnected => station != null;

  @override
  State<SignalAnalyzerScreen> createState() => _SignalAnalyzerScreenState();
}

enum _CalStep { none, at1m, atDistance }

class _SignalAnalyzerScreenState extends State<SignalAnalyzerScreen> {
  static const _window = Duration(seconds: 60);
  static const _calSamples = 10;

  final _filter = RssiFilter();
  final List<RssiPoint> _points = [];
  Timer? _poll;
  Timer? _keepAlive;
  StreamSubscription<ScanEntry>? _scanSub;
  bool _paused = false;
  int? _lastRaw;
  DateTime? _lastSample;
  String? _error;

  SignalEnvironment _env = SignalEnvironment.vegetation;
  SignalCalibration? _cal;

  _CalStep _calStep = _CalStep.none;
  final List<int> _calBuffer = [];
  double _calDistance = 5;

  @override
  void initState() {
    super.initState();
    CalibrationStore.load(widget.deviceId).then((c) {
      if (mounted) setState(() => _cal = c);
    });
    if (widget.isConnected) {
      _poll = Timer.periodic(const Duration(seconds: 1), (_) => _readConnected());
      // The station closes an idle link after 120 s; reading the RSSI is not a
      // protocol frame, so a cheap GET_MODULE_INFO keeps the link open while
      // the technician is measuring.
      _keepAlive = Timer.periodic(const Duration(seconds: 60), (_) {
        if (!_paused) widget.station!.getModuleInfo().ignore();
      });
    } else {
      _scanSub = widget.scanner!.packets
          .where((e) => e.id == widget.deviceId)
          .listen((e) => _addSample(e.rssi));
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _keepAlive?.cancel();
    _scanSub?.cancel();
    super.dispose();
  }

  bool _reading = false;

  Future<void> _readConnected() async {
    if (_paused || _reading) return;
    final s = widget.station!;
    if (!s.currentLinkState.isReady) {
      if (mounted) setState(() => _error = 'Not connected');
      return;
    }
    _reading = true;
    try {
      _addSample(await s.readRssi());
      _error = null;
    } catch (e) {
      if (mounted) setState(() => _error = 'RSSI: $e');
    } finally {
      _reading = false;
    }
  }

  void _addSample(int rssi) {
    if (_paused || !mounted) return;
    final now = DateTime.now();
    final f = _filter.add(rssi);
    setState(() {
      _lastRaw = rssi;
      _lastSample = now;
      _points.add(RssiPoint(now, rssi, f));
      _points.removeWhere((p) => now.difference(p.time) > _window);
      if (_calStep != _CalStep.none) _onCalSample(rssi);
    });
  }

  DistanceEstimator get _estimator => DistanceEstimator(
        rssiAt1m: _cal?.rssiAt1m ?? DistanceEstimator.defaultRssiAt1m,
        exponent: _cal?.exponent ?? _env.exponent,
      );

  // ── Calibration ───────────────────────────────────────────────────────────

  Future<void> _startCalibration(_CalStep step) async {
    if (step == _CalStep.atDistance) {
      final d = await _askDistance();
      if (d == null) return;
      _calDistance = d;
    }
    setState(() {
      _calStep = step;
      _calBuffer.clear();
      _paused = false;
    });
  }

  void _onCalSample(int rssi) {
    _calBuffer.add(rssi);
    if (_calBuffer.length < _calSamples) return;
    final mean = _calBuffer.reduce((a, b) => a + b) / _calBuffer.length;
    final step = _calStep;
    _calStep = _CalStep.none;
    _calBuffer.clear();
    final SignalCalibration cal;
    if (step == _CalStep.at1m) {
      cal = SignalCalibration(mean, _cal?.exponent);
      showStatus('Calibrated: ${mean.toStringAsFixed(1)} dBm at 1 m');
    } else {
      final a = _cal?.rssiAt1m ?? DistanceEstimator.defaultRssiAt1m;
      final n = DistanceEstimator.exponentFromReference(
          rssiAt1m: a, rssiAtDistance: mean, meters: _calDistance);
      cal = SignalCalibration(a, n);
      showStatus('Path loss exponent n = ${n.toStringAsFixed(2)}');
    }
    _cal = cal;
    CalibrationStore.save(widget.deviceId, cal);
  }

  Future<double?> _askDistance() async {
    final ctrl = TextEditingController(text: '5');
    final r = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reference distance'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Measure the distance to the station (e.g. with a tape measure), '
              'stand there and keep the phone still.'),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Distance', suffixText: 'm'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(ctrl.text.replaceAll(',', '.'));
              Navigator.pop(ctx, (v != null && v > 1) ? v : null);
            },
            child: const Text('Start'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return r;
  }

  Future<void> _resetCalibration() async {
    await CalibrationStore.clear(widget.deviceId);
    setState(() => _cal = null);
    showStatus('Calibration removed');
  }

  void _resetData() => setState(() {
        _filter.reset();
        _points.clear();
        _lastRaw = null;
      });

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final f = _filter.value;
    final stats = _filter.stats;
    final est = f == null ? null : _estimator.estimate(f, sigma: stats.count >= 3 ? stats.stdDev : 3);

    return Scaffold(
      appBar: MetosAppBar(title: 'Signal analyzer', actions: [
        IconButton(
          tooltip: _paused ? 'Resume' : 'Pause',
          onPressed: () => setState(() => _paused = !_paused),
          icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
        ),
        IconButton(tooltip: 'Clear', onPressed: _resetData, icon: const Icon(Icons.delete_sweep_outlined)),
      ]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _sourceCard(),
          _distanceCard(est, f),
          const SectionLabel('Signal history (60 s)'),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 12, 8),
              child: SizedBox(height: 170, child: RssiChart(points: _points, window: _window)),
            ),
          ),
          _statsCard(stats, f),
          const SectionLabel('Environment'),
          _environmentCard(),
          const SectionLabel('Calibration'),
          _calibrationCard(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              'The distance is estimated from the signal strength. Obstacles, the '
              'orientation of the phone and your body change the signal by several dB, '
              'so the value is an orientation aid with the range shown, not a measurement.',
              style: TextStyle(fontSize: 11, color: context.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sourceCard() {
    final age = _lastSample == null ? null : DateTime.now().difference(_lastSample!).inSeconds;
    final source = widget.isConnected
        ? 'Connection · 1 reading per second'
        : 'Advertising packets · no connection';
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: ListTile(
        leading: SignalBars(rssi: _lastRaw),
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(widget.deviceName,
              maxLines: 1, softWrap: false, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        subtitle: Text(
          _error ??
              (_paused
                  ? 'Paused'
                  : '$source${age != null && age > 2 ? ' · last reading $age s ago' : ''}'),
          style: TextStyle(fontSize: 12, color: _error != null ? kColorBad : context.textMuted),
        ),
      ),
    );
  }

  Widget _distanceCard(DistanceEstimate? est, double? filtered) {
    final calibrating = _calStep != _CalStep.none;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: calibrating
            ? Column(children: [
                Text(
                  _calStep == _CalStep.at1m
                      ? 'Hold the phone 1 m from the station…'
                      : 'Stay at ${_calDistance.toStringAsFixed(1)} m from the station…',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w600, color: context.textPrimary),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: _calBuffer.length / _calSamples, color: context.green),
                const SizedBox(height: 6),
                Text('${_calBuffer.length} / $_calSamples readings',
                    style: TextStyle(fontSize: 11, color: context.textMuted)),
                TextButton(
                    onPressed: () => setState(() => _calStep = _CalStep.none), child: const Text('Cancel')),
              ])
            : est == null
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                        widget.isConnected
                            ? 'Waiting for the first reading…'
                            : 'Waiting for an advertising packet (METOS 5: about every 10 s)…',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: context.textMuted)),
                  )
                : Column(children: [
                    Text('Estimated distance', style: TextStyle(fontSize: 12, color: context.textMuted)),
                    const SizedBox(height: 4),
                    Text(
                      '≈ ${_fmt(est.meters)}',
                      style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: context.green),
                    ),
                    Text('${_fmt(est.minMeters)} – ${_fmt(est.maxMeters)}',
                        style: TextStyle(fontSize: 13, color: context.textMuted)),
                    const SizedBox(height: 10),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (final z in ProximityZone.values) _zoneChip(z, z == est.zone),
                    ]),
                  ]),
      ),
    );
  }

  String _fmt(double m) => m < 10 ? '${m.toStringAsFixed(1)} m' : '${m.round()} m';

  Widget _zoneChip(ProximityZone z, bool active) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: active ? context.green : context.green.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(children: [
            Text(z.label,
                style: TextStyle(
                    fontSize: 11, fontWeight: FontWeight.w700, color: active ? Colors.white : context.green)),
            Text(z.range, style: TextStyle(fontSize: 9, color: active ? Colors.white : context.textMuted)),
          ]),
        ),
      );

  Widget _statsCard(RssiStats s, double? f) {
    Widget cell(String label, String value) => Expanded(
          child: Column(children: [
            Text(value,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: context.textPrimary)),
            Text(label, style: TextStyle(fontSize: 10, color: context.textMuted)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          cell('Raw', _lastRaw == null ? '–' : '$_lastRaw'),
          cell('Filtered', f == null ? '–' : f.toStringAsFixed(1)),
          cell('σ (dB)', s.count < 3 ? '–' : s.stdDev.toStringAsFixed(1)),
          cell('Min / max', s.count == 0 ? '–' : '${s.min} / ${s.max}'),
          cell('Samples', '${s.count}'),
        ]),
      ),
    );
  }

  Widget _environmentCard() => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SegmentedButton<SignalEnvironment>(
              segments: [
                for (final e in SignalEnvironment.values)
                  ButtonSegment(value: e, label: Text(e.label, style: const TextStyle(fontSize: 12))),
              ],
              selected: {_env},
              onSelectionChanged: _cal?.exponent != null ? null : (s) => setState(() => _env = s.first),
            ),
            const SizedBox(height: 8),
            Text(
              _cal?.exponent != null
                  ? 'Measured path loss exponent n = ${_cal!.exponent!.toStringAsFixed(2)} is used.'
                  : '${_env.description} · n = ${_env.exponent}',
              style: TextStyle(fontSize: 11, color: context.textMuted),
            ),
          ]),
        ),
      );

  Widget _calibrationCard() {
    final a = _cal?.rssiAt1m;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            a == null
                ? 'Not calibrated — using ${DistanceEstimator.defaultRssiAt1m.toStringAsFixed(0)} dBm at 1 m '
                    '(typical value). Calibrate once per station for a better estimate.'
                : 'Calibrated: ${a.toStringAsFixed(1)} dBm at 1 m'
                    '${_cal!.exponent != null ? ' · n = ${_cal!.exponent!.toStringAsFixed(2)}' : ''}',
            style: TextStyle(fontSize: 12, color: context.textPrimary),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: _calStep == _CalStep.none ? () => _startCalibration(_CalStep.at1m) : null,
              icon: const Icon(Icons.straighten, size: 18),
              label: const Text('At 1 m'),
            ),
            OutlinedButton.icon(
              onPressed: _calStep == _CalStep.none && a != null
                  ? () => _startCalibration(_CalStep.atDistance)
                  : null,
              icon: const Icon(Icons.social_distance, size: 18),
              label: const Text('Measure n'),
            ),
            if (_cal != null)
              TextButton(onPressed: _resetCalibration, child: const Text('Reset')),
          ]),
          if (!widget.isConnected)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'In scan mode a METOS 5 station sends one packet about every 10 s, '
                'so a calibration takes about 2 minutes. Connected it takes 10 s.',
                style: TextStyle(fontSize: 11, color: context.textMuted),
              ),
            ),
        ]),
      ),
    );
  }
}
