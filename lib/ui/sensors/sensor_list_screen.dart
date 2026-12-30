// FR-03 Sensor list (GET_SENSOR_LIST): the sensors the device logs, as
// stored in its sensor map. After changing the sensor settings the map has
// to be rebuilt (button in the top bar), otherwise this list stays as it was.

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';
import 'sensor_format.dart';
import 'sensor_map_flow.dart';

class SensorListScreen extends StatefulWidget {
  final StationRepository station;
  const SensorListScreen({super.key, required this.station});

  @override
  State<SensorListScreen> createState() => _SensorListScreenState();
}

class _SensorListScreenState extends State<SensorListScreen> {
  List<SensorInfo>? _sensors;
  String? _error;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSensors();
  }

  Future<void> _loadSensors() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final sensors = await widget.station.getSensorList();
      if (mounted) setState(() => _sensors = sensors);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _rebuildMap() async {
    if (await rebuildSensorMap(context, widget.station) && mounted) {
      await _loadSensors();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final list = _sensors;
    return Scaffold(
      appBar: McTopBar(
        leading: const BackPill('Device'),
        title: 'Sensors',
        trailing: [
          if (widget.station.isSimulated) const DemoTag(),
          BarIconButton(
            icon: Icons.account_tree_outlined,
            tooltip: 'Rebuild sensor map',
            onPressed: _isLoading ? null : _rebuildMap,
          ),
          BarIconButton(icon: Icons.refresh, tooltip: 'Reload', onPressed: _isLoading ? null : _loadSensors),
        ],
      ),
      body: _isLoading && list == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
              if (_error != null)
                StateCard(
                  tone: Tone.error,
                  icon: Icons.error_outline,
                  title: 'Sensor list not received.',
                  message: _error,
                  actionLabel: 'Retry',
                  onAction: _loadSensors,
                )
              else if (list != null && list.isEmpty)
                const StateCard(
                  tone: Tone.neutral,
                  icon: Icons.sensors_off,
                  title: 'No sensors in the sensor map.',
                  message: 'Rebuild the map after connecting sensors.',
                )
              else if (list != null) ...[
                McCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${list.length} sensor value${list.length == 1 ? '' : 's'} logged',
                        style: kTabular.copyWith(fontSize: 20, fontWeight: FontWeight.w800, color: c.text)),
                    const SizedBox(height: 4),
                    Text('From the sensor map. Run the sensor test for live values.',
                        style: TextStyle(fontSize: 13, color: c.textMuted)),
                  ]),
                ),
                const SizedBox(height: 12),
                ListBox(children: [for (final s in list) _row(s)]),
              ],
            ]),
    );
  }

  Widget _row(SensorInfo s) {
    final c = context.mc;
    final attrs = s.attributes.label;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.brandTint, borderRadius: BorderRadius.circular(10)),
            child: Text('${s.channel}',
                style: kTabular.copyWith(fontSize: 14, fontWeight: FontWeight.w800, color: c.brandInk)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sensorLabel(s.sensCode, s.shortName),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text)),
              if (attrs.isNotEmpty)
                Text(attrs.toLowerCase().replaceAll(' ', ' · '),
                    style: TextStyle(fontSize: 12.5, color: c.textMuted)),
            ]),
          ),
          Text(s.unit.isEmpty ? '–' : s.unit,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.text2)),
        ]),
      ),
    );
  }
}
