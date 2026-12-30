// Device info (GET_SYS_INFO): what the device reports, the name on this
// phone and the connection details. "Copy details for support" puts all of
// it on the clipboard for the client support team.
//
// Layout: canvas board "Device info".

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../data/storage/local_store.dart';
import '../../domain/models/models.dart';
import '../../domain/station_repository.dart';
import '../common/common_widgets.dart';

class SysInfoScreen extends StatefulWidget {
  final StationRepository station;
  final ModuleType moduleType;

  const SysInfoScreen({super.key, required this.station, this.moduleType = ModuleType.unknown});

  @override
  State<SysInfoScreen> createState() => _SysInfoScreenState();
}

class _SysInfoScreenState extends State<SysInfoScreen> {
  StationRepository get _s => widget.station;

  SysInfo? _info;
  String? _error;
  String? _customName;

  @override
  void initState() {
    super.initState();
    _load();
    DeviceNames.getName(_s.id).then((n) {
      if (mounted) setState(() => _customName = n);
    });
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final info = await _s.getSysInfo();
      if (mounted) setState(() => _info = info);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  String get _name => (_customName != null && _customName!.isNotEmpty) ? _customName! : _s.advertisedName;

  Future<void> _rename() async {
    final ctrl = TextEditingController(text: _customName ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Name on this phone'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 32,
          decoration: InputDecoration(hintText: _s.advertisedName),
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

  Future<void> _copy() async {
    final i = _info;
    final l = _s.linkInfo;
    final lines = <String>[
      'METOS 5 device',
      'Name on phone: $_name',
      'Bluetooth name: ${_s.advertisedName}',
      if (i != null) ...[
        'Serial number: ${i.serial}',
        'Firmware: ${i.fwVersion} (${i.fwRevision})',
        'Hardware: ${i.hwVersion}, ID ${i.hwId}',
        if (i.deviceDesc.isNotEmpty) 'Description: ${i.deviceDesc}',
        'Measuring: ${i.measRunning ? 'yes' : 'no'}, intervals ${_interval(i.measInterval)} / '
            '${_interval(i.logInterval)} / ${_interval(i.transmitInterval)}',
        if (i.gnssValid) 'Position: ${_coord(i.latitude)}, ${_coord(i.longitude)}, ${i.altitude} m',
      ],
      if (widget.moduleType != ModuleType.unknown) 'Network module: ${widget.moduleType.label}',
      if (l.connectTime != null)
        'Connection: ${(l.connectTime!.inMilliseconds / 1000).toStringAsFixed(1)} s, '
            '${l.connectAttempts} tries, MTU ${l.mtu ?? '-'}',
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    showStatus('Details copied');
  }

  Future<void> _resetNetwork() async {
    final ok = await confirm(context,
        title: 'Reset network settings?',
        message: 'APN, WiFi network and server go back to the factory values. '
            'The device may not reach the server until they are set again.',
        action: 'Reset',
        danger: true);
    if (!ok) return;
    try {
      await _s.resetConfig();
      showStatus('Network settings reset');
    } catch (e) {
      showStatus('Reset failed: $e', success: false);
    }
  }

  static String _interval(int seconds) {
    if (seconds <= 0) return '–';
    if (seconds % 3600 == 0) return '${seconds ~/ 3600} h';
    if (seconds % 60 == 0) return '${seconds ~/ 60} min';
    return '$seconds s';
  }

  static String _coord(int e7) => (e7 / 1e7).toStringAsFixed(6);

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final i = _info;
    final l = _s.linkInfo;
    return Scaffold(
      appBar: McTopBar(
        leading: const BackPill('Device'),
        title: 'Device info',
        trailing: [if (_s.isSimulated) const DemoTag()],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        McCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(_name,
                        maxLines: 1, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.text)),
                  ),
                  Text('Name saved on this phone only', style: TextStyle(fontSize: 13, color: c.textMuted)),
                ]),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _rename,
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.brand,
                  minimumSize: const Size(44, 40),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(McRadius.control)),
                ),
                child: const Text('Rename'),
              ),
            ]),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _copy,
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copy details for support'),
            ),
          ]),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          StateCard(
            tone: Tone.error,
            icon: Icons.error_outline,
            title: 'Device info not received.',
            message: _error,
            actionLabel: 'Retry',
            onAction: _load,
          ),
        ],
        const SizedBox(height: 4),
        const SectionLabel('From the device'),
        const SizedBox(height: 6),
        if (i == null && _error == null)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else if (i != null) ...[
          ListBox(children: [
            ValueRow(label: 'Serial number', value: i.serial),
            ValueRow(label: 'Bluetooth name', value: _s.advertisedName),
            ValueRow(label: 'Firmware', sub: i.fwRevision.isEmpty ? null : 'built ${i.fwRevision}', value: i.fwVersion),
            ValueRow(label: 'Hardware', sub: 'ID ${i.hwId}', value: i.hwVersion),
            if (widget.moduleType != ModuleType.unknown)
              ValueRow(label: 'Network module', value: widget.moduleType.label),
            if (i.deviceDesc.isNotEmpty) ValueRow(label: 'Description', value: i.deviceDesc),
          ]),
          const SizedBox(height: 4),
          const SectionLabel('Measuring'),
          const SizedBox(height: 6),
          ListBox(children: [
            ValueRow(label: 'Measurement', value: i.measRunning ? 'Running' : 'Stopped'),
            ValueRow(label: 'Measure every', value: _interval(i.measInterval)),
            ValueRow(label: 'Log every', value: _interval(i.logInterval)),
            ValueRow(label: 'Send every', value: _interval(i.transmitInterval)),
            if (i.gnssValid)
              ValueRow(
                label: 'Position',
                sub: '${i.altitude} m',
                value: '${_coord(i.latitude)}, ${_coord(i.longitude)}',
              ),
          ]),
        ],
        const SizedBox(height: 4),
        const SectionLabel('This connection'),
        const SizedBox(height: 6),
        ListBox(children: [
          if (l.connectTime != null)
            ValueRow(
              label: 'Connect time',
              value: '${(l.connectTime!.inMilliseconds / 1000).toStringAsFixed(1)} s · '
                  '${l.connectAttempts} ${l.connectAttempts == 1 ? 'try' : 'tries'}',
            ),
          ValueRow(
            label: 'Packet size',
            value: l.mtu == null ? '–' : 'MTU ${l.mtu} · ${l.chunkSize ?? '-'} B',
          ),
        ]),
        const SizedBox(height: 16),
        TextButton(
          onPressed: _resetNetwork,
          style: TextButton.styleFrom(foregroundColor: c.textMuted),
          child: const Text('Reset network settings to factory values'),
        ),
      ]),
    );
  }
}
