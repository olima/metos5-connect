// FR-04 Sensor test: the device measures every input now and sends the values.
//
// Layout: canvas board "Sensor test". The summary comes first, then what needs
// attention (errors, sensors not in the sensor map yet), then the readings.
// The test does not use the sensor map, so a sensor found here but missing
// from the sensor list is offered for a sensor map rebuild.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';
import 'sensor_format.dart';
import 'sensor_map_flow.dart';

class SensorTestScreen extends StatefulWidget {
  final StationRepository station;
  const SensorTestScreen({super.key, required this.station});

  @override
  State<SensorTestScreen> createState() => _SensorTestScreenState();
}

class _SensorTestScreenState extends State<SensorTestScreen> {
  List<SensorMeas> _values = [];
  Set<int>? _mappedChannels; // channels in the sensor map (sensor list)
  bool _running = false;
  String? _error;
  Duration? _took;
  final Stopwatch _sw = Stopwatch();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _run() async {
    setState(() {
      _running = true;
      _error = null;
      _values = [];
    });
    _sw
      ..reset()
      ..start();
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    try {
      final values = await widget.station.runSensorTest();
      _took = _sw.elapsed;
      if (!mounted) return;
      setState(() => _values = values);
      _loadMap();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      _sw.stop();
      _tick?.cancel();
      if (mounted) setState(() => _running = false);
    }
  }

  /// The sensor list tells which channels the device logs (its sensor map).
  Future<void> _loadMap() async {
    try {
      final list = await widget.station.getSensorList();
      if (mounted) setState(() => _mappedChannels = {for (final s in list) s.channel});
    } catch (_) {
      // Without the list the comparison is just not shown.
    }
  }

  Future<void> _rebuildMap() async {
    if (await rebuildSensorMap(context, widget.station) && mounted) {
      setState(() => _mappedChannels = null);
      await _loadMap();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: McTopBar(
        leading: const BackPill('Device'),
        title: 'Sensor test',
        trailing: [
          if (widget.station.isSimulated) const DemoTag(),
          if (!_running)
            OutlinedButton.icon(
              onPressed: _run,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Run again'),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.mc.brand,
                minimumSize: const Size(44, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(McRadius.control)),
                textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      body: _running
          ? _measuring()
          : _error != null
              ? _failed()
              : _results(),
    );
  }

  Widget _measuring() {
    final c = context.mc;
    final s = _sw.elapsed.inSeconds;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      McCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Measuring every input…', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.text)),
          const SizedBox(height: 4),
          Text('$s s · up to 1 min with SDI-12 probes',
              style: kTabular.copyWith(fontSize: 13, color: c.textMuted)),
          const SizedBox(height: 14),
          const LinearProgressIndicator(minHeight: 4),
        ]),
      ),
      const SizedBox(height: 12),
      // Skeleton rows in the final shape.
      ListBox(children: [
        for (var i = 0; i < 5; i++)
          SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                Container(width: 120, height: 12, decoration: _skel(c)),
                const Spacer(),
                Container(width: 60, height: 12, decoration: _skel(c)),
              ]),
            ),
          ),
      ]),
    ]);
  }

  BoxDecoration _skel(MetosColors c) =>
      BoxDecoration(color: c.borderSubtle, borderRadius: BorderRadius.circular(6));

  Widget _failed() => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        StateCard(
          tone: Tone.error,
          icon: Icons.error_outline,
          title: 'Sensor test failed.',
          message: _error,
          actionLabel: 'Try again',
          onAction: _run,
        ),
      ]);

  Widget _results() {
    final c = context.mc;
    if (_values.isEmpty) {
      return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: const [
        StateCard(
          tone: Tone.neutral,
          icon: Icons.sensors_off,
          title: 'No values.',
          message: 'The device found no sensor on its inputs.',
        ),
      ]);
    }

    final ok = _values.where((v) => v.isOk).toList();
    final errors = _values.where((v) => v.status == 2).toList();
    final unavailable = _values.where((v) => v.status == 1).toList();
    final mapped = _mappedChannels;
    final notMapped = mapped == null ? <SensorMeas>[] : ok.where((v) => !mapped.contains(v.channel)).toList();
    final power = ok.where((v) => isPowerSensor(v.sensCode)).toList();
    final readings = ok.where((v) => !isPowerSensor(v.sensCode)).toList();
    final took = _took == null ? '' : ' · took ${_took!.inSeconds} s';

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      McCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${ok.length} of ${_values.length} values OK',
              style: kTabular.copyWith(fontSize: 20, fontWeight: FontWeight.w800, color: c.text)),
          const SizedBox(height: 4),
          Text('Measured just now$took', style: kTabular.copyWith(fontSize: 13, color: c.textMuted)),
        ]),
      ),
      if (notMapped.isNotEmpty) ...[
        const SizedBox(height: 12),
        _attention(notMapped.length),
      ],
      if (errors.isNotEmpty || unavailable.isNotEmpty) ...[
        const SizedBox(height: 4),
        const SectionLabel('Needs attention'),
        const SizedBox(height: 6),
        ListBox(children: [
          for (final v in errors) _errorRow(v),
          for (final v in unavailable)
            ValueRow(
              label: sensorLabel(v.sensCode, v.shortName),
              sub: 'No value in this test',
              meta: 'ch ${v.channel}',
              value: '–',
              color: c.textMuted,
            ),
        ]),
      ],
      if (power.isNotEmpty) ...[
        const SizedBox(height: 4),
        const SectionLabel('Power'),
        const SizedBox(height: 6),
        ListBox(children: [for (final v in power) _row(v, notMapped)]),
      ],
      if (readings.isNotEmpty) ...[
        const SizedBox(height: 4),
        const SectionLabel('Readings'),
        const SizedBox(height: 6),
        ListBox(children: [for (final v in readings) _row(v, notMapped)]),
      ],
    ]);
  }

  Widget _row(SensorMeas v, List<SensorMeas> notMapped) => ValueRow(
        label: sensorLabel(v.sensCode, v.shortName),
        sub: notMapped.contains(v) ? 'Not in the sensor map yet' : null,
        meta: 'ch ${v.channel}',
        value: formatMeas(v),
      );

  Widget _errorRow(SensorMeas v) {
    final c = context.mc;
    return Container(
      color: c.errorTint,
      child: ValueRow(
        label: '${sensorLabel(v.sensCode, v.shortName)} · error',
        sub: 'Check the cable and the sensor settings',
        meta: 'ch ${v.channel}',
        value: '',
        color: c.errorInk,
      ),
    );
  }

  Widget _attention(int count) {
    final c = context.mc;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.warmTint, borderRadius: BorderRadius.circular(McRadius.card)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: c.surface, shape: BoxShape.circle),
          child: Icon(Icons.error_outline, size: 18, color: c.warmIcon),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: count == 1 ? '1 value is new. ' : '$count values are new. ',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const TextSpan(text: 'They are not logged until the sensor map is rebuilt.'),
              ]),
              style: TextStyle(fontSize: 14, height: 1.45, color: c.warmInk),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _rebuildMap,
              style: OutlinedButton.styleFrom(
                foregroundColor: c.warmInk,
                backgroundColor: c.surface,
                side: BorderSide(color: c.warmInk.withValues(alpha: 0.3)),
                minimumSize: const Size(44, 40),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(McRadius.control)),
                textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700),
              ),
              child: const Text('Rebuild sensor map'),
            ),
          ]),
        ),
      ]),
    );
  }
}
