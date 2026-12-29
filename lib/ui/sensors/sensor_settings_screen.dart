import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../../app/theme.dart';
import '../common/common_widgets.dart';
import 'sensor_map_flow.dart';

// ── Option lists ──────────────────────────────────────────────────────────────

const kRainInputTypes    = ["Rain Gauge", "Water Meter (Resettable)", "Water Meter (Accumulative)"];
const kRainGaugeRes      = ["0.1 mm", "0.2 mm", "0.5 mm"];
const kWaterMeterRes     = ["0.1 L", "1 L", "10 L", "100 L", "1000 L"];
const kSensInputTypes    = [
  "PI-BUS", "Decagon/METER EC5", "Decagon/METER 10HS",
  "Decagon LEAF WETNESS", "METER PHYTOS 31", "Decagon MPS1",
  "Decagon MPS2", "Decagon MPS6", "METER TEROS 12",
  "Decagon/METER 5TE", "Decagon/METER 5TM", "Decagon/METER GS3",
  "Decagon/METER ES-2(F)", "Decagon/METER GS1", "METER CTD-10/HYDROS 21",
  "PI54D", "METER TEROS 21", "Generic analog voltage",
  "Analog water pressure", "Analog tensiometer", "Analog irrigation",
  "Analog water level", "Analog dendrometer",
];
const kSoilMediaTypes    = ["Mineral soil", "Potting soil", "Rockwool soil", "Perlite soil", "Peat soil"];
const kTempTypes         = ["Air temperature", "Soil temperature", "Dry bulb temperature", "Wet bulb temperature"];
const kUswsTypes         = ["DC/PI-BUS", "USW UART", "PI-BUS"];

// Analog sensor types that need scale/offset fields
const kAnalogSensTypes   = [18, 19, 20, 21, 22]; // indices in kSensInputTypes

class SensorSettingsScreen extends StatefulWidget {
  final StationRepository station;
  const SensorSettingsScreen({super.key, required this.station});

  @override
  State<SensorSettingsScreen> createState() => _SensorSettingsScreenState();
}

class _SensorSettingsScreenState extends State<SensorSettingsScreen> {
  SensSettings? _settings;
  bool          _isLoading = true;
  bool          _isSaving  = false;

  /// Settings as last read from the station, to see whether a save changed them.
  List<int>?    _loadedBytes;

  // Analog sensor text controllers
  late TextEditingController _s1ScaleCtrl, _s1OffsetCtrl;
  late TextEditingController _s2ScaleCtrl, _s2OffsetCtrl;
  late TextEditingController _s3ScaleCtrl, _s3OffsetCtrl;
  late TextEditingController _s4ScaleCtrl, _s4OffsetCtrl;
  late TextEditingController _sdi12Ctrl;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    if (_settings != null) _disposeControllers();
    super.dispose();
  }

  // The controllers only exist after the first successful load.
  void _disposeControllers() {
    _s1ScaleCtrl.dispose(); _s1OffsetCtrl.dispose();
    _s2ScaleCtrl.dispose(); _s2OffsetCtrl.dispose();
    _s3ScaleCtrl.dispose(); _s3OffsetCtrl.dispose();
    _s4ScaleCtrl.dispose(); _s4OffsetCtrl.dispose();
    _sdi12Ctrl.dispose();
  }

  void _initControllers(SensSettings s) {
    _s1ScaleCtrl  = TextEditingController(text: s.analogSens1ScaleEnd.toString());
    _s1OffsetCtrl = TextEditingController(text: s.analogSens1Offset.toString());
    _s2ScaleCtrl  = TextEditingController(text: s.analogSens2ScaleEnd.toString());
    _s2OffsetCtrl = TextEditingController(text: s.analogSens2Offset.toString());
    _s3ScaleCtrl  = TextEditingController(text: s.analogSens3ScaleEnd.toString());
    _s3OffsetCtrl = TextEditingController(text: s.analogSens3Offset.toString());
    _s4ScaleCtrl  = TextEditingController(text: s.analogSens4ScaleEnd.toString());
    _s4OffsetCtrl = TextEditingController(text: s.analogSens4Offset.toString());
    _sdi12Ctrl    = TextEditingController(text: "0");
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    try {
      final s = await widget.station.getSensSettings();
      if (_settings != null) _disposeControllers(); // reload after save
      _initControllers(s);
      _loadedBytes = s.toBytes();
      if (mounted) setState(() => _settings = s);
    } catch (e) {
      showStatus("Error: $e", success: false);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveSettings() async {
    if (_settings == null) return;

    // Read analog values from controllers
    _settings!.analogSens1ScaleEnd = int.tryParse(_s1ScaleCtrl.text) ?? 1000;
    _settings!.analogSens1Offset   = int.tryParse(_s1OffsetCtrl.text) ?? 0;
    _settings!.analogSens2ScaleEnd = int.tryParse(_s2ScaleCtrl.text) ?? 1000;
    _settings!.analogSens2Offset   = int.tryParse(_s2OffsetCtrl.text) ?? 0;
    _settings!.analogSens3ScaleEnd = int.tryParse(_s3ScaleCtrl.text) ?? 1000;
    _settings!.analogSens3Offset   = int.tryParse(_s3OffsetCtrl.text) ?? 0;
    _settings!.analogSens4ScaleEnd = int.tryParse(_s4ScaleCtrl.text) ?? 1000;
    _settings!.analogSens4Offset   = int.tryParse(_s4OffsetCtrl.text) ?? 0;

    final changed = !_sameBytes(_settings!.toBytes(), _loadedBytes);
    var saved = false;
    setState(() => _isSaving = true);
    try {
      await widget.station.setSensSettings(_settings!);
      saved = true;
      showStatus("Settings saved", success: true);
      await Future.delayed(const Duration(milliseconds: 800));
      await _loadSettings(); // read back what the station stored
    } catch (e) {
      showStatus("Error: $e", success: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }

    // The station only uses new settings for logging after its sensor map
    // is rebuilt (terminal option 8 / restart).
    if (saved && changed && mounted) {
      await rebuildSensorMap(context, widget.station, afterSave: true);
    }
  }

  static bool _sameBytes(List<int> a, List<int>? b) {
    if (b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // ── Widgets ───────────────────────────────────────────────────────────────

  Widget _buildSectionLabel(String label, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 16, 6),
      child: Row(
        children: [
          Icon(icon, size: 14, color: green),
          const SizedBox(width: 7),
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: isDark ? kTextMutedDark : kTextMutedLight,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({required List<Widget> children}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(children: children),
      ),
    );
  }

  Widget _buildDropdown(
    String label,
    List<String> options,
    int value,
    void Function(int) onChanged, {
    IconData icon = Icons.settings,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: DropdownButtonFormField<int>(
        // initialValue + key: the field follows a changed value (e.g. after reload)
        key: ValueKey(value),
        initialValue: value.clamp(0, options.length - 1),
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: green, size: 18),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: green),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        items: options.asMap().entries.map((e) => DropdownMenuItem(
          value: e.key,
          child: Text(e.value, style: const TextStyle(fontSize: 13)),
        )).toList(),
        onChanged: (v) { if (v != null) onChanged(v); },
      ),
    );
  }

  Widget _buildSwitch(
    String label,
    String subtitle,
    bool value,
    void Function(bool) onChanged,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;
    return SwitchListTile(
      title: Text(label, style: TextStyle(
        fontSize: 13, fontWeight: FontWeight.w500,
        color: isDark ? kTextPrimaryDark : kTextPrimaryLight,
      )),
      subtitle: Text(subtitle, style: TextStyle(
        fontSize: 11,
        color: isDark ? kTextMutedDark : kTextMutedLight,
      )),
      value: value,
      activeThumbColor: green,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController ctrl, {
    bool signed = false,
    String? hint,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: TextFormField(
        controller: ctrl,
        keyboardType: TextInputType.numberWithOptions(signed: signed),
        inputFormatters: signed
            ? [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*'))]
            : [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: green),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ),
    );
  }

  // Show scale/offset fields only for analog sensor types
  List<Widget> _buildAnalogFields(
    int sensorType,
    TextEditingController scaleCtrl,
    TextEditingController offsetCtrl,
    String inputName,
  ) {
    if (!kAnalogSensTypes.contains(sensorType)) return [];
    final unit = sensorType == 21 ? "cm" : sensorType == 22 ? "um" : "mBar";
    return [
      _buildTextField("End of Scale ($inputName) [$unit]", scaleCtrl),
      _buildTextField("Offset ($inputName) [$unit]", offsetCtrl, signed: true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;
    final s      = _settings;

    return Scaffold(
      appBar: AppBar(
        title: Image.asset(
          kLogoAsset,
          height: 28,
        ),
        iconTheme: IconThemeData(color: isDark ? kMetosGreenDark : Colors.white),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: isDark ? kMetosGreenDark : Colors.white),
            onPressed: _isLoading ? null : _loadSettings,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: () => themeNotifier.toggle(),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Icon(
                  isDark ? Icons.light_mode : Icons.dark_mode,
                  key: ValueKey(isDark),
                  color: isDark ? kMetosGreenDark : Colors.white,
                  size: 22,
                ),
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: green))
          : s == null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline, size: 64,
                          color: isDark ? kTextMutedDark : kInactiveLight),
                      const SizedBox(height: 16),
                      Text("Failed to load settings",
                          style: TextStyle(color: isDark ? kTextMutedDark : kTextMutedLight)),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: kMetosGreen),
                        onPressed: _loadSettings,
                        icon: const Icon(Icons.refresh, color: Colors.white),
                        label: const Text("Retry", style: TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 100),
                  children: [

                    // ── RAIN ─────────────────────────────────────────────
                    _buildSectionLabel("Rain Input", Icons.water_drop),
                    _buildCard(children: [
                      _buildDropdown("Sensor Type", kRainInputTypes, s.rainInputType,
                        (v) => setState(() => s.rainInputType = v),
                        icon: Icons.water_drop_outlined),
                      if (s.rainInputType == 0)
                        _buildDropdown("Rain Gauge Resolution", kRainGaugeRes, s.rainGaugeRes,
                          (v) => setState(() => s.rainGaugeRes = v)),
                      if (s.rainInputType == 1 || s.rainInputType == 2)
                        _buildDropdown("Water Meter Resolution", kWaterMeterRes, s.waterMeterRes,
                          (v) => setState(() => s.waterMeterRes = v)),
                    ]),

                    // ── REED ─────────────────────────────────────────────
                    _buildSectionLabel("Reed Input", Icons.water_outlined),
                    _buildCard(children: [
                      _buildDropdown("Sensor Type", kRainInputTypes, s.reedInputType,
                        (v) => setState(() => s.reedInputType = v),
                        icon: Icons.water_drop_outlined),
                      if (s.reedInputType == 0)
                        _buildDropdown("Rain Gauge Resolution", kRainGaugeRes, s.reedRainGaugeRes,
                          (v) => setState(() => s.reedRainGaugeRes = v)),
                      if (s.reedInputType == 1 || s.reedInputType == 2)
                        _buildDropdown("Water Meter Resolution", kWaterMeterRes, s.reedWaterMeterRes,
                          (v) => setState(() => s.reedWaterMeterRes = v)),
                    ]),

                    // ── SENS-1 ────────────────────────────────────────────
                    _buildSectionLabel("SENS-1 Input", Icons.sensors),
                    _buildCard(children: [
                      _buildDropdown("Sensor Type", kSensInputTypes, s.sens1Type,
                        (v) => setState(() => s.sens1Type = v)),
                      ..._buildAnalogFields(s.sens1Type, _s1ScaleCtrl, _s1OffsetCtrl, "SENS-1"),
                    ]),

                    // ── SENS-2 ────────────────────────────────────────────
                    _buildSectionLabel("SENS-2 Input", Icons.sensors),
                    _buildCard(children: [
                      _buildDropdown("Sensor Type", kSensInputTypes, s.sens2Type,
                        (v) => setState(() => s.sens2Type = v)),
                      ..._buildAnalogFields(s.sens2Type, _s2ScaleCtrl, _s2OffsetCtrl, "SENS-2"),
                    ]),

                    // ── SENS-3 ────────────────────────────────────────────
                    _buildSectionLabel("SENS-3 Input", Icons.sensors),
                    _buildCard(children: [
                      _buildDropdown("Sensor Type", kSensInputTypes, s.sens3Type,
                        (v) => setState(() => s.sens3Type = v)),
                      ..._buildAnalogFields(s.sens3Type, _s3ScaleCtrl, _s3OffsetCtrl, "SENS-3"),
                    ]),

                    // ── SENS-4 ────────────────────────────────────────────
                    _buildSectionLabel("SENS-4 Input", Icons.sensors),
                    _buildCard(children: [
                      _buildDropdown("Sensor Type", kSensInputTypes, s.sens4Type,
                        (v) => setState(() => s.sens4Type = v)),
                      ..._buildAnalogFields(s.sens4Type, _s4ScaleCtrl, _s4OffsetCtrl, "SENS-4"),
                    ]),

                    // ── USWS ──────────────────────────────────────────────
                    _buildSectionLabel("USWS (Wind Speed Sensor)", Icons.air),
                    _buildCard(children: [
                      _buildDropdown("Protocol", kUswsTypes, s.uswsType,
                        (v) => setState(() => s.uswsType = v),
                        icon: Icons.settings_input_antenna),
                    ]),

                    // ── TEMP ──────────────────────────────────────────────
                    _buildSectionLabel("Temperature Inputs", Icons.thermostat),
                    _buildCard(children: [
                      _buildDropdown("TEMP-1 Sensor Type", kTempTypes, s.temp1Type,
                        (v) => setState(() => s.temp1Type = v),
                        icon: Icons.thermostat_outlined),
                      _buildDropdown("TEMP-2 Sensor Type", kTempTypes, s.temp2Type,
                        (v) => setState(() => s.temp2Type = v),
                        icon: Icons.thermostat_outlined),
                    ]),

                    // ── Soil Media ────────────────────────────────────────
                    _buildSectionLabel("Soil Media", Icons.grass),
                    _buildCard(children: [
                      _buildDropdown("Soil Media Type", kSoilMediaTypes, s.soilMediaType,
                        (v) => setState(() => s.soilMediaType = v),
                        icon: Icons.grass),
                    ]),

                    // ── Features ──────────────────────────────────────────
                    _buildSectionLabel("Features", Icons.tune),
                    _buildCard(children: [
                      _buildSwitch(
                        "Frost Monitoring",
                        "Monitor frost using TEMP-1 and TEMP-2",
                        s.frostMonitoring,
                        (v) => setState(() => s.frostMonitoring = v),
                      ),
                      _buildSwitch(
                        "Watermark",
                        "Enable Watermark soil moisture sensors",
                        s.waterMark,
                        (v) => setState(() => s.waterMark = v),
                      ),
                    ]),
                  ],
                ),
      floatingActionButton: FloatingActionButton.extended(
              onPressed: (_isLoading || _isSaving) ? null : _saveSettings,
              backgroundColor: _isSaving ? Colors.grey : kMetosGreen,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save, color: Colors.white),
              label: Text(
                _isSaving ? "SAVING..." : "SAVE",
                style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.5,
                ),
              ),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}