// METOS design tokens, theme and value scales.
//
// Colours and sizes follow the METOS mobile design language (FieldClimate v3)
// and the UI canvas "METOS 5 Connect UI". Screens read colours from
// `context.mc` (light and dark values of the same token), never from hex
// literals. Font: Inter everywhere (bundled, SIL OFL), numbers with tabular
// figures (`kTabular`).

import 'package:flutter/material.dart';

// ── Tokens ────────────────────────────────────────────────────────────────────

@immutable
class MetosColors extends ThemeExtension<MetosColors> {
  final Color brand; // primary actions, selected states, links, icons
  final Color brandInk; // text on brand-subtle, selected segment text
  final Color deep; // dock, hero, filled "Done" buttons
  final Color deepEnd; // hero gradient end
  final Color onDeep; // text on deep
  final Color onDeepMuted;
  final Color ctaStart; // main call to action gradient
  final Color ctaEnd;
  final Color ctaInk;
  final Color brandSubtle; // selected / changed rows
  final Color brandTint; // icon tiles, chips "OK"
  final Color page;
  final Color surface;
  final Color surfaceMuted; // summary rows, insets, back pill
  final Color text;
  final Color text2;
  final Color textMuted;
  final Color textTertiary;
  final Color border;
  final Color borderSubtle; // dividers inside cards and lists
  final Color borderStrong; // inputs, empty checkboxes
  final Color track; // segmented control track
  final Color warmTint; // attention / weak signal / battery low
  final Color warmInk;
  final Color warmIcon;
  final Color waterTint; // water, forecast, network
  final Color waterInk;
  final Color neutralTint; // neutral info, "Demo" tag
  final Color neutralInk;
  final Color errorTint; // errors only
  final Color errorInk;
  final Color selected; // the selected item where brand-subtle is too quiet (radar name)
  final Color onSelected;
  final Color otherDot; // non-METOS devices in the radar (neutral, blue-grey in dark)
  final Color segActive; // active segment of a segmented control

  const MetosColors({
    required this.brand,
    required this.brandInk,
    required this.deep,
    required this.deepEnd,
    required this.onDeep,
    required this.onDeepMuted,
    required this.ctaStart,
    required this.ctaEnd,
    required this.ctaInk,
    required this.brandSubtle,
    required this.brandTint,
    required this.page,
    required this.surface,
    required this.surfaceMuted,
    required this.text,
    required this.text2,
    required this.textMuted,
    required this.textTertiary,
    required this.border,
    required this.borderSubtle,
    required this.borderStrong,
    required this.track,
    required this.warmTint,
    required this.warmInk,
    required this.warmIcon,
    required this.waterTint,
    required this.waterInk,
    required this.neutralTint,
    required this.neutralInk,
    required this.errorTint,
    required this.errorInk,
    required this.selected,
    required this.onSelected,
    required this.otherDot,
    required this.segActive,
  });

  static const light = MetosColors(
    brand: Color(0xFF00855F),
    brandInk: Color(0xFF004532),
    deep: Color(0xFF0B634C),
    deepEnd: Color(0xFF0E7A5C),
    onDeep: Color(0xFFFFFFFF),
    onDeepMuted: Color(0xFFCFEBDF),
    ctaStart: Color(0xFF00855F), // METOS green
    ctaEnd: Color(0xFF0B634C),
    ctaInk: Color(0xFFFFFFFF),
    brandSubtle: Color(0xFFF3FAF7),
    brandTint: Color(0xFFE3F4EE),
    page: Color(0xFFF6F7F6),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFF4F6F4),
    text: Color(0xFF171717),
    text2: Color(0xFF404040),
    textMuted: Color(0xFF6B7570),
    textTertiary: Color(0xFF9AA39E),
    border: Color(0xFFE3E6E3),
    borderSubtle: Color(0xFFEEF0EE),
    borderStrong: Color(0xFFDADFDB),
    track: Color(0xFFD9DED9),
    warmTint: Color(0xFFFCE8D9),
    warmInk: Color(0xFF9A3F0B),
    warmIcon: Color(0xFFE8762C),
    waterTint: Color(0xFFE4F1F8),
    waterInk: Color(0xFF2B7BB0),
    neutralTint: Color(0xFFEEF1F7),
    neutralInk: Color(0xFF4A5A7A),
    errorTint: Color(0xFFFDECEA),
    errorInk: Color(0xFFB42318),
    selected: Color(0xFF0B634C),
    onSelected: Color(0xFFFFFFFF),
    otherDot: Color(0xFF9AA39E),
    segActive: Color(0xFFFFFFFF),
  );

  // Dark: neutral charcoal surfaces, so colour keeps its meaning as in
  // light mode. Green is the brand and "selected / OK", orange is
  // attention, blue is water and neutral info, red only errors. Inks are
  // checked for WCAG AA (4.5:1) on `surface`.
  static const dark = MetosColors(
    brand: Color(0xFF34B386), // 6.6:1 on surface
    brandInk: Color(0xFF86DDBA),
    deep: Color(0xFF0B634C),
    deepEnd: Color(0xFF0E7A5C),
    onDeep: Color(0xFFFFFFFF),
    onDeepMuted: Color(0xFFCFEBDF),
    ctaStart: Color(0xFF00855F), // METOS green
    ctaEnd: Color(0xFF0B634C),
    ctaInk: Color(0xFFFFFFFF),
    brandSubtle: Color(0xFF15281F),
    brandTint: Color(0xFF183A2D),
    page: Color(0xFF0F1113),
    surface: Color(0xFF181B1D),
    surfaceMuted: Color(0xFF202427),
    text: Color(0xFFECEFEE),
    text2: Color(0xFFC5CBC8),
    textMuted: Color(0xFF9BA3A0),
    textTertiary: Color(0xFF737C79),
    border: Color(0xFF2B3033),
    borderSubtle: Color(0xFF23272A),
    borderStrong: Color(0xFF3B4245),
    track: Color(0xFF272B2E),
    warmTint: Color(0xFF3B2516),
    warmInk: Color(0xFFF5B98F),
    warmIcon: Color(0xFFF08A45),
    waterTint: Color(0xFF142A3B),
    waterInk: Color(0xFF8CC3E8),
    neutralTint: Color(0xFF1F2634),
    neutralInk: Color(0xFFAAB8D6),
    errorTint: Color(0xFF3B1815),
    errorInk: Color(0xFFF4A39B),
    selected: Color(0xFF34B386), // bright green pill: stands out on charcoal
    onSelected: Color(0xFF07130E),
    otherDot: Color(0xFF7D8BA8), // blue-grey
    segActive: Color(0xFF3A4044),
  );

  @override
  MetosColors copyWith() => this;

  @override
  MetosColors lerp(ThemeExtension<MetosColors>? other, double t) =>
      (other is MetosColors && t >= 0.5) ? other : this;
}

/// Numbers that line up: readings, counts, dBm, IDs.
const kTabular = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);

/// Radii of the design language.
abstract final class McRadius {
  static const double sheet = 18;
  static const double card = 16;
  static const double bar = 14;
  static const double list = 14;
  static const double control = 10;
  static const double chip = 999;
}

/// The one soft shadow for bars and cards, and the stronger one for the dock.
const kCardShadow = [BoxShadow(color: Color(0x14000000), blurRadius: 3, offset: Offset(0, 1))];
const kDockShadow = [BoxShadow(color: Color(0x2E000000), blurRadius: 24, offset: Offset(0, 8))];

// ── Older constants (prototype names), kept for code that still uses them ────
const Color kMetosGreen = Color(0xFF00855F);
const Color kMetosGreenDark = Color(0xFF3AAA80);
const Color kMetosGreenLight = Color(0xFFE3F4EE);
const Color kColorGood = Color(0xFF00855F);
const Color kColorWarn = Color(0xFFE8762C);
const Color kColorBad = Color(0xFFB42318);
const Color kSurfaceLight = Color(0xFFFFFFFF);
const Color kBgLight = Color(0xFFF6F7F6);
const Color kBorderLight = Color(0xFFE3E6E3);
const Color kTextPrimaryLight = Color(0xFF171717);
const Color kTextMutedLight = Color(0xFF6B7570);
const Color kBadgeBgLight = Color(0xFFE3F4EE);
const Color kInactiveLight = Color(0xFFDADFDB);
const Color kSurfaceDark = Color(0xFF0D1F19);
const Color kBgDark = Color(0xFF081410);
const Color kBorderDark = Color(0xFF1D3A2F);
const Color kTextPrimaryDark = Color(0xFFD0EDE3);
const Color kTextMutedDark = Color(0xFF8FB5A3);
const Color kBadgeBgDark = Color(0xFF12352A);
const Color kInactiveDark = Color(0xFF2A4A3E);

/// Light/dark switch shared by all screens.
class ThemeNotifier extends ValueNotifier<ThemeMode> {
  ThemeNotifier() : super(ThemeMode.light);

  void toggle() => value = value == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;

  bool get isDark => value == ThemeMode.dark;
}

final themeNotifier = ThemeNotifier();

extension ThemeX on BuildContext {
  MetosColors get mc => Theme.of(this).extension<MetosColors>() ?? MetosColors.light;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get green => mc.brand;
  Color get textPrimary => mc.text;
  Color get textMuted => mc.textMuted;
  Color get border => mc.border;
}

// ── Value scales ──────────────────────────────────────────────────────────────

/// Below this the link is weak: shown in orange with "move closer".
const int kWeakRssi = -85;

// Signal colour: brand when good, orange when weak (red is for errors only).
Color signalColor(int pct, [MetosColors c = MetosColors.light]) => pct >= 30 ? c.brand : c.warmIcon;

// 6500 mV = 100 %, 6000 mV = 0 % (linear interpolation)
int batteryPercent(int mv) {
  const int maxMv = 6500;
  const int minMv = 6000;
  if (mv >= maxMv) return 100;
  if (mv <= minMv) return 0;
  return (((mv - minMv) / (maxMv - minMv)) * 100).round();
}

Color batteryColor(int pct) => pct >= 25 ? kColorGood : kColorWarn;

// 0 mV = 0 %, 9000 mV = 100 %
int solarPercent(int mv) {
  const int maxMv = 9000;
  if (mv <= 0) return 0;
  if (mv >= maxMv) return 100;
  return ((mv / maxMv) * 100).round();
}

Color solarColor(int pct) => pct >= 30 ? kColorGood : kColorWarn;

// -50 dBm = 100 %, -100 dBm = 0 %
int rssiToPercent(int rssi) {
  if (rssi >= -50) return 100;
  if (rssi <= -100) return 0;
  return ((rssi + 100) * 2).clamp(0, 100);
}

// ── ThemeData ─────────────────────────────────────────────────────────────────

ThemeData _theme(MetosColors c, Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: c.brand, brightness: b).copyWith(
    primary: c.brand,
    onPrimary: Colors.white,
    surface: c.surface,
    onSurface: c.text,
    error: c.errorInk,
    outline: c.borderStrong,
    outlineVariant: c.border,
  );
  OutlineInputBorder border(Color color, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(McRadius.control), borderSide: BorderSide(color: color, width: w));
  return ThemeData(
    useMaterial3: true,
    brightness: b,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: c.page,
    extensions: [c],
    dividerColor: c.borderSubtle,
    splashFactory: InkRipple.splashFactory,
    textTheme: const TextTheme().apply(bodyColor: c.text, displayColor: c.text),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.deep,
        foregroundColor: c.onDeep,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: const Size(44, 44),
        side: BorderSide(color: c.border),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.brand,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: border(c.borderStrong),
      enabledBorder: border(c.borderStrong),
      focusedBorder: border(c.brand, 2),
      errorBorder: border(c.errorInk),
      focusedErrorBorder: border(c.errorInk, 2),
      labelStyle: TextStyle(color: c.text2, fontWeight: FontWeight.w600, fontSize: 13),
      hintStyle: TextStyle(color: c.textTertiary),
      helperStyle: TextStyle(color: c.textMuted, fontSize: 12.5),
      errorStyle: TextStyle(color: c.errorInk, fontSize: 12.5),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => Colors.white),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.brand : c.borderStrong),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(McRadius.sheet)),
      titleTextStyle: TextStyle(fontFamily: 'Inter', fontSize: 18, fontWeight: FontWeight.w800, color: c.text),
      contentTextStyle: TextStyle(fontFamily: 'Inter', fontSize: 14.5, height: 1.45, color: c.text2),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(McRadius.sheet))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentTextStyle: const TextStyle(fontFamily: 'Inter', fontSize: 14, color: Colors.white),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.brand, linearTrackColor: c.borderSubtle),
  );
}

ThemeData lightTheme() => _theme(MetosColors.light, Brightness.light);
ThemeData darkTheme() => _theme(MetosColors.dark, Brightness.dark);
