import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';
import '../../app/theme.dart';

class LteConfigScreen extends StatefulWidget {
  final StationRepository station;
  final ModuleType  moduleType;

  const LteConfigScreen({
    super.key,
    required this.station,
    required this.moduleType,
  });

  @override
  State<LteConfigScreen> createState() => _LteConfigScreenState();
}

class _LteConfigScreenState extends State<LteConfigScreen> {
  LteConfig? _config;
  bool       _isLoading = true;
  bool       _isSaving  = false;
  final _formKey = GlobalKey<FormState>();

  // Show LTE-only fields (RAT, SIM, APN, Antenna, Registration Timeout)
  bool get _isLte  => widget.moduleType == ModuleType.lteIot;

  // Show WiFi-only fields (SSID, Password)
  bool get _isWifi => widget.moduleType == ModuleType.wifi;

  late TextEditingController _customRemoteAddressCtrl;
  late TextEditingController _customRemotePortCtrl;
  late TextEditingController _tcpPayloadLimitCtrl;
  late TextEditingController _apnNameCtrl;
  late TextEditingController _apnLoginCtrl;
  late TextEditingController _apnPasswordCtrl;
  late TextEditingController _registrationTimeoutCtrl;
  late TextEditingController _wifiSsidCtrl;
  late TextEditingController _wifiPasswordCtrl;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  @override
  void dispose() {
    if (_config != null) _disposeControllers();
    super.dispose();
  }

  // The controllers only exist after the first successful load.
  void _disposeControllers() {
    _customRemoteAddressCtrl.dispose();
    _customRemotePortCtrl.dispose();
    _tcpPayloadLimitCtrl.dispose();
    _apnNameCtrl.dispose();
    _apnLoginCtrl.dispose();
    _apnPasswordCtrl.dispose();
    _registrationTimeoutCtrl.dispose();
    _wifiSsidCtrl.dispose();
    _wifiPasswordCtrl.dispose();
  }

  void _initControllers(LteConfig config) {
    _customRemoteAddressCtrl    = TextEditingController(text: config.customRemoteAddress);
    _customRemotePortCtrl       = TextEditingController(text: config.customRemotePort.toString());
    _tcpPayloadLimitCtrl        = TextEditingController(text: config.customTcpPayloadLimit.toString());
    _apnNameCtrl                = TextEditingController(text: config.apnName);
    _apnLoginCtrl               = TextEditingController(text: config.login);
    _apnPasswordCtrl            = TextEditingController(text: config.password);
    _registrationTimeoutCtrl    = TextEditingController(text: config.registrationTimeout.toString());
    _wifiSsidCtrl               = TextEditingController(text: config.wifiSsid);
    _wifiPasswordCtrl           = TextEditingController(text: config.wifiPassword);
  }

  Future<void> _loadConfig() async {
    setState(() => _isLoading = true);
    try {
      final config = await widget.station.getConfig();
      if (_config != null) _disposeControllers(); // reload after save/reset
      _initControllers(config);
      if (mounted) setState(() => _config = config);
    } catch (e) {
      showStatus("Error: $e", success: false);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveConfig() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    _config!.customRemoteAddress   = _customRemoteAddressCtrl.text.trim();
    _config!.customRemotePort      = int.tryParse(_customRemotePortCtrl.text) ?? 0;
    _config!.customTcpPayloadLimit = int.tryParse(_tcpPayloadLimitCtrl.text) ?? 4200;
    _config!.apnName               = _apnNameCtrl.text.trim();
    _config!.login                 = _apnLoginCtrl.text.trim();
    _config!.password              = _apnPasswordCtrl.text;
    _config!.registrationTimeout   = int.tryParse(_registrationTimeoutCtrl.text) ?? 240;
    _config!.wifiSsid              = _wifiSsidCtrl.text.trim();
    _config!.wifiPassword          = _wifiPasswordCtrl.text;

    setState(() => _isSaving = true);
    try {
      await widget.station.setConfig(_config!);
      showStatus("Configuration saved", success: true);
      await Future.delayed(const Duration(milliseconds: 800));
      await _loadConfig(); // read back what the station stored
    } catch (e) {
      showStatus("Error: $e", success: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _resetConfig() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Reset Configuration",
            style: TextStyle(color: Colors.red)),
        content: const Text(
            "This will reset all settings to factory defaults. Are you sure?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel",
                style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Reset",
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _isLoading = true);
    try {
      await widget.station.resetConfig();
      await _loadConfig();
      showStatus("Configuration reset to defaults", success: true);
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      showStatus("Reset failed: $e", success: false);
    }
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

  Widget _buildDropdown<T>({
    required String label,
    required T value,
    required List<T> items,
    required String Function(T) itemLabel,
    required void Function(T?) onChanged,
    IconData icon = Icons.settings,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: DropdownButtonFormField<T>(
        // initialValue + key: the field follows a changed value (e.g. after reload)
        key: ValueKey(value),
        initialValue: value,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: green, size: 18),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: green),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        items: items
            .map((item) => DropdownMenuItem<T>(
                  value: item,
                  child: Text(itemLabel(item),
                      style: const TextStyle(fontSize: 13)),
                ))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildTextField({
    required String label,
    required TextEditingController controller,
    IconData icon = Icons.edit,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    String? hint,
    int? maxLength,
    List<TextInputFormatter>? inputFormatters,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: TextFormField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        maxLength: maxLength,
        inputFormatters: inputFormatters,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, color: green, size: 18),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10)),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: green),
          ),
          counterText: "",
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
      ),
    );
  }

  Widget _buildSwitch({
    required String label,
    required String subtitle,
    required bool value,
    required void Function(bool) onChanged,
    IconData icon = Icons.toggle_on,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;
    return SwitchListTile(
      title: Text(label,
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isDark ? kTextPrimaryDark : kTextPrimaryLight)),
      subtitle: Text(subtitle,
          style: TextStyle(
              fontSize: 11,
              color: isDark ? kTextMutedDark : kTextMutedLight)),
      secondary: Icon(icon, color: green, size: 20),
      value: value,
      activeThumbColor: green,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;

    return Scaffold(
      appBar: AppBar(
        title: Image.asset(
          kLogoAsset,
          height: 28,
        ),
        iconTheme: IconThemeData(
            color: isDark ? kMetosGreenDark : Colors.white),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh,
                color: isDark ? kMetosGreenDark : Colors.white),
            tooltip: "Reload",
            onPressed: _isLoading ? null : _loadConfig,
          ),
          IconButton(
            icon: Icon(Icons.restore,
                color: isDark ? kMetosGreenDark : Colors.white),
            tooltip: "Reset to defaults",
            onPressed: _isLoading || _isSaving ? null : _resetConfig,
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
          ? Center(
              child: CircularProgressIndicator(color: green))
          : _config == null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.error_outline,
                          size: 64,
                          color: isDark
                              ? kTextMutedDark
                              : kInactiveLight),
                      const SizedBox(height: 16),
                      Text(
                        "Failed to load configuration",
                        style: TextStyle(
                            color: isDark
                                ? kTextMutedDark
                                : kTextMutedLight),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: kMetosGreen),
                        onPressed: _loadConfig,
                        icon: const Icon(Icons.refresh,
                            color: Colors.white),
                        label: const Text("Retry",
                            style:
                                TextStyle(color: Colors.white)),
                      ),
                    ],
                  ),
                )
              : Form(
                  key: _formKey,
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 100),
                    children: [
                      // ── Connectivity ──────────────────────────
                      _buildSectionLabel(
                          "Connectivity",
                          _isLte ? Icons.cell_tower : Icons.wifi),
                      _buildCard(children: [

                        // Protocol — both LTE and WiFi
                        _buildDropdown<LteProtocol>(
                          label: "Transfer Protocol",
                          icon: Icons.swap_horiz,
                          value: _config!.dataTransferProtocol,
                          items: LteProtocol.values,
                          itemLabel: (e) => e.label,
                          onChanged: (v) => setState(
                              () => _config!.dataTransferProtocol = v!),
                        ),

                        // Failover — both LTE and WiFi
                        _buildSwitch(
                          label: "Failover Connection",
                          subtitle:
                              "Fallback to default server if custom fails",
                          icon: Icons.alt_route,
                          value: _config!.failoverConnection,
                          onChanged: (v) => setState(
                              () => _config!.failoverConnection = v),
                        ),

                        // LTE-only fields
                        if (_isLte) ...[
                          _buildDropdown<LteRat>(
                            label: "Radio Access Technology",
                            icon: Icons.signal_cellular_alt,
                            value: _config!.rat,
                            items: LteRat.values,
                            itemLabel: (e) => e.label,
                            onChanged: (v) =>
                                setState(() => _config!.rat = v!),
                          ),
                          _buildDropdown<LteSim>(
                            label: "SIM Selection",
                            icon: Icons.sim_card,
                            value: _config!.simSelection,
                            items: LteSim.values,
                            itemLabel: (e) => e.label,
                            onChanged: (v) => setState(
                                () => _config!.simSelection = v!),
                          ),
                          _buildDropdown<LteAntenna>(
                            label: "Antenna",
                            icon: Icons.settings_input_antenna,
                            value: _config!.antennaSelection,
                            items: LteAntenna.values,
                            itemLabel: (e) => e.label,
                            onChanged: (v) => setState(
                                () => _config!.antennaSelection = v!),
                          ),
                        ],
                      ]),

                      // ── Custom Server — both LTE and WiFi ─────
                      _buildSectionLabel("Custom Server", Icons.dns),
                      _buildDefaultServerInfo(),
                      _buildCard(children: [
                        _buildTextField(
                          label: "Custom Remote Address",
                          hint: "upload.fieldclimate.com",
                          icon: Icons.cloud,
                          controller: _customRemoteAddressCtrl,
                          maxLength: 63,
                        ),
                        _buildTextField(
                          label: "Custom Remote Port",
                          icon: Icons.electrical_services,
                          controller: _customRemotePortCtrl,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly
                          ],
                        ),

                        // TCP payload limit — LTE only
                        if (_isLte)
                          _buildTextField(
                            label: "TCP Payload Limit (bytes)",
                            icon: Icons.data_usage,
                            controller: _tcpPayloadLimitCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            hint: "1000–4200",
                          ),
                      ]),

                      // ── LTE-only: APN settings ─────────────────
                      if (_isLte) ...[
                        _buildSectionLabel("APN Settings", Icons.settings_cell),
                        _buildCard(children: [
                          _buildTextField(
                            label: "APN Name",
                            icon: Icons.dns,
                            controller: _apnNameCtrl,
                            maxLength: 63,
                          ),
                          _buildTextField(
                            label: "APN Login",
                            icon: Icons.person_outline,
                            controller: _apnLoginCtrl,
                            maxLength: 24,
                          ),
                          _buildTextField(
                            label: "APN Password",
                            icon: Icons.lock_outline,
                            controller: _apnPasswordCtrl,
                            obscureText: true,
                            maxLength: 24,
                          ),
                          _buildTextField(
                            label: "Registration Timeout (sec)",
                            icon: Icons.timer_outlined,
                            controller: _registrationTimeoutCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            hint: "240",
                          ),
                        ]),
                      ],

                      // ── WiFi settings — WiFi only ──────────────
                      if (_isWifi) ...[
                        _buildSectionLabel("WiFi", Icons.wifi),
                        _buildCard(children: [
                          _buildTextField(
                            label: "WiFi SSID",
                            icon: Icons.wifi,
                            controller: _wifiSsidCtrl,
                            maxLength: 32,
                          ),
                          _buildTextField(
                            label: "WiFi Password",
                            icon: Icons.lock_outline,
                            controller: _wifiPasswordCtrl,
                            obscureText: true,
                            maxLength: 64,
                          ),
                        ]),
                      ],
                    ],
                  ),
                ),
      floatingActionButton: _config == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _isSaving ? null : _saveConfig,
              backgroundColor: _isSaving ? Colors.grey : kMetosGreen,
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save, color: Colors.white),
              label: Text(
                _isSaving ? "SAVING..." : "SAVE",
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
            ),
      floatingActionButtonLocation:
          FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildDefaultServerInfo() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green  = isDark ? kMetosGreenDark : kMetosGreen;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: green.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: green.withValues(alpha: 0.2), width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "DEFAULT SERVER",
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: green.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                Icon(Icons.cloud_outlined, size: 13, color: green),
                const SizedBox(width: 6),
                Text(
                  "upload.fieldclimate.com",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? kTextPrimaryDark : kTextPrimaryLight,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 3),
            Row(
              children: [
                Icon(Icons.electrical_services, size: 13, color: green),
                const SizedBox(width: 6),
                Text(
                  "Port 44441",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? kTextPrimaryDark : kTextPrimaryLight,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}