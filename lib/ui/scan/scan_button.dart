// Scan button: floating at the bottom right of the scan list, and the
// centre of the radar.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
/// Round scan button. While scanning it shows a stop icon and a tap stops
/// the scan; when stopped it shows the radar icon and a tap starts it.
/// With [rings], rings radiate from it while scanning (none when the system
/// asks for reduced motion). Used floating at the bottom right of the list,
/// and without rings in the centre of the radar, where the radar wave
/// already comes from it.
class ScanButton extends StatefulWidget {
  final bool scanning;
  final VoidCallback? onPressed;
  final double size;
  final bool rings;
  const ScanButton({super.key, required this.scanning, this.onPressed, this.size = 64, this.rings = true});

  @override
  State<ScanButton> createState() => _ScanButtonState();
}

class _ScanButtonState extends State<ScanButton> with SingleTickerProviderStateMixin {
  late final AnimationController _rings =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ScanButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final animate = widget.rings &&
        widget.scanning &&
        widget.onPressed != null &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (animate && !_rings.isAnimating) {
      _rings.repeat();
    } else if (!animate && _rings.isAnimating) {
      _rings.stop();
      _rings.value = widget.scanning ? 0.5 : 0;
    }
  }

  @override
  void dispose() {
    _rings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final enabled = widget.onPressed != null;
    final scanning = widget.scanning && enabled;
    final label = !enabled ? 'Scan unavailable' : (scanning ? 'Stop scanning' : 'Start scanning');
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: SizedBox.square(
          dimension: widget.size,
          child: CustomPaint(
            // Rings are painted outside the button; nothing clips the
            // floating action button slot, and taps still hit only the button.
            painter: _RingsPainter(_rings, scanning && widget.rings ? c.brand : null),
            child: DecoratedBox(
              // Shadow outside the clipped Material, so it is not cut off.
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: kDockShadow),
              child: Material(
              type: MaterialType.transparency,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: Ink(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: enabled
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: scanning ? [c.deep, c.deepEnd] : [c.ctaStart, c.ctaEnd],
                        )
                      : null,
                  color: enabled ? null : c.borderStrong,
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: enabled
                      ? () {
                          HapticFeedback.selectionClick();
                          widget.onPressed!();
                        }
                      : null,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: Icon(
                        scanning ? Icons.stop_rounded : Icons.radar,
                        key: ValueKey(scanning),
                        size: widget.size * 0.45,
                        color: !enabled ? c.textTertiary : (scanning ? Colors.white : c.ctaInk),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  final Animation<double> t;
  final Color? color; // null: no rings (stopped or unavailable)
  _RingsPainter(this.t, this.color) : super(repaint: t);

  static const _count = 3;
  static const _reach = 34.0; // how far past the button edge a ring travels

  @override
  void paint(Canvas canvas, Size size) {
    final col = color;
    if (col == null) return;
    final centre = size.center(Offset.zero);
    final r0 = size.shortestSide / 2;
    for (var i = 0; i < _count; i++) {
      final f = (t.value + i / _count) % 1.0;
      final eased = Curves.easeOut.transform(f);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * (1 - f) + 0.5
        ..color = col.withValues(alpha: 0.45 * (1 - f));
      canvas.drawCircle(centre, r0 + eased * _reach, paint);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.color != color || old.t != t;
}
