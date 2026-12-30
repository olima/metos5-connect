// Shared building blocks of the METOS 5 Connect interface.
//
// They follow the METOS mobile design language (FieldClimate v3) as drawn in
// the canvas "METOS 5 Connect UI": floating top bar, cards (radius 16), boxed
// lists (radius 14), segmented controls, tinted chips, the gradient main
// action and the deep-green save dock. Red is used only for errors.

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../domain/models/module_type.dart';

// ── Status messages ───────────────────────────────────────────────────────────

/// Root messenger: status messages work from any screen, also after an await.
final messengerKey = GlobalKey<ScaffoldMessengerState>();

void showStatus(String message, {bool success = true}) {
  final m = messengerKey.currentState;
  if (m == null) return;
  final dark = themeNotifier.isDark;
  final c = dark ? MetosColors.dark : MetosColors.light;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Row(children: [
        Icon(success ? Icons.check_circle : Icons.error_outline, color: Colors.white, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(message)),
      ]),
      backgroundColor: success ? c.deep : MetosColors.light.errorInk,
      duration: Duration(seconds: success ? 3 : 5),
    ));
}

const String kLogoAsset = 'assets/metos_logo_white.png';

// ── Tones (tint + ink pairs) ──────────────────────────────────────────────────

enum Tone { brand, water, neutral, warm, error }

extension ToneColors on Tone {
  Color tint(MetosColors c) => switch (this) {
        Tone.brand => c.brandTint,
        Tone.water => c.waterTint,
        Tone.neutral => c.neutralTint,
        Tone.warm => c.warmTint,
        Tone.error => c.errorTint,
      };

  Color ink(MetosColors c) => switch (this) {
        Tone.brand => c.brand,
        Tone.water => c.waterInk,
        Tone.neutral => c.neutralInk,
        Tone.warm => c.warmIcon,
        Tone.error => c.errorInk,
      };

  /// Text colour on the tint (darker than the icon colour where needed).
  Color text(MetosColors c) => switch (this) {
        Tone.brand => c.brandInk,
        Tone.water => c.waterInk,
        Tone.neutral => c.neutralInk,
        Tone.warm => c.warmInk,
        Tone.error => c.errorInk,
      };
}

// ── Top bar ───────────────────────────────────────────────────────────────────

/// Floating white bar, 8 px from the sides, 48 px high, at most four items.
class McTopBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? leading;
  final String? title;
  final Widget? center;
  final List<Widget> trailing;

  const McTopBar({super.key, this.leading, this.title, this.center, this.trailing = const []});

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        child: Container(
          height: 48,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(McRadius.bar),
            boxShadow: kCardShadow,
          ),
          child: Row(children: [
            if (leading != null) ...[leading!, const SizedBox(width: 8)],
            Expanded(
              child: center ??
                  Text(title ?? '',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.text)),
            ),
            for (final t in trailing) ...[const SizedBox(width: 6), t],
          ]),
        ),
      ),
    );
  }
}

/// "‹ Devices" pill that replaces the logo on screens opened from elsewhere.
class BackPill extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const BackPill(this.label, {super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Semantics(
      button: true,
      label: 'Back to $label',
      excludeSemantics: true,
      child: Material(
        color: c.surfaceMuted,
        borderRadius: BorderRadius.circular(McRadius.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(McRadius.control),
          onTap: onPressed ?? () => Navigator.of(context).maybePop(),
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.only(left: 6, right: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.chevron_left, size: 22, color: c.text),
                Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.text)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// 40 px square button inside the top bar.
class BarIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool tinted;
  const BarIconButton({super.key, required this.icon, required this.tooltip, this.onPressed, this.tinted = false});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: tinted ? c.brandSubtle : c.surfaceMuted,
        borderRadius: BorderRadius.circular(McRadius.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(McRadius.control),
          onTap: onPressed,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: tinted ? c.brand : c.text2, semanticLabel: tooltip),
          ),
        ),
      ),
    );
  }
}

/// METOS button at the left of the scan bar; opens the app menu.
class LogoButton extends StatelessWidget {
  const LogoButton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Tooltip(
      message: 'Menu',
      child: Material(
        color: c.deep,
        borderRadius: BorderRadius.circular(McRadius.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(McRadius.control),
          onTap: () => showAppMenu(context),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Text('M',
                  semanticsLabel: 'Menu',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c.onDeep)),
            ),
          ),
        ),
      ),
    );
  }
}

/// App menu: dark mode and the open source licences (Inter is SIL OFL).
Future<void> showAppMenu(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('METOS 5 Connect',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ctx.mc.text)),
            const SizedBox(height: 12),
            ListBox(children: [
              ValueListenableBuilder<ThemeMode>(
                valueListenable: themeNotifier,
                builder: (_, mode, _) => SwitchListTile(
                  title: const Text('Dark mode', style: TextStyle(fontWeight: FontWeight.w600)),
                  value: mode == ThemeMode.dark,
                  onChanged: (_) => themeNotifier.toggle(),
                ),
              ),
              NavRow(
                icon: Icons.description_outlined,
                tone: Tone.neutral,
                title: 'Open source licences',
                onTap: () {
                  Navigator.pop(ctx);
                  showLicensePage(context: context, applicationName: 'METOS 5 Connect');
                },
              ),
            ]),
          ]),
        ),
      ),
    );

// ── Segmented control ─────────────────────────────────────────────────────────

/// Muted track with white active item. With no option selected, none is
/// highlighted (custom state).
class McSegmented<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T? selected;
  final ValueChanged<T>? onChanged;
  final double height;
  final String? semanticLabel;

  const McSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 44,
    this.semanticLabel,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Semantics(
      label: semanticLabel,
      container: true,
      child: Container(
        height: height,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(11)),
        child: Row(children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(child: _segment(context, options[i].$1, options[i].$2)),
          ],
        ]),
      ),
    );
  }

  Widget _segment(BuildContext context, T value, String label) {
    final c = context.mc;
    final active = value == selected;
    return Semantics(
      selected: active,
      button: true,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: active ? c.segActive : Colors.transparent,
        elevation: active ? 1 : 0,
        shadowColor: Colors.black26,
        borderRadius: BorderRadius.circular(9),
        child: InkWell(
          borderRadius: BorderRadius.circular(9),
          onTap: onChanged == null ? null : () => onChanged!(value),
          child: Center(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
                style: TextStyle(
                    fontSize: 13.5, fontWeight: FontWeight.w700, color: active ? c.brandInk : c.text2)),
          ),
        ),
      ),
    );
  }
}

// ── Surfaces ──────────────────────────────────────────────────────────────────

/// Small sentence-case label above a box.
class SectionLabel extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionLabel(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.mc.textMuted)),
          ),
          ?trailing,
        ]),
      );
}

/// White card, radius 16, the standard shadow.
class McCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Gradient? gradient;

  const McCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap, this.color, this.gradient});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final radius = BorderRadius.circular(McRadius.card);
    return Container(
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? c.surface) : null,
        gradient: gradient,
        borderRadius: radius,
        boxShadow: color == null && gradient == null ? kCardShadow : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: radius, onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

/// Bordered box (radius 14) with 1 px dividers between its rows.
class ListBox extends StatelessWidget {
  final List<Widget> children;
  const ListBox({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(McRadius.list),
        border: Border.all(color: c.border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.borderSubtle),
            children[i],
          ],
        ]),
      ),
    );
  }
}

/// 32 px tinted circle with a 16 px icon.
class IconCircle extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final double size;
  const IconCircle(this.icon, {super.key, this.tone = Tone.brand, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: tone.tint(c), shape: BoxShape.circle),
      child: Icon(icon, size: size / 2, color: tone.ink(c)),
    );
  }
}

/// Row that opens something: icon circle, title, subtitle, chevron.
class NavRow extends StatelessWidget {
  final IconData icon;
  final Tone tone;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool chevron;

  const NavRow({
    super.key,
    required this.icon,
    required this.title,
    this.tone = Tone.brand,
    this.subtitle,
    this.onTap,
    this.chevron = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Opacity(
            opacity: enabled ? 1 : 0.55,
            child: Row(children: [
              IconCircle(icon, tone: tone),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text)),
                  if (subtitle != null)
                    Text(subtitle!, style: TextStyle(fontSize: 13, color: c.textMuted)),
                ]),
              ),
              if (chevron && enabled) Icon(Icons.chevron_right, color: c.textTertiary),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Label on the left, value on the right (tabular figures).
class ValueRow extends StatelessWidget {
  final String label;
  final String? sub;
  final String? meta;
  final String value;
  final Color? color;
  final VoidCallback? onTap;

  const ValueRow({super.key, required this.label, required this.value, this.sub, this.meta, this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: LayoutBuilder(
            builder: (context, box) => Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color ?? c.text)),
                  if (sub != null) Text(sub!, style: TextStyle(fontSize: 12.5, color: color ?? c.textMuted)),
                ]),
              ),
              const SizedBox(width: 12),
              if (meta != null) ...[
                Text(meta!, style: kTabular.copyWith(fontSize: 12.5, color: color ?? c.textMuted)),
                const SizedBox(width: 12),
              ],
              RowValue(
                value,
                maxWidth: box.maxWidth * 0.62,
                style: kTabular.copyWith(fontSize: 15, fontWeight: FontWeight.w800, color: color ?? c.text),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Value on the right of a row, flush with the right edge and never wider
/// than [maxWidth]. A value with spaces wraps between words; one without
/// (a serial number, a Bluetooth name, an address) stays on one line and
/// shrinks a little if it does not fit, instead of breaking mid-word.
class RowValue extends StatelessWidget {
  final String value;
  final double maxWidth;
  final TextStyle style;
  const RowValue(this.value, {super.key, required this.maxWidth, required this.style});

  @override
  Widget build(BuildContext context) {
    final oneWord = !value.trim().contains(' ');
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: oneWord
          ? FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(value, maxLines: 1, softWrap: false, style: style),
            )
          : Text(value, textAlign: TextAlign.right, style: style),
    );
  }
}

/// Row with the current choice and a ▾; [changed] highlights it until saved.
class SelectRow extends StatelessWidget {
  final String label;
  final String value;
  final bool changed;
  final VoidCallback? onTap;

  const SelectRow({super.key, required this.label, required this.value, this.changed = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Material(
      color: changed ? c.brandSubtle : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(children: [
              if (changed) ...[
                Container(width: 8, height: 8, decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle)),
                const SizedBox(width: 8),
              ],
              Expanded(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.text))),
              const SizedBox(width: 8),
              RowValue(
                value,
                maxWidth: MediaQuery.sizeOf(context).width * 0.5,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: changed ? FontWeight.w700 : FontWeight.w400,
                    color: changed ? c.brandInk : c.text2),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_drop_down, color: changed ? c.brand : c.textTertiary),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet with one option per row; returns the chosen value.
Future<T?> pickOption<T>(BuildContext context,
    {required String title, required List<(T, String)> options, T? selected}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final c = ctx.mc;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: c.text)),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final o in options)
                  ListTile(
                    minTileHeight: 48,
                    title: Text(o.$2,
                        style: TextStyle(
                            fontWeight: o.$1 == selected ? FontWeight.w700 : FontWeight.w500,
                            color: o.$1 == selected ? c.brandInk : c.text)),
                    trailing: o.$1 == selected ? Icon(Icons.check, color: c.brand) : null,
                    selected: o.$1 == selected,
                    selectedTileColor: c.brandSubtle,
                    onTap: () => Navigator.pop(ctx, o.$1),
                  ),
              ]),
            ),
          ]),
        ),
      );
    },
  );
}

// ── Chips and tags ────────────────────────────────────────────────────────────

/// Pill, 26 px, tinted by meaning, at most one per item.
class Pill extends StatelessWidget {
  final String text;
  final Tone tone;
  final IconData? icon;
  final bool onDeep;

  const Pill(this.text, {super.key, this.tone = Tone.neutral, this.icon, this.onDeep = false});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final bg = onDeep ? Colors.white.withValues(alpha: 0.14) : tone.tint(c);
    final fg = onDeep ? c.onDeep : tone.text(c);
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(McRadius.chip)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: onDeep ? fg : tone.ink(c)), const SizedBox(width: 6)],
        Text(text, maxLines: 1, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg)),
      ]),
    );
  }
}

/// Neutral count pill next to a title.
class CountPill extends StatelessWidget {
  final String text;
  const CountPill(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.borderSubtle, borderRadius: BorderRadius.circular(McRadius.chip)),
      child: Text(text, style: kTabular.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: c.text2)),
    );
  }
}

/// "Demo" tag shown while the simulated device is open.
class DemoTag extends StatelessWidget {
  const DemoTag({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.neutralTint, borderRadius: BorderRadius.circular(McRadius.chip)),
      child: Text('Demo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.neutralInk)),
    );
  }
}

// ── Actions ───────────────────────────────────────────────────────────────────

/// The one forward action of a screen: bright gradient, dark-green text.
class MainCta extends StatelessWidget {
  final String label;
  final String? subtitle;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  final bool trailingArrow;

  const MainCta({
    super.key,
    required this.label,
    required this.onPressed,
    this.subtitle,
    this.icon,
    this.busy = false,
    this.trailingArrow = false,
    this.onDeep = false,
  });

  /// On a deep green surface (the save dock): white button with green text,
  /// because a green button would disappear there.
  final bool onDeep;

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final enabled = onPressed != null && !busy;
    final ink = onDeep ? c.brandInk : c.ctaInk;
    final radius = BorderRadius.circular(subtitle == null ? 12 : McRadius.card);
    return Opacity(
      opacity: enabled || busy ? 1 : 0.5,
      child: Container(
        constraints: BoxConstraints(minHeight: subtitle == null ? 48 : 64),
        decoration: BoxDecoration(
          gradient: onDeep ? null : LinearGradient(colors: [c.ctaStart, c.ctaEnd]),
          color: onDeep ? c.surface : null,
          borderRadius: radius,
          boxShadow: enabled && !onDeep
              ? [BoxShadow(color: c.ctaEnd.withValues(alpha: 0.30), blurRadius: 14, offset: const Offset(0, 4))]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: enabled ? onPressed : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisAlignment: subtitle == null ? MainAxisAlignment.center : MainAxisAlignment.start,
                children: [
                  if (busy)
                    SizedBox(
                        width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: ink))
                  else if (icon != null)
                    Icon(icon, color: ink, size: 22),
                  if (busy || icon != null) const SizedBox(width: 12),
                  if (subtitle == null)
                    Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: ink))
                  else
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: ink)),
                        Text(subtitle!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.85))),
                      ]),
                    ),
                  if (trailingArrow) ...[
                    const SizedBox(width: 8),
                    Icon(Icons.arrow_forward, size: 20, color: ink),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sticky save bar (deep green): what changes, what happens, and Save.
class SaveDock extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String actionLabel;
  final VoidCallback? onPressed;
  final bool busy;

  const SaveDock({
    super.key,
    required this.title,
    required this.onPressed,
    this.subtitle,
    this.actionLabel = 'Save',
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
        decoration: BoxDecoration(
          color: c.deep,
          borderRadius: BorderRadius.circular(McRadius.card),
          boxShadow: kDockShadow,
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.onDeep)),
              if (subtitle != null)
                Text(subtitle!, style: TextStyle(fontSize: 12.5, color: c.onDeepMuted)),
            ]),
          ),
          const SizedBox(width: 12),
          SizedBox(width: 112, child: MainCta(label: actionLabel, onPressed: onPressed, busy: busy, onDeep: true)),
        ]),
      ),
    );
  }
}

/// One-sentence state: tinted box, icon, bold lead, reason, at most one action.
class StateCard extends StatelessWidget {
  final Tone tone;
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const StateCard({
    super.key,
    required this.tone,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final fg = tone.text(c);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: tone.tint(c), borderRadius: BorderRadius.circular(McRadius.list)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Icon(icon, size: 20, color: tone.ink(c)),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: title, style: const TextStyle(fontWeight: FontWeight.w700)),
              if (message != null) TextSpan(text: ' $message'),
            ]),
            style: TextStyle(fontSize: 14, height: 1.4, color: fg),
          ),
        ),
        if (actionLabel != null) ...[
          const SizedBox(width: 10),
          OutlinedButton(
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              foregroundColor: fg,
              backgroundColor: c.surface,
              side: BorderSide(color: fg.withValues(alpha: 0.35)),
              minimumSize: const Size(44, 40),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(McRadius.control)),
            ),
            child: Text(actionLabel!),
          ),
        ],
      ]),
    );
  }
}

// ── Signal ────────────────────────────────────────────────────────────────────

/// Four signal bars, brand when good, orange when weak.
class SignalBars extends StatelessWidget {
  final int? rssi;
  final double size;
  const SignalBars({super.key, required this.rssi, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final c = context.mc;
    final r = rssi;
    final pct = r == null ? 0 : rssiToPercent(r);
    final bars = r == null ? 0 : (pct >= 75 ? 4 : pct >= 50 ? 3 : pct >= 25 ? 2 : 1);
    final on = r != null && r < kWeakRssi ? c.warmIcon : c.brand;
    return Semantics(
      label: r == null ? 'No signal' : 'Signal $r dBm',
      child: CustomPaint(
        size: Size(size, size * 0.64),
        painter: _BarsPainter(bars, on, c.borderStrong),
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
    final w = size.width / (n * 1.4);
    for (var i = 0; i < n; i++) {
      final h = size.height * (i + 1.5) / (n + 0.5);
      final x = i * w * 1.45;
      final rect = RRect.fromRectAndRadius(Rect.fromLTWH(x, size.height - h, w, h), const Radius.circular(1.5));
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

  /// "WiFi module", "LTE module": the module named for the user.
  String get uiLabel => switch (this) {
        ModuleType.lteIot => 'LTE module',
        ModuleType.wifi => 'WiFi module',
        ModuleType.lora => 'LoRa module',
        ModuleType.unknown => 'Module unknown',
      };
}

// ── Dialogs ───────────────────────────────────────────────────────────────────

/// Confirmation dialog; returns true when the user confirmed.
Future<bool> confirm(BuildContext context,
    {required String title, required String message, String action = 'OK', bool danger = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final c = ctx.mc;
      return AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: c.text2),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: danger ? FilledButton.styleFrom(backgroundColor: c.errorInk) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      );
    },
  );
  return r == true;
}

/// Old app bar, kept for any screen not yet moved to [McTopBar].
class MetosAppBar extends StatelessWidget implements PreferredSizeWidget {
  final List<Widget> actions;
  final String? title;

  const MetosAppBar({super.key, this.actions = const [], this.title});

  @override
  Size get preferredSize => const McTopBar().preferredSize;

  @override
  Widget build(BuildContext context) => McTopBar(
        leading: Navigator.of(context).canPop() ? const BackPill('Back') : const LogoButton(),
        title: title ?? 'METOS 5 Connect',
        trailing: actions,
      );
}
