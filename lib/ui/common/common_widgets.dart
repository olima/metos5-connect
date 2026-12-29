// Small widgets shared by all screens.

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../domain/models/module_type.dart';

/// Root messenger: status messages work from any screen, also after an await.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

void showStatus(String message, {bool success = true}) {
  final m = messengerKey.currentState;
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: success ? kColorGood : kColorBad,
      duration: Duration(seconds: success ? 2 : 4),
    ));
}

const String kLogoAsset = 'assets/metos_logo_white.png';

/// App bar with the METOS logo and the light/dark switch.
class MetosAppBar extends StatelessWidget implements PreferredSizeWidget {
  final List<Widget> actions;
  final String? title;

  const MetosAppBar({super.key, this.actions = const [], this.title});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final fg = context.isDark ? kMetosGreenDark : Colors.white;
    return AppBar(
      title: title != null
          ? Text(title!, style: TextStyle(color: fg, fontWeight: FontWeight.w600))
          : Image.asset(kLogoAsset, height: 28, errorBuilder: (_, _, _) => Text('METOS', style: TextStyle(color: fg))),
      iconTheme: IconThemeData(color: fg),
      actions: [
        ...actions,
        IconButton(
          tooltip: context.isDark ? 'Light mode' : 'Dark mode',
          onPressed: themeNotifier.toggle,
          icon: Icon(context.isDark ? Icons.light_mode : Icons.dark_mode, color: fg),
        ),
      ],
    );
  }
}

/// Upper-case section label above a card.
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 16, 6),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.2, color: context.textMuted),
        ),
      );
}

/// Four signal bars, filled according to the RSSI.
class SignalBars extends StatelessWidget {
  final int? rssi;
  final double size;
  const SignalBars({super.key, required this.rssi, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final r = rssi;
    final pct = r == null ? 0 : rssiToPercent(r);
    final bars = r == null ? 0 : (pct >= 75 ? 4 : pct >= 50 ? 3 : pct >= 25 ? 2 : 1);
    return Semantics(
      label: r == null ? 'No signal' : 'Signal $r dBm',
      child: CustomPaint(
        size: Size(size, size),
        painter: _BarsPainter(bars, r == null ? context.textMuted : signalColor(pct), context.border),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  final int bars;
  final Color on;
  final Color off;
  _BarsPainter(this.bars, this.on, this.off);

  @override
  void paint(Canvas canvas, Size size) {
    const n = 4;
    final w = size.width / (n * 1.6);
    for (var i = 0; i < n; i++) {
      final h = size.height * (i + 1) / n;
      final x = i * w * 1.6;
      final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, size.height - h, w, h), Radius.circular(w / 3));
      canvas.drawRRect(rect, Paint()..color = i < bars ? on : off);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) => old.bars != bars || old.on != on || old.off != off;
}

extension ModuleTypeUi on ModuleType {
  IconData get icon => switch (this) {
        ModuleType.lteIot => Icons.cell_tower,
        ModuleType.wifi => Icons.wifi,
        ModuleType.lora => Icons.router,
        ModuleType.unknown => Icons.help_outline,
      };
}

/// Shows a confirmation dialog; returns true when the user confirmed.
Future<bool> confirm(BuildContext context,
    {required String title, required String message, String action = 'OK', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: danger ? const TextStyle(color: kColorBad) : null),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: kColorBad) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return r == true;
}
