// FR-11 Signal analyzer: live RSSI, smoothing and distance estimate.
//
// Layout: canvas board "Signal analyzer": distance first, then the signal
// history, whether the signal is rising ("Getting closer") and, when
// connected, the health of the connection. Surroundings and calibration are
// in the estimate settings sheet (top bar).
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
import '../scan/radar_view.dart' show formatMeters;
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
          const Text('Measure the distance to the device (e.g. with a tape measure), '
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
      appBar: McTopBar(
        leading: BackPill(widget.isConnected ? 'Device' : 'Devices'),
        title: 'Signal analyzer',
        trailing: [
          if (widget.station?.isSimulated ?? false) const DemoTag(),
          BarIconButton(
            icon: _paused ? Icons.play_arrow : Icons.pause,
            tooltip: _paused ? 'Resume' : 'Pause',
            onPressed: () => setState(() => _paused = !_paused),
          ),
          BarIconButton(
            icon: Icons.tune,
            tooltip: 'Estimate settings: surroundings and calibration',
            onPressed: _openSettings,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _distanceCard(est),
          const SizedBox(height: 12),
          _signalCard(stats, f),
          if (_trend() case final t?) ...[
            const SizedBox(height: 12),
            _trendCard(t),
          ],
          const SizedBox(height: 12),
          widget.isConnected ? _connectionCard(f) : _advertisingCard(),
        ],
      ),
    );
  }

  Widget _distanceCard(DistanceEstimate? est) {
    final c = context.mc;
    final calibrating = _calStep != _CalStep.none;
    if (calibrating) {
      return McCard(
        child: Column(children: [
          Text(
            _calStep == _CalStep.at1m
                ? 'Hold the phone 1 m from the device…'
                : 'Stay at ${_calDistance.toStringAsFixed(1)} m from the device…',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.text),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(value: _calBuffer.length / _calSamples, minHeight: 4),
          const SizedBox(height: 6),
          Text('${_calBuffer.length} / $_calSamples readings',
              style: kTabular.copyWith(fontSize: 12.5, color: c.textMuted)),
          TextButton(onPressed: () => setState(() => _calStep = _CalStep.none), child: const Text('Cancel')),
        ]),
      );
    }
    return McCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Estimated distance to ${widget.deviceName}',
            maxLines: 2, style: TextStyle(fontSize: 13, color: c.textMuted)),
        const SizedBox(height: 4),
        if (est == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              widget.isConnected
                  ? 'Waiting for the first reading…'
                  : 'Waiting for an advertising packet (METOS 5: about every 10 s)…',
              style: TextStyle(fontSize: 14, color: c.textMuted),
            ),
          )
        else ...[
          Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 10, children: [
            Text('≈ ${formatMeters(est.meters)}',
                style: kTabular.copyWith(fontSize: 44, fontWeight: FontWeight.w800, height: 1.1, color: c.text)),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('${formatMeters(est.minMeters, unit: false)} – ${formatMeters(est.maxMeters)}',
                  style: kTabular.copyWith(fontSize: 14, color: c.textMuted)),
            ),
          ]),
          const SizedBox(height: 10),
          Semantics(
            label: 'Zone ${est.zone.range}',
            child: Row(children: [
              for (final z in ProximityZone.values) ...[
                if (z != ProximityZone.values.first) const SizedBox(width: 4),
                Expanded(child: _zone(z, z == est.zone)),
              ],
            ]),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          _cal == null
              ? 'From signal strength, good to about a factor of 2. Hold the phone still, body out of the line.'
              : 'From signal strength, calibrated for this device. Hold the phone still.',
          style: TextStyle(fontSize: 12.5, height: 1.45, color: c.textMuted),
        ),
      ]),
    );
  }

  Widget _zone(ProximityZone z, bool active) {
    final c = context.mc;
    return Container(
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? c.brand : c.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(z.range,
          maxLines: 1,
          style: TextStyle(
              fontSize: 12, fontWeight: active ? FontWeight.w700 : FontWeight.w600, color: active ? Colors.white : c.textMuted)),
    );
  }

  Widget _signalCard(RssiStats s, double? f) {
    final c = context.mc;
    final age = _lastSample == null ? null : DateTime.now().difference(_lastSample!).inSeconds;
    final sub = _error ??
        (_paused
            ? 'Paused'
            : widget.isConnected
                ? 'last 60 s · 1 per s'
                : 'last 60 s · advertising${age != null && age > 2 ? ' · $age s ago' : ''}');
    Widget cell(String label, String value) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 12, color: c.textMuted)),
            const SizedBox(height: 2),
            Text(value, style: kTabular.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: c.text)),
          ]),
        );
    return McCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Signal strength', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.text))),
          Text(sub, style: TextStyle(fontSize: 12.5, color: _error != null ? c.errorInk : c.textMuted)),
        ]),
        const SizedBox(height: 10),
        SizedBox(height: 150, child: RssiChart(points: _points, window: _window)),
        const SizedBox(height: 8),
        Divider(height: 1, color: c.borderSubtle),
        const SizedBox(height: 8),
        Row(children: [
          cell('Now', _lastRaw == null ? '–' : '$_lastRaw'),
          cell('Filtered', f == null ? '–' : f.toStringAsFixed(1)),
          cell('Min / max', s.count == 0 ? '–' : '${s.min}/${s.max}'),
          cell('Spread σ', s.count < 3 ? '–' : '${s.stdDev.toStringAsFixed(1)} dB'),
        ]),
      ]),
    );
  }

  /// Change of the filtered signal over the last ~10 s; null until there is
  /// enough history.
  double? _trend() {
    if (_points.length < 3) return null;
    final last = _points.last;
    final target = last.time.subtract(const Duration(seconds: 10));
    RssiPoint? then;
    for (final p in _points) {
      if (!p.time.isAfter(target)) then = p;
    }
    if (then == null) return null;
    return last.filtered - then.filtered;
  }

  Widget _trendCard(double delta) {
    final c = context.mc;
    final up = delta >= 2;
    final down = delta <= -2;
    final (icon, tone, title, sub) = up
        ? (Icons.arrow_upward, Tone.brand, 'Getting closer', 'Signal up in the last 10 s')
        : down
            ? (Icons.arrow_downward, Tone.warm, 'Getting further', 'Signal down in the last 10 s')
            : (Icons.drag_handle, Tone.neutral, 'Steady', 'No real change in the last 10 s');
    final sign = delta >= 0 ? '+' : '−';
    return McCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(children: [
        IconCircle(icon, tone: tone, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.text)),
            Text(sub, style: TextStyle(fontSize: 13, color: c.textMuted)),
          ]),
        ),
        Text('$sign${delta.abs().toStringAsFixed(0)} dB',
            style: kTabular.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: tone.text(c))),
      ]),
    );
  }

  Widget _connectionCard(double? f) {
    final c = context.mc;
    final info = widget.station!.linkInfo;
    final weak = f != null && f < kWeakRssi;
    final now = DateTime.now();
    String ago(DateTime? t) {
      if (t == null) return '–';
      final s = now.difference(t).inMilliseconds / 1000;
      return s < 10 ? '${s.toStringAsFixed(1)} s ago' : '${s.round()} s ago';
    }

    String since(DateTime? t) {
      if (t == null) return '–';
      final d = now.difference(t);
      return d.inMinutes == 0 ? '${d.inSeconds} s' : '${d.inMinutes} min ${d.inSeconds % 60} s';
    }

    Widget cell(String label, String value) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 12, color: c.textMuted)),
          const SizedBox(height: 2),
          Text(value, style: kTabular.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: c.text)),
        ]);

    return McCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Connection', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.text))),
          weak ? const Pill('Weak link', tone: Tone.warm) : const Pill('Good link', tone: Tone.brand),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: cell('Response time',
                  info.lastRoundTrip == null ? '–' : '${info.lastRoundTrip!.inMilliseconds} ms')),
          Expanded(child: cell('Retries', '${info.retries} of ${info.requests}')),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: cell('Last answer', ago(info.lastAnswer))),
          Expanded(child: cell('Connected for', since(info.connectedAt))),
        ]),
        const SizedBox(height: 10),
        Divider(height: 1, color: c.borderSubtle),
        const SizedBox(height: 8),
        Text(
          weak
              ? 'Move closer before running the sensor test or saving settings.'
              : 'Strong enough for the sensor test and for saving settings from here.',
          style: TextStyle(fontSize: 13, height: 1.45, color: c.text2),
        ),
      ]),
    );
  }

  Widget _advertisingCard() {
    final c = context.mc;
    final now = DateTime.now();
    final perMinute = _points.where((p) => now.difference(p.time) <= const Duration(minutes: 1)).length;
    return McCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Advertising', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.text)),
        const SizedBox(height: 8),
        Text('$perMinute packets in the last minute',
            style: kTabular.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: c.text)),
        const SizedBox(height: 4),
        Text('Not connected. A METOS 5 device sends about 6 packets a minute; '
            'connect for one reading per second.',
            style: TextStyle(fontSize: 13, height: 1.45, color: c.textMuted)),
      ]),
    );
  }

  // ── Estimate settings sheet ───────────────────────────────────────────────

  Future<void> _openSettings() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => StatefulBuilder(builder: (ctx, setSheet) {
          final c = ctx.mc;
          final a = _cal?.rssiAt1m;
          void update(VoidCallback fn) {
            setState(fn);
            setSheet(() {});
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Estimate settings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.text)),
                const SizedBox(height: 12),
                Text('Surroundings', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.text2)),
                const SizedBox(height: 6),
                McSegmented<SignalEnvironment>(
                  semanticLabel: 'Surroundings',
                  options: [for (final e in SignalEnvironment.values) (e, e.label)],
                  selected: _env,
                  onChanged: _cal?.exponent != null ? null : (e) => update(() => _env = e),
                ),
                const SizedBox(height: 6),
                Text(
                  _cal?.exponent != null
                      ? 'The measured path loss exponent n = ${_cal!.exponent!.toStringAsFixed(2)} is used.'
                      : '${_env.description} · n = ${_env.exponent}',
                  style: TextStyle(fontSize: 12.5, color: c.textMuted),
                ),
                const SizedBox(height: 16),
                Text('Calibration', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.text2)),
                const SizedBox(height: 6),
                Text(
                  a == null
                      ? 'Not calibrated: ${DistanceEstimator.defaultRssiAt1m.toStringAsFixed(0)} dBm at 1 m '
                          '(typical value). Calibrate once per device for a better estimate.'
                      : '${a.toStringAsFixed(1)} dBm at 1 m'
                          '${_cal!.exponent != null ? ' · n = ${_cal!.exponent!.toStringAsFixed(2)}' : ''}',
                  style: TextStyle(fontSize: 14, height: 1.45, color: c.text),
                ),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  OutlinedButton.icon(
                    onPressed: _calStep == _CalStep.none
                        ? () {
                            Navigator.pop(ctx);
                            _startCalibration(_CalStep.at1m);
                          }
                        : null,
                    icon: const Icon(Icons.straighten, size: 18),
                    label: const Text('Calibrate at 1 m'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _calStep == _CalStep.none && a != null
                        ? () {
                            Navigator.pop(ctx);
                            _startCalibration(_CalStep.atDistance);
                          }
                        : null,
                    icon: const Icon(Icons.social_distance, size: 18),
                    label: const Text('Measure n'),
                  ),
                  if (_cal != null)
                    TextButton(
                      onPressed: () async {
                        await _resetCalibration();
                        setSheet(() {});
                      },
                      child: const Text('Remove calibration'),
                    ),
                ]),
                if (!widget.isConnected)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Not connected, a METOS 5 device sends one packet about every 10 s, '
                      'so a calibration takes about 2 minutes. Connected it takes 10 s.',
                      style: TextStyle(fontSize: 12.5, color: c.textMuted),
                    ),
                  ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () {
                    _resetData();
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Clear the readings'),
                  style: TextButton.styleFrom(foregroundColor: c.textMuted),
                ),
              ]),
            ),
          );
        }),
      );
}
