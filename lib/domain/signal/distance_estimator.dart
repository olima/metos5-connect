// Distance estimation from RSSI (signal analyzer, FR-11 / NFR-09).
//
// Log-distance path loss model:
//
//   RSSI(d) = A - 10 · n · log10(d / 1 m)      =>   d = 10 ^ ((A - RSSI) / (10 · n))
//
//   A  = RSSI at 1 m (depends on the station's TX power and antenna; calibrated)
//   n  = path loss exponent (2.0 free space ... 3–4 with obstacles)
//
// RSSI scatters by several dB, so the app shows a distance RANGE computed from
// the filtered RSSI ± its standard deviation, and a coarse proximity zone.
// The estimate is a commissioning aid ("am I close enough / which station is
// it"), not a measurement instrument.
//
// Pure Dart, unit-tested in test/distance_estimator_test.dart.

import 'dart:math' as math;

enum SignalEnvironment {
  openField(2.0, 'Open field', 'Line of sight, no obstacles'),
  vegetation(2.5, 'Vegetation', 'Orchard, vineyard, crops, light obstacles'),
  obstructed(3.0, 'Obstructed', 'Buildings, walls, metal enclosures, vehicles');

  final double exponent;
  final String label;
  final String description;
  const SignalEnvironment(this.exponent, this.label, this.description);
}

enum ProximityZone {
  immediate('Immediate', '< 0.5 m'),
  near('Near', '0.5–3 m'),
  medium('Medium', '3–10 m'),
  far('Far', '> 10 m');

  final String label;
  final String range;
  const ProximityZone(this.label, this.range);
}

class DistanceEstimate {
  final double meters;
  final double minMeters;
  final double maxMeters;
  final ProximityZone zone;

  const DistanceEstimate(this.meters, this.minMeters, this.maxMeters, this.zone);
}

class DistanceEstimator {
  /// Typical RSSI at 1 m of a 0 dBm BLE module; replaced by calibration.
  static const double defaultRssiAt1m = -60;

  /// The calculation is not meaningful beyond this (noise floor of BLE).
  static const double maxRangeMeters = 100;

  final double rssiAt1m;
  final double exponent;

  const DistanceEstimator({this.rssiAt1m = defaultRssiAt1m, this.exponent = 2.0})
      : assert(exponent > 0);

  DistanceEstimator.forEnvironment(SignalEnvironment env, {double rssiAt1m = defaultRssiAt1m})
      : this(rssiAt1m: rssiAt1m, exponent: env.exponent);

  double distance(double rssi) {
    final d = math.pow(10, (rssiAt1m - rssi) / (10 * exponent)).toDouble();
    return d.clamp(0.01, maxRangeMeters);
  }

  /// Distance with an uncertainty range from the RSSI standard deviation
  /// (at least [minSigma] dB, because few samples underestimate the scatter).
  DistanceEstimate estimate(double rssi, {double sigma = 3, double minSigma = 2}) {
    final s = math.max(sigma, minSigma);
    final d = distance(rssi);
    return DistanceEstimate(d, distance(rssi + s), distance(rssi - s), zoneFor(d));
  }

  static ProximityZone zoneFor(double meters) {
    if (meters < 0.5) return ProximityZone.immediate;
    if (meters < 3) return ProximityZone.near;
    if (meters < 10) return ProximityZone.medium;
    return ProximityZone.far;
  }

  /// Path loss exponent from a second calibration point: the averaged RSSI
  /// measured at [meters] (> 1 m) with the same station.
  static double exponentFromReference(
      {required double rssiAt1m, required double rssiAtDistance, required double meters}) {
    if (meters <= 1) throw ArgumentError.value(meters, 'meters', 'must be > 1 m');
    final n = (rssiAt1m - rssiAtDistance) / (10 * math.log(meters) / math.ln10);
    return n.clamp(1.5, 5.0).toDouble();
  }
}
