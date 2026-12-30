// Scan · Radar: how far away is each device?
//
// Rings at 1, 3, 10 and 30 m on a logarithmic scale. The centre is the
// phone's position and the scan button: the radar wave comes from it.
// Bluetooth gives no direction: the angle of each dot is fixed per device
// (derived from its id) and only the distance from the centre is measured.
// The selected device shows its likely range as a band.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/ble/station_scanner.dart';
import '../../domain/signal/distance_estimator.dart';
import '../common/common_widgets.dart';
import 'scan_button.dart';

/// Diameter of the scan button in the centre of the radar.
const _kCentreButton = 56.0;

class RadarView extends StatefulWidget {
  final List<ScanEntry> entries;
  final DistanceEstimator estimator;
  final String Function(ScanEntry) displayName;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final void Function(ScanEntry) onConnect;
  final void Function(ScanEntry) onAnalyze;
  final bool scanning;
  final bool bluetoothReady;
  /// Starts or stops the scan from the button in the centre; null when
  /// Bluetooth cannot scan.
  final VoidCallback? onToggleScan;

  const RadarView({
    super.key,
    required this.entries,
    required this.estimator,
    required this.displayName,
    required this.selectedId,
    required this.onSelect,
    required this.onConnect,
    required this.onAnalyze,
    required this.scanning,
    this.bluetoothReady = true,
    this.onToggleScan,
  });

  @override
  State<RadarView> createState() => _RadarViewState();
}

class _RadarViewState extends State<RadarView> with SingleTickerProviderStateMixin {
  late final AnimationController _wave =
      AnimationController(vsync: this, duration: const Duration(seconds: 3));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncWave();
  }

  @override
  void didUpdateWidget(RadarView old) {
    super.didUpdateWidget(old);
    _syncWave();
  }

  // The wave runs only while scanning, and never with "reduce motion".
  void _syncWave() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.scanning && !reduce) {
      if (!_wave.isAnimating) _wave.repeat();
    } else {
      _wave.stop();
      _wave.value = 0;
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  static const _staleAfter = Duration(seconds: 15);

  List<_Blip> _blips() {
    final now = DateTime.now();
    return [
      for (final e in widget.entries)
        _Blip(
          entry: e,
          label: widget.displayName(e),
          meters: widget.estimator.distance(e.rssi.toDouble()),
          angle: _angleFor(e.id),
          stale: now.difference(e.lastSeen) > _staleAfter,
        ),
    ];
  }

  /// Stable angle per device id (FNV-1a hash), so a dot does not jump around.
  static double _angleFor(String id) {
    var h = 0x811c9dc5;
    for (final u in id.codeUnits) {
      h ^= u;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return (h % 360) * math.pi / 180;
  }

  ScanEntry? get _selected {
    final metos = widget.entries.where((e) => e.isMetos).toList();
    for (final e in widget.entries) {
      if (e.id == widget.selectedId) return e;
    }
    return metos.isEmpty ? null : metos.first; // strongest first
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final blips = _blips();
    final sel = _selected;
    final selEstimate = sel == null ? null : widget.estimator.estimate(sel.rssi.toDouble());
    final metosCount = widget.entries.where((e) => e.isMetos).length;

    // No scrolling: the radar takes whatever height is left once the
    // caption, legend and device panel are laid out.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
            child: Text('How far away?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.text)),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final size = math.min(math.min(box.maxWidth, box.maxHeight), 380.0);
              return Center(
                  child: SizedBox.square(
                    dimension: size,
                    child: Stack(alignment: Alignment.center, children: [
                      // The radar picture and the scan button are separate nodes
                      // for screen readers.
                      Semantics(
                        container: true,
                        label: _semanticSummary(blips),
                        child: GestureDetector(
                          onTapUp: (d) => _onTap(d.localPosition, Size.square(size), blips),
                          child: CustomPaint(
                            size: Size.square(size),
                            painter: _RadarPainter(
                              blips: blips,
                              selectedId: sel?.id,
                              selected: selEstimate,
                              colors: c,
                              wave: _wave,
                              labelStyle: DefaultTextStyle.of(context).style,
                            ),
                          ),
                        ),
                      ),
                      // The wave already radiates from here, so no extra rings.
                      Semantics(
                        container: true,
                        child: ScanButton(
                          scanning: widget.scanning,
                          onPressed: widget.onToggleScan,
                          size: _kCentreButton,
                          rings: false,
                        ),
                      ),
                    ]),
                  ),
                );
            }),
          ),
          _scanCaption(),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Wrap(spacing: 14, runSpacing: 4, children: [
              _legend(c.brand, 'METOS'),
              _legend(c.otherDot, 'Other'),
              _legend(c.brand.withValues(alpha: 0.2), 'Likely range', wide: true),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
            child: Text(
              'Estimated from signal strength. Bluetooth gives no direction: '
              'only the distance from the centre counts.',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, height: 1.4, color: c.textMuted),
            ),
          ),
          if (sel != null && selEstimate != null)
            _selectedPanel(sel, selEstimate)
          else
            StateCard(
              tone: Tone.neutral,
              icon: Icons.radar,
              title: metosCount == 0 ? 'No METOS device yet.' : 'Tap a dot',
              message: metosCount == 0 ? 'It appears within about 10 s when you are closer than 10 m.' : 'to see its distance.',
            ),
        ],
      ),
    );
  }

  Widget _scanCaption() {
    final c = context.mc;
    final scanning = widget.scanning && widget.onToggleScan != null;
    final text = !widget.bluetoothReady
        ? 'Bluetooth is off'
        : (scanning ? 'Scanning · tap the centre to stop' : 'Scan stopped · tap the centre to scan');
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: scanning ? c.brand : c.textTertiary, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(text,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: scanning ? c.brandInk : c.textMuted)),
        ),
      ]),
    );
  }

  Widget _legend(Color color, String text, {bool wide = false}) {
    final c = context.mc;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: wide ? 18 : 10,
        height: 10,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(5)),
      ),
      const SizedBox(width: 6),
      Text(text, style: TextStyle(fontSize: 12.5, color: c.text2)),
    ]);
  }

  Widget _selectedPanel(ScanEntry e, DistanceEstimate est) {
    final c = context.mc;
    final name = widget.displayName(e);
    final custom = name != e.name;
    final weak = e.rssi < kWeakRssi;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(McRadius.sheet),
        boxShadow: kDockShadow,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(name,
                    maxLines: 1,
                    style: (custom ? const TextStyle() : kTabular)
                        .copyWith(fontSize: 17, fontWeight: FontWeight.w700, color: c.text)),
              ),
              const SizedBox(height: 2),
              Text('${custom ? '${e.name} · ' : ''}${e.rssi} dBm',
                  style: kTabular.copyWith(fontSize: 12.5, color: c.textMuted)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('≈ ${formatMeters(est.meters)}',
                style: kTabular.copyWith(fontSize: 22, fontWeight: FontWeight.w800, color: c.text)),
            Text('${formatMeters(est.minMeters, unit: false)} – ${formatMeters(est.maxMeters)}',
                style: kTabular.copyWith(fontSize: 12.5, color: c.textMuted)),
          ]),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (weak)
            const Pill('Weak signal · move closer', tone: Tone.warm, icon: Icons.error_outline)
          else
            Pill(zoneText(est.zone), tone: Tone.brand),
          if (!e.isMetos) const Pill('Not METOS', tone: Tone.neutral),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          OutlinedButton(onPressed: () => widget.onAnalyze(e), child: const Text('Analyze')),
          if (e.isMetos) ...[
            const SizedBox(width: 8),
            Expanded(child: MainCta(label: 'Connect', trailingArrow: true, onPressed: () => widget.onConnect(e))),
          ],
        ]),
      ]),
    );
  }

  void _onTap(Offset p, Size size, List<_Blip> blips) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 4;
    if ((p - center).distance <= _kCentreButton / 2 + 4) return; // the scan button
    _Blip? best;
    var bestDist = 28.0; // generous hit area around a dot
    for (final b in blips) {
      final pos = center + _RadarPainter.offsetFor(b, radius);
      final d = (pos - p).distance;
      if (d < bestDist) {
        bestDist = d;
        best = b;
      }
    }
    if (best != null) widget.onSelect(best.entry.id);
  }

  String _semanticSummary(List<_Blip> blips) {
    if (blips.isEmpty) return 'Radar: no devices found yet';
    final parts = blips.take(6).map((b) => '${b.label} about ${formatMeters(b.meters)}');
    return 'Radar: ${parts.join(', ')}';
  }
}

/// "0.6 m", "2 m", "14 m", "> 100 m".
String formatMeters(double m, {bool unit = true}) {
  final u = unit ? ' m' : '';
  if (m >= DistanceEstimator.maxRangeMeters) return '> 100$u';
  if (m < 1) return '${m.toStringAsFixed(1)}$u';
  if (m < 10) return '${m.toStringAsFixed(m < 3 ? 1 : 0)}$u';
  return '${m.round()}$u';
}

String zoneText(ProximityZone z) => switch (z) {
      ProximityZone.immediate => 'Right here',
      ProximityZone.near => 'Within reach',
      ProximityZone.medium => 'A few steps away',
      ProximityZone.far => 'Far away',
    };

class _Blip {
  final ScanEntry entry;
  final String label;
  final double meters;
  final double angle;
  final bool stale;
  const _Blip({required this.entry, required this.label, required this.meters, required this.angle, required this.stale});
}

class _RadarPainter extends CustomPainter {
  final List<_Blip> blips;
  final String? selectedId;
  final DistanceEstimate? selected;
  final MetosColors colors;
  final Animation<double> wave;
  final TextStyle labelStyle;

  _RadarPainter({
    required this.blips,
    required this.selectedId,
    required this.selected,
    required this.colors,
    required this.wave,
    required this.labelStyle,
  }) : super(repaint: wave);

  static const _rings = [1.0, 3.0, 10.0, 30.0];

  /// Logarithmic scale: 0.3 m at the centre, 30 m at the edge.
  static double frac(double meters) {
    final f = math.log(meters.clamp(0.3, 30) / 0.3) / math.log(100);
    return f.clamp(0.0, 1.0).toDouble();
  }

  /// Distance from the centre in pixels. The scale starts just outside the
  /// scan button, so a device at 0.3 m touches the button and the rings
  /// keep their meaning.
  static double rFor(double meters, double radius) {
    const inner = _kCentreButton / 2 + 14;
    return inner + frac(meters) * (radius - inner);
  }

  static Offset offsetFor(_Blip b, double radius) {
    final r = rFor(b.meters, radius);
    return Offset(math.cos(b.angle) * r, math.sin(b.angle) * r);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = colors;
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 4;

    canvas.drawCircle(center, radius, Paint()..color = c.surface);
    canvas.drawCircle(center, radius, Paint()
      ..style = PaintingStyle.stroke
      ..color = c.border);

    // Scan wave.
    if (wave.value > 0) {
      final t = wave.value;
      canvas.drawCircle(
        center,
        radius * (0.15 + 0.85 * t),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = c.brand.withValues(alpha: 0.5 * (1 - t)),
      );
    }

    // Likely range of the selected device (a ring: no direction).
    final s = selected;
    if (s != null) {
      final r1 = rFor(s.minMeters, radius);
      final r2 = rFor(s.maxMeters, radius);
      canvas.drawCircle(
        center,
        (r1 + r2) / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(r2 - r1, 3)
          ..color = c.brand.withValues(alpha: 0.13),
      );
    }

    // Dashed rings.
    for (final m in _rings) {
      if (m < 30) _dashedCircle(canvas, center, rFor(m, radius), c.borderStrong);
    }

    // White ring behind the centre button (the button itself is a widget).
    canvas.drawCircle(center, _kCentreButton / 2 + 4, Paint()..color = c.surface);

    // Other devices, then the ring labels on top of them so the scale stays
    // readable, then the METOS devices on top of everything.
    for (final b in blips.where((b) => !b.entry.isMetos)) {
      final p = center + offsetFor(b, radius);
      canvas.drawCircle(p, 6, Paint()..color = c.surface);
      canvas.drawCircle(p, 5, Paint()..color = c.otherDot.withValues(alpha: b.stale ? 0.35 : 1.0));
    }
    for (final m in _rings) {
      _label(canvas, Offset(center.dx, center.dy - rFor(m, radius)), '${m.toStringAsFixed(0)} m', c.textMuted,
          c.surface, tabular: true);
    }

    // The selected device first, so its name gets the best place; the rest
    // keep clear of it. Dots are drawn before the pills so no name is
    // hidden by a dot.
    final metos = blips.where((b) => b.entry.isMetos).toList()
      ..sort((a, b) => (b.entry.id == selectedId ? 1 : 0).compareTo(a.entry.id == selectedId ? 1 : 0));
    for (final b in metos.reversed) {
      final p = center + offsetFor(b, radius);
      final isSel = b.entry.id == selectedId;
      final alpha = b.stale ? 0.35 : 1.0;
      if (isSel) {
        canvas.drawCircle(p, 14, Paint()..color = c.selected.withValues(alpha: 0.25 * alpha));
        canvas.drawCircle(p, 14, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = c.selected.withValues(alpha: alpha));
      }
      canvas.drawCircle(p, isSel ? 10 : 9, Paint()..color = c.surface);
      canvas.drawCircle(p, isSel ? 8 : 7, Paint()..color = c.brand.withValues(alpha: alpha));
    }
    final placed = <Rect>[];
    for (final b in metos) {
      final p = center + offsetFor(b, radius);
      final isSel = b.entry.id == selectedId;
      final rect = _pill(canvas, p, _short(b.label), isSel, c, b.stale ? 0.35 : 1.0, size, center, placed);
      placed.add(rect);
    }
  }

  static String _short(String label) {
    final m = RegExp(r'^METOS5?-?(\d{6,})$', caseSensitive: false).firstMatch(label);
    if (m != null) return m.group(1)!;
    return label.length > 18 ? '${label.substring(0, 17)}…' : label;
  }

  void _dashedCircle(Canvas canvas, Offset c0, double r, Color color) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    const dash = 0.06; // radians
    for (var a = 0.0; a < 2 * math.pi; a += dash * 2) {
      canvas.drawArc(Rect.fromCircle(center: c0, radius: r), a, dash, false, paint);
    }
  }

  void _label(Canvas canvas, Offset at, String text, Color fg, Color bg, {bool tabular = false}) {
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: labelStyle.merge(tabular ? kTabular : null).copyWith(fontSize: 12, color: fg)),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = Rect.fromCenter(center: at, width: tp.width + 8, height: tp.height + 2);
    canvas.drawRect(rect, Paint()..color = bg);
    tp.paint(canvas, Offset(rect.left + 4, rect.top + 1));
  }

  /// Draws a name pill next to [dot] and returns where it went. It tries
  /// above, below, right and left of the dot and takes the first place that
  /// stays inside the radar's box, keeps clear of the scan button in the
  /// centre (a widget drawn on top, which would hide the name) and, if it
  /// can, of the pills already placed.
  Rect _pill(Canvas canvas, Offset dot, String text, bool selected, MetosColors c, double alpha, Size size,
      Offset center, List<Rect> placed) {
    final fg = selected ? c.onSelected : c.text;
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: labelStyle.merge(kTabular).copyWith(
              fontSize: 12, fontWeight: FontWeight.w700, color: fg.withValues(alpha: alpha))),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = tp.width + 16;
    final h = tp.height + 6;
    const gap = 14.0;
    Rect fit(double left, double top) => Rect.fromLTWH(
        left.clamp(0.0, math.max(0.0, size.width - w)), top.clamp(0.0, math.max(0.0, size.height - h)), w, h);
    final candidates = [
      fit(dot.dx - w / 2, dot.dy - gap - h), // above
      fit(dot.dx - w / 2, dot.dy + gap), // below
      fit(dot.dx + gap, dot.dy - h / 2), // right
      fit(dot.dx - gap - w, dot.dy - h / 2), // left
    ];
    const buttonClearance = _kCentreButton / 2 + 6;
    bool clearOfButton(Rect r) => _distanceToRect(center, r) > buttonClearance;
    bool clearOfDot(Rect r) => _distanceToRect(dot, r) >= 9;
    bool clearOfPills(Rect r) => placed.every((o) => !o.inflate(2).overlaps(r));
    final box = candidates.firstWhere((r) => clearOfButton(r) && clearOfDot(r) && clearOfPills(r),
        orElse: () => candidates.firstWhere((r) => clearOfButton(r) && clearOfDot(r),
            orElse: () => candidates.firstWhere(clearOfButton, orElse: () => candidates.first)));
    final left = box.left;
    final top = box.top;
    final rect = RRect.fromRectAndRadius(box, const Radius.circular(8));
    canvas.drawRRect(rect, Paint()..color = (selected ? c.selected : c.surface).withValues(alpha: alpha));
    if (!selected) {
      canvas.drawRRect(rect, Paint()
        ..style = PaintingStyle.stroke
        ..color = c.border);
    }
    tp.paint(canvas, Offset(left + 8, top + 3));
    return box;
  }

  /// Distance from [p] to the nearest point of [r] (0 when inside).
  static double _distanceToRect(Offset p, Rect r) {
    final dx = math.max(math.max(r.left - p.dx, 0.0), p.dx - r.right);
    final dy = math.max(math.max(r.top - p.dy, 0.0), p.dy - r.bottom);
    return math.sqrt(dx * dx + dy * dy);
  }


  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.blips != blips || old.selectedId != selectedId || old.colors != colors || old.selected != selected;
}
