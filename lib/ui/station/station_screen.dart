// FR-02 Connect to a station; hub for all station functions.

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

  @override
  void initState() {
    super.initState();
    _linkSub = _s.linkState.listen(_onLink);
    DeviceNames.getName(_s.id).then((n) {
      if (mounted) setState(() => _customName = n);
    });
    _connect();
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _rssiTimer?.cancel();
    _elapsedTimer?.cancel();
    super.dispose();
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
    if (l.phase == LinkPhase.disconnected && l.message != null) {
      showStatus(l.message!, success: false);
    }
  }

  Future<void> _connect() async {
    // A ticking clock while waiting for the station's advertising.
    _elapsedTimer?.cancel();
    final started = DateTime.now();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_link.isBusy) return;
      setState(() => _waited = DateTime.now().difference(started));
    });
    try {
      await _s.connect();
    } catch (e) {
      // The failed state carries the message; shown in the header.
    } finally {
      _elapsedTimer?.cancel();
    }
  }

  Duration _waited = Duration.zero;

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
    String? lastError;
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
        lastError = 'unknown module type';
      } catch (e) {
        lastError = '$e';
      }
    }
    if (!mounted) return;
    setState(() {
      _moduleLoading = false;
      _moduleFailed = _link.isReady;
    });
    if (_moduleFailed) showStatus('Module type not received ($lastError). Tap to retry.', success: false);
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
  }

  Future<void> _rename() async {
    final ctrl = TextEditingController(text: _customName ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename station'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 32,
          decoration: InputDecoration(hintText: _s.advertisedName, labelText: 'Name on this phone'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Reset')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    ctrl.dispose();
    if (result == null) return;
    if (result.isEmpty) {
      await DeviceNames.removeName(_s.id);
    } else {
      await DeviceNames.setName(_s.id, result);
    }
    if (mounted) setState(() => _customName = result.isEmpty ? null : result);
  }

  Future<void> _reboot() async {
    final ok = await confirm(context,
        title: 'Restart station',
        message: 'The station restarts and the Bluetooth connection is closed. '
            'Measurements continue after the restart.',
        action: 'Restart',
        danger: true);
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
    final ready = _link.isReady;
    return Scaffold(
      appBar: MetosAppBar(actions: [
        IconButton(tooltip: 'Rename', onPressed: _rename, icon: const Icon(Icons.edit_outlined)),
      ]),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _header(),
          const SectionLabel('Station'),
          _action(Icons.memory, 'Station info', 'Firmware, hardware, scheduler, GNSS', ready,
              () => _open(SysInfoScreen(station: _s))),
          _action(Icons.list_alt, 'Sensor list', 'Configured sensors and their values', ready,
              () => _open(SensorListScreen(station: _s))),
          _action(Icons.speed, 'Sensor test', 'Measure all sensors now', ready,
              () => _open(SensorTestScreen(station: _s))),
          _action(Icons.tune, 'Sensor settings', 'Sensor types, inputs, scaling', ready,
              () => _open(SensorSettingsScreen(station: _s))),
          if (_module.hasConfig)
            _action(_module.icon, _module == ModuleType.wifi ? 'WiFi configuration' : 'LTE configuration',
                _module == ModuleType.wifi ? 'Server, WiFi network' : 'Server, APN, network', ready,
                () => _open(LteConfigScreen(station: _s, moduleType: _module)))
          else if (ready && _moduleLoading)
            _action(Icons.hourglass_empty, 'Network configuration', 'Identifying the module…', false, () {})
          else if (ready && _moduleFailed)
            _action(Icons.refresh, 'Network configuration',
                'Module type not received — tap to ask the station again', true, _loadModule),
          const SectionLabel('Diagnosis'),
          _action(Icons.radar, 'Signal analyzer', 'Signal strength and distance estimate', ready,
              () => _open(SignalAnalyzerScreen.connected(station: _s, deviceName: _name))),
          _action(Icons.restart_alt, 'Restart station', 'Reboot the data logger', ready, _reboot,
              danger: true),
          const SizedBox(height: 16),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _connectButton()),
        ],
      ),
    );
  }

  Widget _header() {
    final info = _s.linkInfo;
    final (statusText, statusColor) = switch (_link.phase) {
      LinkPhase.ready => ('Connected', context.green),
      LinkPhase.connecting => (
          'Waiting for the station… attempt ${_link.attempt} · ${_waited.inSeconds} s',
          kColorWarn
        ),
      LinkPhase.preparing => ('Preparing connection…', kColorWarn),
      LinkPhase.failed => (_link.message ?? 'Connection failed', kColorBad),
      LinkPhase.disconnected => (_link.message ?? 'Disconnected', context.textMuted),
    };

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.green.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_s.isSimulated ? Icons.science_outlined : Icons.sensors,
                    color: context.green, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Name and serial number are never cut; scaled down if needed.
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(_name,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w700, color: context.textPrimary)),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(_s.isSimulated ? 'Demo mode — simulated station' : _s.advertisedName,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(fontSize: 11, color: context.textMuted)),
                  ),
                ]),
              ),
              if (_link.isReady) SignalBars(rssi: _rssi),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              if (_link.isBusy)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: SizedBox(
                      width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2, color: statusColor)),
                )
              else
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: statusColor),
                ),
              Expanded(
                child: Text(statusText,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: statusColor)),
              ),
            ]),
            if (_link.phase == LinkPhase.connecting && _link.attempt > 1)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'The station only advertises about every 10 s to save energy. '
                  'Several attempts are normal; stay within ~10 m.',
                  style: TextStyle(fontSize: 11, color: context.textMuted),
                ),
              ),
            if (_link.isReady) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 6, children: [
                GestureDetector(
                  onTap: _moduleFailed ? _loadModule : null,
                  child: _chip(
                      _moduleLoading ? Icons.hourglass_empty : (_moduleFailed ? Icons.refresh : _module.icon),
                      _moduleLoading ? 'Module…' : (_moduleFailed ? 'Module ? (retry)' : _module.label)),
                ),
                if (_rssi != null) _chip(Icons.network_cell, '$_rssi dBm'),
                if (info.mtu != null) _chip(Icons.straighten, 'MTU ${info.mtu}'),
                if (info.connectTime != null)
                  _chip(Icons.timer_outlined,
                      '${(info.connectTime!.inMilliseconds / 1000).toStringAsFixed(1)} s · '
                      '${info.connectAttempts} ${info.connectAttempts == 1 ? 'attempt' : 'attempts'}'),
              ]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: context.green.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: context.green),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: context.green)),
        ]),
      );

  Widget _action(IconData icon, String title, String subtitle, bool enabled, VoidCallback onTap,
      {bool danger = false}) {
    final color = danger ? kColorBad : context.green;
    return Card(
      child: ListTile(
        enabled: enabled,
        leading: Icon(icon, color: enabled ? color : context.textMuted),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: TextStyle(fontSize: 12, color: context.textMuted)),
        trailing: const Icon(Icons.chevron_right),
        onTap: enabled ? onTap : null,
      ),
    );
  }

  Widget _connectButton() {
    final busy = _link.isBusy;
    final ready = _link.isReady;
    return SizedBox(
      height: 48,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(backgroundColor: ready || busy ? kColorBad : kMetosGreen),
        onPressed: () => ready || busy ? _s.disconnect() : _connect(),
        icon: Icon(ready ? Icons.bluetooth_disabled : busy ? Icons.close : Icons.bluetooth_connected),
        label: Text(ready ? 'DISCONNECT' : busy ? 'CANCEL' : 'CONNECT'),
      ),
    );
  }
}
