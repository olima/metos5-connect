import 'package:flutter/material.dart';

// ── Brand color ───────────────────────────────────────────────────────────────
const Color kMetosGreen       = Color(0xFF0a876a);
const Color kMetosGreenDark   = Color(0xFF3aaa80);  // lighter for dark mode
const Color kMetosGreenLight  = Color(0xFFe6f5f0);  // soft bg for badges

// ── Semantic colors ───────────────────────────────────────────────────────────
const Color kColorGood        = Color(0xFF0a876a);
const Color kColorWarn        = Color(0xFFe6a817);
const Color kColorBad         = Color(0xFFd93a3a);

// ── Light theme surfaces ──────────────────────────────────────────────────────
const Color kSurfaceLight     = Color(0xFFffffff);
const Color kBgLight          = Color(0xFFf4f6f5);
const Color kBorderLight      = Color(0xFFe8ebe9);
const Color kTextPrimaryLight = Color(0xFF111111);
const Color kTextMutedLight   = Color(0xFFbbbbbb);
const Color kBadgeBgLight     = Color(0xFFeaf4ef);
const Color kInactiveLight    = Color(0xFFe0e0e0);

// ── Dark theme surfaces ───────────────────────────────────────────────────────
const Color kSurfaceDark      = Color(0xFF0d1f19);
const Color kBgDark           = Color(0xFF081410);
const Color kBorderDark       = Color(0xFF122a1e);
const Color kTextPrimaryDark  = Color(0xFFd0ede3);
const Color kTextMutedDark    = Color(0xFF2a5a40);
const Color kBadgeBgDark      = Color(0xFF081f15);
const Color kInactiveDark     = Color(0xFF1a3a2a);

// ── Signal color scale (BLE RSSI %) ──────────────────────────────────────────
Color signalColor(int pct) {
  if (pct >= 60) return kColorGood;
  if (pct >= 35) return kColorWarn;
  return kColorBad;
}

// ── Battery color scale ───────────────────────────────────────────────────────
// 6500mV = 100%, 6000mV = 20% (linear interpolation)
int batteryPercent(int mv) {
  const int maxMv = 6500;
  const int minMv = 6000;
  if (mv >= maxMv) return 100;
  if (mv <= minMv) return 0;
  return (((mv - minMv) / (maxMv - minMv)) * 100).round();
}

Color batteryColor(int pct) {
  if (pct >= 40) return kColorGood;
  if (pct >= 25) return kColorWarn;
  return kColorBad;
}

// ── Solar panel color scale ───────────────────────────────────────────────────
// 0mV = 0%, 9000mV = 100%
int solarPercent(int mv) {
  const int maxMv = 9000;
  if (mv <= 0) return 0;
  if (mv >= maxMv) return 100;
  return ((mv / maxMv) * 100).round();
}

Color solarColor(int pct) {
  if (pct >= 60) return kColorGood;
  if (pct >= 30) return kColorWarn;
  return kColorBad;
}

// ── RSSI dBm → percent conversion ────────────────────────────────────────────
// -50 dBm = 100%, -100 dBm = 0%
int rssiToPercent(int rssi) {
  if (rssi >= -50) return 100;
  if (rssi <= -100) return 0;
  return ((rssi + 100) * 2).clamp(0, 100);
}

// ── ThemeData ─────────────────────────────────────────────────────────────────
ThemeData lightTheme() {
  return ThemeData(
    brightness: Brightness.light,
    scaffoldBackgroundColor: kBgLight,
    colorSchemeSeed: kMetosGreen,
    useMaterial3: true,
    appBarTheme: const AppBarTheme(
      backgroundColor: kMetosGreen,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      color: kSurfaceLight,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: kBorderLight, width: 0.5),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
    ),
  );
}

ThemeData darkTheme() {
  return ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: kBgDark,
    colorSchemeSeed: kMetosGreen,
    useMaterial3: true,
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF050e0b),
      foregroundColor: kMetosGreenDark,
      elevation: 0,
      centerTitle: true,
    ),
    cardTheme: CardThemeData(
      color: kSurfaceDark,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: kBorderDark, width: 0.5),
      ),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
    ),
  );
}