// FR-02 Connect to a device; hub for all device functions.
//
// Layout: canvas boards "Connecting" and "Device · Connected". While the link
// is being set up the screen shows the steps and why several attempts are
// normal; once ready it leads with the sensor test, then Diagnose and
// Configure.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/storage/local_store.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';
import '../config/lte_config_screen.dart';
import '../sensors/sensor_list_screen.dart';
import '../sensors/sensor_settings_screen.dart';
import '../sensors/sensor_test_screen.dart';
import '../signal/signal_analyzer_screen.dart';
import '../sys_info/sys_info_screen.dart';

class StationScreen extends StatefulWidget {
  final StationRepository station;
  const StationScreen({super.key, required this.station});

  @override
  State<StationScreen> createState() => _StationScreenState();
}

class _StationScreenState extends State<StationScreen> {
  /// The app keeps trying for this long (BleStationRepository.connect).
  static const _connectDeadline = Duration(seconds: 45);

  StationRepository get _s => widget.station;

  late LinkState _link = _s.currentLinkState;
  StreamSubscription<LinkState>? _linkSub;
  Timer? _rssiTimer;
  Timer? _elapsedTimer;
  int? _rssi;
  ModuleType _module = ModuleType.unknown;
  bool _moduleLoading = false;
  bool _moduleFailed = false;
  String? _customName;
  bool _childOpen = false;
  Duration _waited = Duration.zero;

  @override
  void initState() {
    super.initState();
    _linkSub = _s.linkState.listen(_onLink);
    _loadName();
    _connect();
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _rssiTimer?.cancel();
    _elapsedTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadName() async {
    final n = await DeviceNames.getName(_s.id);
    if (mounted) setState(() => _customName = n);
  }

  String get _name =>
      (_customName != null && _customName!.isNotEmpty) ? _customName! : _s.advertisedName;

  void _onLink(LinkState l) {
    if (!mounted) return;
    setState(() => _link = l);
    if (l.isReady) {
      _startRssi();
      _loadModule();
    } else {
      _rssiTimer?.cancel();
      _rssi = null;
    }
  }

  Future<void> _connect() async {
    // A ticking clock while waiting for the device's advertising.
    _elapsedTimer?.cancel();
    final started = DateTime.now();
    setState(() => _waited = Duration.zero);
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_link.isBusy) return;
      setState(() => _waited = DateTime.now().difference(started));
    });
    try {
      await _s.connect();
    } catch (e) {
      // The failed state carries the message.
    } finally {
      _elapsedTimer?.cancel();
    }
  }

  /// The configuration screen depends on the module type, so the app keeps
  /// asking until GET_MODULE_INFO has really been answered. Each call already
  /// retries twice on the protocol level; here up to 4 more rounds follow with
  /// growing pauses. If all fail, the user sees it and can retry with one tap.
  Future<void> _loadModule() async {
    if (_moduleLoading || _module != ModuleType.unknown) return;
    setState(() {
      _moduleLoading = true;
      _moduleFailed = false;
    });
    const pauses = [Duration.zero, Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 3)];
    for (final pause in pauses) {
      await Future<void>.delayed(pause);
      if (!mounted || !_link.isReady) break;
      try {
        final m = await _s.getModuleInfo();
        if (m != ModuleType.unknown) {
          if (mounted) {
            setState(() {
              _module = m;
              _moduleLoading = false;
            });
          }
          return;
        }
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _moduleLoading = false;
      _moduleFailed = _link.isReady;
    });
  }

  void _startRssi() {
    _rssiTimer?.cancel();
    Future<void> poll() async {
      if (!_link.isReady || _childOpen) return;
      try {
        final r = await _s.readRssi();
        if (mounted) setState(() => _rssi = r);
      } catch (_) {}
    }

    poll();
    _rssiTimer = Timer.periodic(const Duration(seconds: 3), (_) => poll());
  }

  Future<void> _open(Widget screen) async {
    if (!_link.isReady) return;
    _childOpen = true;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    _childOpen = false;
    _loadName(); // renamed in Device info?
  }

  Future<void> _reboot() async {
    final ok = await confirm(context,
        title: 'Restart device?',
        message: 'The device restarts and the Bluetooth connection is closed. '
            'Measurements continue after the restart.',
        action: 'Restart');
    if (!ok) return;
    try {
      await _s.reboot();
      showStatus('Restart command sent');
    } catch (e) {
      showStatus('Restart failed: $e', success: false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Scaffold(
      appBar: McTopBar(
        leading: BackPill('Devices', onPressed: () => Navigator.of(context).maybePop()),
        center: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(_name, maxLines: 1, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.text)),
        ),
        trailing: [
          if (_s.isSimulated) const DemoTag(),
          if (_link.isReady && _rssi != null) _rssiChip(_rssi!),
        ],
      ),
      body: switch (_link.phase) {
        LinkPhase.ready => _readyView(),
        LinkPhase.connecting || LinkPhase.preparing => _connectingView(),
        LinkPhase.failed => _problemView(failed: true),
        LinkPhase.disconnected => _problemView(failed: false),
      },
    );
  }

  Widget _rssiChip(int rssi) {
    final c = context.mc;
    final weak = rssi < kWeakRssi;
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: weak ? c.warmTint : c.brandSubtle,
        borderRadius: BorderRadius.circular(McRadius.control),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        SignalBars(rssi: rssi, size: 16),
        const SizedBox(width: 6),
        Text('$rssi',
            style: kTabular.copyWith(
                fontSize: 13, fontWeight: FontWeight.w700, color: weak ? c.warmInk : c.brandInk)),
      ]),
    );
  }

  // ── Connecting ────────────────────────────────────────────────────────────

  Widget _connectingView() {
    final c = context.mc;
    final preparing = _link.phase == LinkPhase.preparing;
    final progress = (_waited.inMilliseconds / _connectDeadline.inMilliseconds).clamp(0.0, 1.0);
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      McCard(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 18),
        child: Column(children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: c.brandTint, shape: BoxShape.circle),
            child: Icon(Icons.bluetooth_searching, color: c.brand, size: 32),
          ),
          const SizedBox(height: 14),
          Text('Connecting…', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: c.text)),
          const SizedBox(height: 6),
          Text('attempt ${_link.attempt < 1 ? 1 : _link.attempt} · ${_waited.inSeconds} s',
              style: kTabular.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: c.text2)),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(value: progress, minHeight: 6),
          ),
          const SizedBox(height: 8),
          Text('The app keeps trying for up to ${_connectDeadline.inSeconds} s',
              style: TextStyle(fontSize: 12.5, color: c.textMuted)),
        ]),
      ),
      const SizedBox(height: 12),
      ListBox(children: [
        _step('Device found', done: true, meta: _s.isSimulated ? null : 'advertising'),
        _step('Waiting for the device to answer', done: preparing, active: !preparing),
        _step('Preparing the link', done: false, active: preparing),
        _step('Ready', done: false),
      ]),
      const SizedBox(height: 12),
      const StateCard(
        tone: Tone.neutral,
        icon: Icons.info_outline,
        title: 'To save energy',
        message: 'the device listens only about every 10 s. Two to four attempts are normal.',
      ),
      const SizedBox(height: 20),
      OutlinedButton(
        onPressed: () async {
          await _s.disconnect();
          if (mounted) Navigator.of(context).maybePop();
        },
        child: const Text('Cancel'),
      ),
    ]);
  }

  Widget _step(String text, {required bool done, bool active = false, String? meta}) {
    final c = context.mc;
    Widget marker;
    if (done) {
      marker = Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle),
        child: const Icon(Icons.check, size: 16, color: Colors.white),
      );
    } else if (active) {
      marker = SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: c.brand));
    } else {
      marker = Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.borderStrong, width: 2)),
      );
    }
    return Container(
      color: active ? c.brandSubtle : null,
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(children: [
        marker,
        const SizedBox(width: 12),
        Expanded(
          child: Text(text,
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                  color: active ? c.brandInk : (done ? c.text : c.textMuted))),
        ),
        if (meta != null) Text(meta, style: TextStyle(fontSize: 12.5, color: c.textMuted)),
      ]),
    );
  }

  // ── Failed / closed ───────────────────────────────────────────────────────

  Widget _problemView({required bool failed}) {
    final msg = _link.message;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      if (failed)
        StateCard(
          tone: Tone.error,
          icon: Icons.highlight_off,
          title: 'Could not connect.',
          message: msg ?? 'The device did not answer.',
          actionLabel: 'Try again',
          onAction: _connect,
        )
      else
        StateCard(
          tone: Tone.neutral,
          icon: Icons.schedule,
          title: 'Disconnected.',
          message: msg ?? 'The connection is closed.',
          actionLabel: 'Connect',
          onAction: _connect,
        ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          'Stay within about 10 m of the device. It advertises about every 10 s, '
          'so finding it can take a few attempts.',
          style: TextStyle(fontSize: 12.5, height: 1.45, color: context.mc.textMuted),
        ),
      ),
    ]);
  }

  // ── Ready ─────────────────────────────────────────────────────────────────

  Widget _readyView() {
    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      _hero(),
      const SizedBox(height: 12),
      MainCta(
        label: 'Run sensor test',
        subtitle: 'Measures every input · up to 1 min',
        icon: Icons.monitor_heart_outlined,
        trailingArrow: true,
        onPressed: () => _open(SensorTestScreen(station: _s)),
      ),
      const SizedBox(height: 4),
      const SectionLabel('Diagnose'),
      const SizedBox(height: 6),
      ListBox(children: [
        NavRow(
          icon: Icons.format_list_bulleted,
          title: 'Sensors',
          subtitle: 'Logged sensors and the sensor map',
          onTap: () => _open(SensorListScreen(station: _s)),
        ),
        NavRow(
          icon: Icons.wifi_tethering,
          tone: Tone.water,
          title: 'Signal analyzer',
          subtitle: 'Live signal and distance',
          onTap: () => _open(SignalAnalyzerScreen.connected(station: _s, deviceName: _name)),
        ),
        NavRow(
          icon: Icons.info_outline,
          tone: Tone.neutral,
          title: 'Device info',
          subtitle: 'Serial, firmware, name on this phone',
          onTap: () => _open(SysInfoScreen(station: _s, moduleType: _module)),
        ),
      ]),
      const SizedBox(height: 4),
      const SectionLabel('Configure'),
      const SizedBox(height: 6),
      ListBox(children: [
        NavRow(
          icon: Icons.tune,
          title: 'Sensor settings',
          subtitle: 'Inputs, rain gauge, soil media',
          onTap: () => _open(SensorSettingsScreen(station: _s)),
        ),
        _networkRow(),
        NavRow(
          icon: Icons.restart_alt,
          tone: Tone.warm,
          title: 'Restart device',
          subtitle: 'Closes the connection',
          chevron: false,
          onTap: _reboot,
        ),
      ]),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text('The device closes an idle connection after 2 minutes to save energy.',
            style: TextStyle(fontSize: 12.5, height: 1.45, color: context.mc.textMuted)),
      ),
    ]);
  }

  Widget _networkRow() {
    if (_module.hasConfig) {
      return NavRow(
        icon: _module.icon,
        tone: Tone.water,
        title: 'Network',
        subtitle: _module == ModuleType.wifi ? 'WiFi network and server' : 'APN, radio and server',
        onTap: () => _open(LteConfigScreen(station: _s, moduleType: _module)),
      );
    }
    if (_moduleFailed) {
      return NavRow(
        icon: Icons.refresh,
        tone: Tone.warm,
        title: 'Network',
        subtitle: 'Module type not received · tap to ask again',
        onTap: _loadModule,
      );
    }
    return NavRow(
      icon: Icons.hourglass_empty,
      tone: Tone.neutral,
      title: 'Network',
      subtitle: _moduleLoading ? 'Identifying the module…' : 'No network module',
    );
  }

  Widget _hero() {
    final c = context.mc;
    final info = _s.linkInfo;
    final connect = info.connectTime == null
        ? null
        : 'Connected in ${(info.connectTime!.inMilliseconds / 1000).toStringAsFixed(1)} s · '
            '${info.connectAttempts} ${info.connectAttempts == 1 ? 'try' : 'tries'}';
    return McCard(
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c.deep, c.deepEnd]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: const Color(0xFF5CCFA8), shape: BoxShape.circle)), // mint dot, visible on the deep card
          const SizedBox(width: 8),
          Text('Connected · ready', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.onDeep)),
        ]),
        const SizedBox(height: 10),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(_s.advertisedName,
              maxLines: 1, style: kTabular.copyWith(fontSize: 15, fontWeight: FontWeight.w700, color: c.onDeep)),
        ),
        if (_s.isSimulated)
          Text('Simulated METOS 5', style: TextStyle(fontSize: 13, color: c.onDeepMuted)),
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [
          if (_moduleLoading)
            const Pill('Module…', onDeep: true)
          else if (_module != ModuleType.unknown)
            Pill(_module.uiLabel, onDeep: true),
          if (info.mtu != null) Pill('MTU ${info.mtu}', onDeep: true),
          if (connect != null) Pill(connect, onDeep: true),
        ]),
      ]),
    );
  }
}
