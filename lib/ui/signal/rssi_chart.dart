// Line chart of the RSSI history: raw readings as dots, filtered value as line.

import 'package:flutter/material.dart';

import '../../app/theme.dart';

class RssiPoint {
  final DateTime time;
  final int raw;
  final double filtered;
  const RssiPoint(this.time, this.raw, this.filtered);
}

class RssiChart extends StatelessWidget {
  final List<RssiPoint> points;
  final Duration window;
  final double minDbm;
  final double maxDbm;

  const RssiChart({
    super.key,
    required this.points,
    this.window = const Duration(seconds: 60),
    this.minDbm = -100,
    this.maxDbm = -30,
  });

  @override
  Widget build(BuildContext context) {
    final last = points.isEmpty ? null : points.last;
    return Semantics(
      label: last == null
          ? 'Signal history, no data yet'
          : 'Signal history of the last ${window.inSeconds} seconds, '
              'current ${last.filtered.round()} dBm',
      child: CustomPaint(
        painter: _ChartPainter(
          points: points,
          window: window,
          minDbm: minDbm,
          maxDbm: maxDbm,
          line: context.mc.brand,
          dots: context.mc.textTertiary,
          grid: context.mc.borderSubtle,
          label: context.mc.textMuted,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  final List<RssiPoint> points;
  final Duration window;
  final double minDbm, maxDbm;
  final Color line, dots, grid, label;

  _ChartPainter({
    required this.points,
    required this.window,
    required this.minDbm,
    required this.maxDbm,
    required this.line,
    required this.dots,
    required this.grid,
    required this.label,
  });

  static const double _left = 38; // space for the dBm labels

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width - _left;
    final h = size.height - 18; // space for the time label
    double y(double dbm) => h * (maxDbm - dbm.clamp(minDbm, maxDbm)) / (maxDbm - minDbm);

    // Grid every 10 dB, labels every 20 dB.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var d = maxDbm; d >= minDbm; d -= 10) {
      final yy = y(d);
      canvas.drawLine(Offset(_left, yy), Offset(size.width, yy), gridPaint);
      if (d.round() % 20 == 0) _text(canvas, '${d.round()}', Offset(0, yy - 8));
    }
    _text(canvas, '−${window.inSeconds} s', Offset(_left, h + 2));
    _text(canvas, 'now', Offset(size.width - 26, h + 2));

    if (points.isEmpty) return;
    final end = points.last.time;
    double x(DateTime t) {
      final age = end.difference(t).inMilliseconds / window.inMilliseconds;
      return _left + w * (1 - age);
    }

    final visible = points.where((p) => end.difference(p.time) <= window).toList();

    final dotPaint = Paint()..color = dots.withValues(alpha: 0.7);
    for (final p in visible) {
      canvas.drawCircle(Offset(x(p.time), y(p.raw.toDouble())), 2.2, dotPaint);
    }

    final path = Path();
    for (var i = 0; i < visible.length; i++) {
      final o = Offset(x(visible[i].time), y(visible[i].filtered));
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round);
  }

  void _text(Canvas canvas, String s, Offset at) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(fontSize: 12, color: label, fontFeatures: const [FontFeature.tabularFigures()])),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(_ChartPainter old) => true; // cheap, redrawn once per sample
}
