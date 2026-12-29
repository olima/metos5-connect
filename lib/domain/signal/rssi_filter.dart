// Smoothing of noisy RSSI readings (signal analyzer, FR-11).
//
// Two stages:
//  1. median of the last [medianWindow] raw values  -> removes single spikes
//     (body shadowing, reflections, channel hopping between 37/38/39)
//  2. one-dimensional Kalman filter                -> smooth estimate that still
//     follows a technician walking towards/away from the station
//
// Pure Dart, unit-tested in test/rssi_filter_test.dart.

import 'dart:math' as math;

class RssiStats {
  final double mean;
  final double stdDev;
  final int min;
  final int max;
  final int count;

  const RssiStats(this.mean, this.stdDev, this.min, this.max, this.count);

  static const empty = RssiStats(0, 0, 0, 0, 0);
}

class RssiFilter {
  final int medianWindow;
  final int statsWindow;

  /// Process noise (dB² per sample): how fast the true value may change.
  final double processNoise;

  /// Measurement noise (dB²): typical BLE RSSI scatter is 2–4 dB (σ).
  final double measurementNoise;

  final List<int> _recent = [];
  final List<int> _stats = [];
  double? _x; // estimate (dBm)
  double _p = 0; // estimate variance

  RssiFilter({
    this.medianWindow = 5,
    this.statsWindow = 20,
    this.processNoise = 0.5,
    this.measurementNoise = 9,
  });

  /// Filtered value in dBm, null before the first sample.
  double? get value => _x;

  /// Standard deviation of the estimate itself (dB).
  double get estimateStdDev => math.sqrt(_p);

  int get sampleCount => _stats.length;

  /// Adds a raw reading and returns the new filtered value.
  double add(int rssi) {
    _recent.add(rssi);
    if (_recent.length > medianWindow) _recent.removeAt(0);
    _stats.add(rssi);
    if (_stats.length > statsWindow) _stats.removeAt(0);

    final z = _median(_recent);
    final x = _x;
    if (x == null) {
      _x = z;
      _p = measurementNoise;
    } else {
      final p = _p + processNoise; // predict
      final k = p / (p + measurementNoise); // gain
      _x = x + k * (z - x); // update
      _p = (1 - k) * p;
    }
    return _x!;
  }

  /// Statistics of the last [statsWindow] raw readings.
  RssiStats get stats {
    if (_stats.isEmpty) return RssiStats.empty;
    final n = _stats.length;
    final mean = _stats.reduce((a, b) => a + b) / n;
    final variance =
        n < 2 ? 0.0 : _stats.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) / (n - 1);
    return RssiStats(mean, math.sqrt(variance), _stats.reduce(math.min), _stats.reduce(math.max), n);
  }

  void reset() {
    _recent.clear();
    _stats.clear();
    _x = null;
    _p = 0;
  }

  static double _median(List<int> values) {
    final s = [...values]..sort();
    final m = s.length ~/ 2;
    return s.length.isOdd ? s[m].toDouble() : (s[m - 1] + s[m]) / 2;
  }
}
