// How sensor values are written on screen.

import '../../domain/models/models.dart';

/// Friendly names for the sensors every METOS 5 has; others keep the short
/// name from the device's sensor list.
String sensorLabel(int sensCode, String shortName) => switch (sensCode) {
      0x0007 => 'Battery',
      0x001E => 'Solar panel',
      _ => shortName.isNotEmpty ? shortName : 'Sensor 0x${sensCode.toRadixString(16).toUpperCase()}',
    };

bool isPowerSensor(int sensCode) => sensCode == 0x0007 || sensCode == 0x001E;

/// Value with its unit, e.g. "6.28 V", "21.4 °C", "64 %". Millivolts from
/// 1000 mV on are written in volts.
String formatMeas(SensorMeas m) {
  final div = m.divFactor < 1 ? 1 : m.divFactor;
  var value = m.rawValue / div;
  var decimals = 0;
  for (var d = div; d >= 10; d ~/= 10) {
    decimals++;
  }
  var unit = m.unit.trim();
  if (unit == 'mV' && value.abs() >= 1000) {
    value /= 1000;
    unit = 'V';
    decimals = 2;
  }
  final text = value.toStringAsFixed(decimals);
  return unit.isEmpty ? text : '$text $unit';
}
