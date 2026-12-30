// FR-05 Sensor settings (GET/SET_SENS_SETTINGS): which sensor is on which
// input, rain gauge and water meter resolution, soil media, features.
//
// Layout: canvas board "Sensor settings". Each setting is a row with its
// current value; a changed row is highlighted until it is saved. The save
// dock says what changes; after saving, the app offers to rebuild the sensor
// map, which the device needs to log the new sensors.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';
import 'sensor_map_flow.dart';

// ── Option lists ──────────────────────────────────────────────────────────────

const kRainInputTypes = ["Rain gauge", "Water meter (resettable)", "Water meter (accumulative)"];
const kRainGaugeRes = ["0.1 mm", "0.2 mm", "0.5 mm"];
const kWaterMeterRes = ["0.1 L", "1 L", "10 L", "100 L", "1000 L"];
const kSensInputTypes = [
  "PI-Bus", "Decagon/METER EC5", "Decagon/METER 10HS",
  "Decagon leaf wetness", "METER PHYTOS 31", "Decagon MPS1",
  "Decagon MPS2", "Decagon MPS6", "METER TEROS 12",
  "Decagon/METER 5TE", "Decagon/METER 5TM", "Decagon/METER GS3",
  "Decagon/METER ES-2(F)", "Decagon/METER GS1", "METER CTD-10/HYDROS 21",
  "PI54D", "METER TEROS 21", "Generic analog voltage",
  "Analog water pressure", "Analog tensiometer", "Analog irrigation",
  "Analog water level", "Analog dendrometer",
];
const kSoilMediaTypes = ["Mineral soil", "Potting soil", "Rockwool soil", "Perlite soil", "Peat soil"];
const kTempTypes = ["Air temperature", "Soil temperature", "Dry bulb temperature", "Wet bulb temperature"];
const kUswsTypes = ["DC / PI-Bus", "Ultrasonic UART", "PI-Bus"];

// Analog sensor types that need scale/offset fields
const kAnalogSensTypes = [18, 19, 20, 21, 22]; // indices in kSensInputTypes

class SensorSettingsScreen extends StatefulWidget {
  final StationRepository station;
  const SensorSettingsScreen({super.key, required this.station});

  @override
  State<SensorSettingsScreen> createState() => _SensorSettingsScreenState();
}

class _SensorSettingsScreenState extends State<SensorSettingsScreen> {
  SensSettings? _settings;
  SensSettings? _loaded; // as last read from the device
  String? _error;
  bool _isLoading = true;
  bool _isSaving = false;

  // Analog scale/offset per SENS input (index 0..3)
  final List<TextEditingController> _scale = [];
  final List<TextEditingController> _offset = [];

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  void _disposeControllers() {
    for (final c in [..._scale, ..._offset]) {
      c.dispose();
    }
    _scale.clear();
    _offset.clear();
  }

  void _initControllers(SensSettings s) {
    _disposeControllers();
    final scales = [s.analogSens1ScaleEnd, s.analogSens2ScaleEnd, s.analogSens3ScaleEnd, s.analogSens4ScaleEnd];
    final offsets = [s.analogSens1Offset, s.analogSens2Offset, s.analogSens3Offset, s.analogSens4Offset];
    for (var i = 0; i < 4; i++) {
      _scale.add(TextEditingController(text: '${scales[i]}')..addListener(_refresh));
      _offset.add(TextEditingController(text: '${offsets[i]}')..addListener(_refresh));
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSettings() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final s = await widget.station.getSensSettings();
      _initControllers(s);
      if (mounted) {
        setState(() {
          _settings = s;
          _loaded = s.copy();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyControllers(SensSettings s) {
    int v(TextEditingController c, int fallback) => int.tryParse(c.text) ?? fallback;
    s.analogSens1ScaleEnd = v(_scale[0], 1000);
    s.analogSens1Offset = v(_offset[0], 0);
    s.analogSens2ScaleEnd = v(_scale[1], 1000);
    s.analogSens2Offset = v(_offset[1], 0);
    s.analogSens3ScaleEnd = v(_scale[2], 1000);
    s.analogSens3Offset = v(_offset[2], 0);
    s.analogSens4ScaleEnd = v(_scale[3], 1000);
    s.analogSens4Offset = v(_offset[3], 0);
  }

  /// Names of the settings that differ from what the device has.
  List<String> _changes() {
    final s = _settings, l = _loaded;
    if (s == null || l == null || _scale.length < 4) return const [];
    final now = s.copy();
    _applyControllers(now);
    return [
      if (now.rainInputType != l.rainInputType) 'Rain input',
      if (now.rainGaugeRes != l.rainGaugeRes || now.waterMeterRes != l.waterMeterRes) 'Rain resolution',
      if (now.reedInputType != l.reedInputType) 'Reed input',
      if (now.reedRainGaugeRes != l.reedRainGaugeRes || now.reedWaterMeterRes != l.reedWaterMeterRes)
        'Reed resolution',
      if (now.sens1Type != l.sens1Type) 'SENS-1',
      if (now.sens2Type != l.sens2Type) 'SENS-2',
      if (now.sens3Type != l.sens3Type) 'SENS-3',
      if (now.sens4Type != l.sens4Type) 'SENS-4',
      if (now.analogSens1ScaleEnd != l.analogSens1ScaleEnd || now.analogSens1Offset != l.analogSens1Offset)
        'SENS-1 scale',
      if (now.analogSens2ScaleEnd != l.analogSens2ScaleEnd || now.analogSens2Offset != l.analogSens2Offset)
        'SENS-2 scale',
      if (now.analogSens3ScaleEnd != l.analogSens3ScaleEnd || now.analogSens3Offset != l.analogSens3Offset)
        'SENS-3 scale',
      if (now.analogSens4ScaleEnd != l.analogSens4ScaleEnd || now.analogSens4Offset != l.analogSens4Offset)
        'SENS-4 scale',
      if (now.soilMediaType != l.soilMediaType) 'Soil media',
      if (now.temp1Type != l.temp1Type) 'TEMP-1',
      if (now.temp2Type != l.temp2Type) 'TEMP-2',
      if (now.uswsType != l.uswsType) 'Ultrasonic wind',
      if (now.frostMonitoring != l.frostMonitoring) 'Frost monitoring',
      if (now.waterMark != l.waterMark) 'Watermark',
    ];
  }

  Future<void> _saveSettings() async {
    final s = _settings;
    if (s == null) return;
    _applyControllers(s);
    final changed = _changes().isNotEmpty;
    var saved = false;
    setState(() => _isSaving = true);
    try {
      await widget.station.setSensSettings(s);
      saved = true;
      showStatus('Settings saved');
      await Future.delayed(const Duration(milliseconds: 800));
      await _loadSettings(); // read back what the device stored
    } catch (e) {
      showStatus('Not saved: $e', success: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }

    // The device only logs the new sensors after its sensor map is rebuilt.
    if (saved && changed && mounted) {
      await rebuildSensorMap(context, widget.station, afterSave: true);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final s = _settings;
    final changes = _changes();
    return Scaffold(
      appBar: McTopBar(
        leading: const BackPill('Device'),
        title: 'Sensor settings',
        trailing: [
          if (widget.station.isSimulated) const DemoTag(),
          BarIconButton(
            icon: Icons.refresh,
            tooltip: 'Read again from the device',
            onPressed: _isLoading || _isSaving ? null : _loadSettings,
          ),
        ],
      ),
      bottomNavigationBar: s == null
          ? null
          : SaveDock(
              title: changes.isEmpty
                  ? 'No changes'
                  : '${changes.length} change${changes.length == 1 ? '' : 's'} · ${changes.take(2).join(', ')}'
                      '${changes.length > 2 ? '…' : ''}',
              subtitle: changes.isEmpty
                  ? 'Read from the device'
                  : 'After saving, the app offers to rebuild the sensor map',
              onPressed: changes.isEmpty || _isSaving ? null : _saveSettings,
              busy: _isSaving,
            ),
      body: _isLoading && s == null
          ? const Center(child: CircularProgressIndicator())
          : s == null
              ? ListView(padding: const EdgeInsets.all(16), children: [
                  StateCard(
                    tone: Tone.error,
                    icon: Icons.error_outline,
                    title: 'Settings not received.',
                    message: _error,
                    actionLabel: 'Retry',
                    onAction: _loadSettings,
                  ),
                ])
              : _form(s),
    );
  }

  Widget _form(SensSettings s) {
    final l = _loaded ?? s;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      const SectionLabel('Rain input'),
      const SizedBox(height: 6),
      ListBox(children: [
        _select('Type', kRainInputTypes, s.rainInputType, l.rainInputType, (v) => s.rainInputType = v),
        if (s.rainInputType == 0)
          _select('Resolution', kRainGaugeRes, s.rainGaugeRes, l.rainGaugeRes, (v) => s.rainGaugeRes = v)
        else
          _select('Resolution', kWaterMeterRes, s.waterMeterRes, l.waterMeterRes, (v) => s.waterMeterRes = v),
      ]),
      const SizedBox(height: 4),
      const SectionLabel('Reed input'),
      const SizedBox(height: 6),
      ListBox(children: [
        _select('Type', kRainInputTypes, s.reedInputType, l.reedInputType, (v) => s.reedInputType = v),
        if (s.reedInputType == 0)
          _select('Resolution', kRainGaugeRes, s.reedRainGaugeRes, l.reedRainGaugeRes, (v) => s.reedRainGaugeRes = v)
        else
          _select(
              'Resolution', kWaterMeterRes, s.reedWaterMeterRes, l.reedWaterMeterRes, (v) => s.reedWaterMeterRes = v),
      ]),
      const SizedBox(height: 4),
      const SectionLabel('SENS inputs'),
      const SizedBox(height: 6),
      ListBox(children: [
        ..._sens(0, s.sens1Type, l.sens1Type, (v) => s.sens1Type = v),
        ..._sens(1, s.sens2Type, l.sens2Type, (v) => s.sens2Type = v),
        ..._sens(2, s.sens3Type, l.sens3Type, (v) => s.sens3Type = v),
        ..._sens(3, s.sens4Type, l.sens4Type, (v) => s.sens4Type = v),
        _select('Soil media', kSoilMediaTypes, s.soilMediaType, l.soilMediaType, (v) => s.soilMediaType = v),
      ]),
      const SizedBox(height: 4),
      const SectionLabel('Temperature and wind'),
      const SizedBox(height: 6),
      ListBox(children: [
        _select('TEMP-1', kTempTypes, s.temp1Type, l.temp1Type, (v) => s.temp1Type = v),
        _select('TEMP-2', kTempTypes, s.temp2Type, l.temp2Type, (v) => s.temp2Type = v),
        _select('Ultrasonic wind', kUswsTypes, s.uswsType, l.uswsType, (v) => s.uswsType = v),
      ]),
      const SizedBox(height: 4),
      const SectionLabel('Features'),
      const SizedBox(height: 6),
      ListBox(children: [
        _switch('Frost monitoring', 'Frost alerts from TEMP-1 and TEMP-2', s.frostMonitoring, l.frostMonitoring,
            (v) => s.frostMonitoring = v),
        _switch('Watermark', 'Watermark soil moisture sensors', s.waterMark, l.waterMark, (v) => s.waterMark = v),
      ]),
    ]);
  }

  Widget _select(String label, List<String> options, int value, int loaded, void Function(int) set) {
    final safe = value.clamp(0, options.length - 1);
    return SelectRow(
      label: label,
      value: options[safe],
      changed: value != loaded,
      onTap: () async {
        final v = await pickOption<int>(
          context,
          title: label,
          options: [for (var i = 0; i < options.length; i++) (i, options[i])],
          selected: safe,
        );
        if (v != null && mounted) setState(() => set(v));
      },
    );
  }

  /// SENS-n type row, plus scale and offset fields for analog sensors.
  List<Widget> _sens(int i, int type, int loaded, void Function(int) set) {
    final label = 'SENS-${i + 1}';
    return [
      _select(label, kSensInputTypes, type, loaded, set),
      if (kAnalogSensTypes.contains(type) && _scale.length > i)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
          child: Row(children: [
            Expanded(child: _number('Scale end (${_unit(type)})', _scale[i], signed: false)),
            const SizedBox(width: 10),
            Expanded(child: _number('Offset (${_unit(type)})', _offset[i], signed: true)),
          ]),
        ),
    ];
  }

  static String _unit(int type) => type == 21 ? 'cm' : type == 22 ? 'µm' : 'mbar';

  Widget _number(String label, TextEditingController ctrl, {required bool signed}) {
    return TextField(
      controller: ctrl,
      keyboardType: TextInputType.numberWithOptions(signed: signed),
      inputFormatters: signed
          ? [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*'))]
          : [FilteringTextInputFormatter.digitsOnly],
      style: kTabular.copyWith(fontSize: 15),
      decoration: InputDecoration(labelText: label),
    );
  }

  Widget _switch(String label, String sub, bool value, bool loaded, void Function(bool) set) {
    final c = context.mc;
    return Material(
      color: value != loaded ? c.brandSubtle : Colors.transparent,
      child: SwitchListTile(
        title: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text)),
        subtitle: Text(sub, style: TextStyle(fontSize: 13, color: c.textMuted)),
        value: value,
        onChanged: (v) => setState(() => set(v)),
      ),
    );
  }
}
