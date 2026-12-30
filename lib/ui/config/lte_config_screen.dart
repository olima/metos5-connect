// FR-05 Network settings (GET/SET_CONFIG) of the LTE-IoT or WiFi module.
//
// Layout: canvas board "Network · WiFi". The WiFi network has a Security
// choice: "With password" (8–63 characters, checked here before saving) or
// "Open" (sends an empty password; the firmware joins without one). A device
// that reports an empty password opens as Open.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';

enum _Server { metos, custom }

class LteConfigScreen extends StatefulWidget {
  final StationRepository station;
  final ModuleType moduleType;

  const LteConfigScreen({super.key, required this.station, required this.moduleType});

  @override
  State<LteConfigScreen> createState() => _LteConfigScreenState();
}

class _LteConfigScreenState extends State<LteConfigScreen> {
  LteConfig? _config;
  LteConfig? _loaded;
  bool _loadedOpen = false;
  String? _error;
  bool _isLoading = true;
  bool _isSaving = false;
  final _formKey = GlobalKey<FormState>();

  bool get _isLte => widget.moduleType == ModuleType.lteIot;
  bool get _isWifi => widget.moduleType == ModuleType.wifi;

  // Editable state
  _Server _server = _Server.metos;
  bool _open = false; // WiFi without password
  bool _showPassword = false;

  final _address = TextEditingController();
  final _port = TextEditingController();
  final _payload = TextEditingController();
  final _apn = TextEditingController();
  final _apnLogin = TextEditingController();
  final _apnPassword = TextEditingController();
  final _regTimeout = TextEditingController();
  final _ssid = TextEditingController();
  final _wifiPassword = TextEditingController();

  List<TextEditingController> get _ctrls =>
      [_address, _port, _payload, _apn, _apnLogin, _apnPassword, _regTimeout, _ssid, _wifiPassword];

  @override
  void initState() {
    super.initState();
    for (final c in _ctrls) {
      c.addListener(_refresh);
    }
    _loadConfig();
  }

  @override
  void dispose() {
    for (final c in _ctrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _loadConfig() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final cfg = await widget.station.getConfig();
      _address.text = cfg.customRemoteAddress;
      _port.text = cfg.customRemotePort == 0 ? '' : '${cfg.customRemotePort}';
      _payload.text = '${cfg.customTcpPayloadLimit}';
      _apn.text = cfg.apnName;
      _apnLogin.text = cfg.login;
      _apnPassword.text = cfg.password;
      _regTimeout.text = '${cfg.registrationTimeout}';
      _ssid.text = cfg.wifiSsid;
      _wifiPassword.text = cfg.wifiPassword;
      if (mounted) {
        setState(() {
          _config = cfg;
          _loaded = cfg.copy();
          _server = cfg.customRemoteAddress.isEmpty ? _Server.metos : _Server.custom;
          _open = cfg.wifiPassword.isEmpty;
          _loadedOpen = _open;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// The configuration as it would be saved now.
  LteConfig? _edited() {
    final base = _config;
    if (base == null) return null;
    final c = base.copy();
    final custom = _server == _Server.custom;
    c.customRemoteAddress = custom ? _address.text.trim() : '';
    c.customRemotePort = custom ? (int.tryParse(_port.text) ?? 0) : 0;
    c.customTcpPayloadLimit = int.tryParse(_payload.text) ?? base.customTcpPayloadLimit;
    if (_isLte) {
      c.apnName = _apn.text.trim();
      c.login = _apnLogin.text.trim();
      c.password = _apnPassword.text;
      c.registrationTimeout = int.tryParse(_regTimeout.text) ?? base.registrationTimeout;
    }
    if (_isWifi) {
      c.wifiSsid = _ssid.text.trim();
      c.wifiPassword = _open ? '' : _wifiPassword.text;
    }
    return c;
  }

  List<String> _changes() {
    final e = _edited(), l = _loaded;
    if (e == null || l == null) return const [];
    return [
      if (e.wifiSsid != l.wifiSsid) 'network name',
      if (_open != _loadedOpen) 'security',
      if (!_open && e.wifiPassword != l.wifiPassword) 'password',
      if (e.apnName != l.apnName || e.login != l.login || e.password != l.password) 'APN',
      if (e.rat != l.rat) 'radio',
      if (e.simSelection != l.simSelection) 'SIM',
      if (e.antennaSelection != l.antennaSelection) 'antenna',
      if (e.registrationTimeout != l.registrationTimeout) 'registration time',
      if (e.customRemoteAddress != l.customRemoteAddress || e.customRemotePort != l.customRemotePort) 'server',
      if (e.failoverConnection != l.failoverConnection) 'fallback',
      if (e.dataTransferProtocol != l.dataTransferProtocol) 'protocol',
      if (e.customTcpPayloadLimit != l.customTcpPayloadLimit) 'payload limit',
    ];
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      showStatus('Check the marked fields', success: false);
      return;
    }
    final cfg = _edited();
    if (cfg == null) return;
    setState(() => _isSaving = true);
    try {
      await widget.station.setConfig(cfg);
      showStatus('Network settings saved');
      await Future.delayed(const Duration(milliseconds: 800));
      await _loadConfig(); // read back what the device stored
    } catch (e) {
      showStatus('Not saved: $e', success: false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // ── Validation ────────────────────────────────────────────────────────────

  String? _maxLen(String? v, int max) => (v ?? '').length > max ? 'Up to $max characters' : null;

  String? _validateSsid(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Enter the network name';
    return _maxLen(t, 32);
  }

  // WPA2/WPA3 personal: 8–63 characters, or 64 hexadecimal digits.
  String? _validateWifiPassword(String? v) {
    if (_open) return null;
    final t = v ?? '';
    if (t.length == 64 && RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(t)) return null;
    if (t.length < 8) return 'At least 8 characters, or choose Open';
    if (t.length > 63) return 'Up to 63 characters';
    return null;
  }

  String? _validateAddress(String? v) {
    if (_server != _Server.custom) return null;
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Enter the server address';
    return _maxLen(t, 63);
  }

  String? _validatePort(String? v) {
    if (_server != _Server.custom) return null;
    final p = int.tryParse(v ?? '');
    if (p == null || p < 1 || p > 65535) return '1 to 65535';
    return null;
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final cfg = _config;
    final changes = _changes();
    return Scaffold(
      appBar: McTopBar(
        leading: const BackPill('Device'),
        title: 'Network',
        trailing: [
          if (widget.station.isSimulated) const DemoTag(),
          BarIconButton(
            icon: Icons.refresh,
            tooltip: 'Read again from the device',
            onPressed: _isLoading || _isSaving ? null : _loadConfig,
          ),
        ],
      ),
      bottomNavigationBar: cfg == null
          ? null
          : SaveDock(
              title: changes.isEmpty
                  ? 'No changes'
                  : '${changes.length} change${changes.length == 1 ? '' : 's'} · ${changes.take(2).join(', ')}'
                      '${changes.length > 2 ? '…' : ''}',
              subtitle: changes.isEmpty ? 'Read from the device' : 'Used from the next upload on',
              onPressed: changes.isEmpty || _isSaving ? null : _save,
              busy: _isSaving,
            ),
      body: _isLoading && cfg == null
          ? const Center(child: CircularProgressIndicator())
          : cfg == null
              ? ListView(padding: const EdgeInsets.all(16), children: [
                  StateCard(
                    tone: Tone.error,
                    icon: Icons.error_outline,
                    title: 'Network settings not received.',
                    message: _error,
                    actionLabel: 'Retry',
                    onAction: _loadConfig,
                  ),
                ])
              : Form(key: _formKey, child: _form(cfg)),
    );
  }

  Widget _form(LteConfig cfg) {
    final c = context.mc;
    // A plain scroll view, not a lazy ListView: the form validates only the
    // fields that are built.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      McCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.waterTint, borderRadius: BorderRadius.circular(12)),
            child: Icon(widget.moduleType.icon, color: c.waterInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.moduleType.uiLabel,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.text)),
              Text('Read from the device just now', style: TextStyle(fontSize: 13, color: c.textMuted)),
            ]),
          ),
        ]),
      ),
      if (_isWifi) ..._wifiSection(),
      if (_isLte) ..._lteSection(cfg),
      ..._serverSection(cfg),
    ]),
    );
  }

  Widget _box(List<Widget> children) {
    final c = context.mc;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(McRadius.list),
        border: Border.all(color: c.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 12), children[i]],
      ]),
    );
  }

  Widget _label(String text) =>
      Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.mc.text2));

  List<Widget> _wifiSection() {
    final c = context.mc;
    return [
      const SizedBox(height: 4),
      const SectionLabel('WiFi network'),
      const SizedBox(height: 6),
      _box([
        TextFormField(
          controller: _ssid,
          decoration: const InputDecoration(labelText: 'Network name (SSID)'),
          validator: _validateSsid,
          textInputAction: TextInputAction.next,
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _label('Security'),
          const SizedBox(height: 6),
          McSegmented<bool>(
            semanticLabel: 'Security',
            options: const [(false, 'With password'), (true, 'Open')],
            selected: _open,
            onChanged: (v) => setState(() => _open = v),
          ),
        ]),
        if (!_open)
          TextFormField(
            controller: _wifiPassword,
            obscureText: !_showPassword,
            enableSuggestions: false,
            autocorrect: false,
            validator: _validateWifiPassword,
            decoration: InputDecoration(
              labelText: 'Password',
              suffixIcon: IconButton(
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
          ),
        Text(
          _open
              ? 'No password: anyone nearby can join such a network.'
              : '8 to 63 characters, as set on the router.',
          style: TextStyle(fontSize: 12.5, height: 1.45, color: c.textMuted),
        ),
      ]),
    ];
  }

  List<Widget> _lteSection(LteConfig cfg) {
    final l = _loaded ?? cfg;
    return [
      const SizedBox(height: 4),
      const SectionLabel('Mobile network'),
      const SizedBox(height: 6),
      _box([
        TextFormField(
          controller: _apn,
          decoration: const InputDecoration(labelText: 'APN', helperText: 'From the SIM provider, e.g. iot.1nce.net'),
          validator: (v) => _maxLen(v, 63),
        ),
        Row(children: [
          Expanded(
            child: TextFormField(
              controller: _apnLogin,
              decoration: const InputDecoration(labelText: 'APN login'),
              validator: (v) => _maxLen(v, 24),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextFormField(
              controller: _apnPassword,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'APN password'),
              validator: (v) => _maxLen(v, 24),
            ),
          ),
        ]),
      ]),
      const SizedBox(height: 12),
      ListBox(children: [
        SelectRow(
          label: 'Radio',
          value: cfg.rat.label,
          changed: cfg.rat != l.rat,
          onTap: () async {
            final v = await pickOption<LteRat>(context,
                title: 'Radio access technology',
                options: [for (final r in LteRat.values) (r, r.label)],
                selected: cfg.rat);
            if (v != null && mounted) setState(() => cfg.rat = v);
          },
        ),
        _segRow('SIM', [for (final s in LteSim.values) (s, s.label)], cfg.simSelection,
            (v) => setState(() => cfg.simSelection = v)),
        _segRow('Antenna', [for (final a in LteAntenna.values) (a, a.label)], cfg.antennaSelection,
            (v) => setState(() => cfg.antennaSelection = v)),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: TextFormField(
            controller: _regTimeout,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: kTabular,
            decoration: const InputDecoration(labelText: 'Registration timeout', suffixText: 's'),
          ),
        ),
      ]),
    ];
  }

  Widget _segRow<T>(String label, List<(T, String)> options, T value, ValueChanged<T> onChanged) {
    final c = context.mc;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(children: [
        Expanded(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text))),
        SizedBox(
          width: 180,
          child: McSegmented<T>(height: 40, semanticLabel: label, options: options, selected: value, onChanged: onChanged),
        ),
      ]),
    );
  }

  List<Widget> _serverSection(LteConfig cfg) {
    final c = context.mc;
    final custom = _server == _Server.custom;
    return [
      const SizedBox(height: 4),
      const SectionLabel('Server'),
      const SizedBox(height: 6),
      _box([
        McSegmented<_Server>(
          semanticLabel: 'Server',
          options: const [(_Server.metos, 'METOS (default)'), (_Server.custom, 'Custom')],
          selected: _server,
          onChanged: (v) => setState(() => _server = v),
        ),
        Text(
          custom
              ? 'The device sends its data to this server instead of FieldClimate.'
              : 'Data goes to FieldClimate. Choose Custom only for a server of your own.',
          style: TextStyle(fontSize: 13, height: 1.45, color: c.text2),
        ),
        if (custom) ...[
          TextFormField(
            controller: _address,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Server address'),
            validator: _validateAddress,
          ),
          TextFormField(
            controller: _port,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: kTabular,
            decoration: const InputDecoration(labelText: 'Port'),
            validator: _validatePort,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Fall back to METOS',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text)),
            subtitle: Text('If the custom server cannot be reached',
                style: TextStyle(fontSize: 13, color: c.textMuted)),
            value: cfg.failoverConnection,
            onChanged: (v) => setState(() => cfg.failoverConnection = v),
          ),
        ],
        Divider(height: 1, color: c.borderSubtle),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Protocol', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text)),
              Text('How the device sends its data', style: TextStyle(fontSize: 12.5, color: c.textMuted)),
            ]),
          ),
          SizedBox(
            width: 132,
            child: McSegmented<LteProtocol>(
              height: 40,
              semanticLabel: 'Protocol',
              options: [for (final p in LteProtocol.values) (p, p.label)],
              selected: cfg.dataTransferProtocol,
              onChanged: (v) => setState(() => cfg.dataTransferProtocol = v),
            ),
          ),
        ]),
        if (cfg.dataTransferProtocol == LteProtocol.tcp && custom)
          TextFormField(
            controller: _payload,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: kTabular,
            decoration: const InputDecoration(labelText: 'TCP payload limit', suffixText: 'bytes'),
          ),
      ]),
    ];
  }
}
