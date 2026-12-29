// Signal analyzer maths: RSSI filter and distance estimation (FR-11, NFR-09).

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:metos_connect/domain/signal/distance_estimator.dart';
import 'package:metos_connect/domain/signal/rssi_filter.dart';

void main() {
  group('RssiFilter', () {
    test('first sample is taken as it is', () {
      final f = RssiFilter();
      expect(f.add(-70), -70);
    });

    test('a single spike is suppressed by the median stage', () {
      final f = RssiFilter();
      for (var i = 0; i < 10; i++) {
        f.add(-70);
      }
      final v = f.add(-40); // reflection / phone turned towards the station
      expect(v, closeTo(-70, 0.5));
    });

    test('converges to a new level after a real change', () {
      final f = RssiFilter();
      for (var i = 0; i < 10; i++) {
        f.add(-80);
      }
      double v = 0;
      for (var i = 0; i < 20; i++) {
        v = f.add(-60);
      }
      expect(v, closeTo(-60, 1.5));
    });

    test('reduces noise: filtered scatter is much smaller than raw scatter', () {
      final rnd = math.Random(1);
      final f = RssiFilter();
      final raw = <double>[];
      final out = <double>[];
      for (var i = 0; i < 200; i++) {
        final noise = (rnd.nextDouble() - 0.5) * 12; // ±6 dB, σ ≈ 3.5 dB
        final r = (-70 + noise).round();
        final v = f.add(r);
        if (i > 20) {
          raw.add(r.toDouble());
          out.add(v);
        }
      }
      double sd(List<double> l) {
        final m = l.reduce((a, b) => a + b) / l.length;
        return math.sqrt(l.map((v) => (v - m) * (v - m)).reduce((a, b) => a + b) / l.length);
      }

      final mean = out.reduce((a, b) => a + b) / out.length;
      expect(mean, closeTo(-70, 1.5));
      expect(sd(out), lessThan(sd(raw) * 0.75));
    });

    test('statistics over the window', () {
      final f = RssiFilter(statsWindow: 4);
      for (final v in [-60, -62, -64, -66, -68]) {
        f.add(v);
      }
      final s = f.stats;
      expect(s.count, 4);
      expect(s.min, -68);
      expect(s.max, -62);
      expect(s.mean, -65);
    });

    test('reset clears everything', () {
      final f = RssiFilter()..add(-50);
      f.reset();
      expect(f.value, isNull);
      expect(f.stats.count, 0);
    });
  });

  group('DistanceEstimator', () {
    const e = DistanceEstimator(rssiAt1m: -60, exponent: 2.0);

    test('RSSI at 1 m gives 1 m', () {
      expect(e.distance(-60), closeTo(1.0, 1e-9));
    });

    test('every 20 dB is a factor 10 with n = 2', () {
      expect(e.distance(-80), closeTo(10, 1e-9));
      expect(e.distance(-100), closeTo(100, 1e-9));
    });

    test('a larger exponent gives a shorter distance for the same RSSI', () {
      const obstructed = DistanceEstimator(rssiAt1m: -60, exponent: 3.0);
      expect(obstructed.distance(-90), closeTo(10, 1e-9));
      expect(obstructed.distance(-90), lessThan(e.distance(-90)));
    });

    test('the range contains the estimate and widens with the scatter', () {
      final narrow = e.estimate(-75, sigma: 2);
      final wide = e.estimate(-75, sigma: 6);
      expect(narrow.minMeters, lessThan(narrow.meters));
      expect(narrow.maxMeters, greaterThan(narrow.meters));
      expect(wide.maxMeters - wide.minMeters, greaterThan(narrow.maxMeters - narrow.minMeters));
    });

    test('a minimum scatter is always applied', () {
      final r = e.estimate(-70, sigma: 0);
      expect(r.maxMeters, greaterThan(r.minMeters));
    });

    test('proximity zones', () {
      expect(DistanceEstimator.zoneFor(0.3), ProximityZone.immediate);
      expect(DistanceEstimator.zoneFor(2), ProximityZone.near);
      expect(DistanceEstimator.zoneFor(5), ProximityZone.medium);
      expect(DistanceEstimator.zoneFor(25), ProximityZone.far);
    });

    test('result is limited to a sensible range', () {
      expect(e.distance(-150), DistanceEstimator.maxRangeMeters);
      expect(e.distance(10), 0.01);
    });

    test('path loss exponent from a reference measurement', () {
      // 25 dB less at 10 m than at 1 m -> n = 2.5
      final n = DistanceEstimator.exponentFromReference(
          rssiAt1m: -60, rssiAtDistance: -85, meters: 10);
      expect(n, closeTo(2.5, 1e-9));
      expect(() => DistanceEstimator.exponentFromReference(
              rssiAt1m: -60, rssiAtDistance: -60, meters: 1),
          throwsArgumentError);
    });

    test('environment presets', () {
      expect(SignalEnvironment.openField.exponent, 2.0);
      final v = DistanceEstimator.forEnvironment(SignalEnvironment.vegetation, rssiAt1m: -60);
      expect(v.distance(-85), closeTo(10, 1e-9));
    });
  });
}
