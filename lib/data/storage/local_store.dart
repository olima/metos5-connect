// Small key-value storage on the phone (shared_preferences).
//  * custom station names      — origin: author's prototype (utils/device_names.dart)
//  * RSSI calibration per station (signal analyzer)

import 'package:shared_preferences/shared_preferences.dart';

class DeviceNames {
  static const _prefix = 'device_name_';

  static Future<String?> getName(String deviceId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_prefix$deviceId');
  }

  static Future<void> setName(String deviceId, String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_prefix$deviceId', name);
  }

  static Future<void> removeName(String deviceId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefix$deviceId');
  }
}

class SignalCalibration {
  final double rssiAt1m;
  final double? exponent; // null = use the selected environment
  const SignalCalibration(this.rssiAt1m, [this.exponent]);
}

class CalibrationStore {
  static String _k(String id, String field) => 'rssi_cal_${field}_$id';

  static Future<SignalCalibration?> load(String deviceId) async {
    final prefs = await SharedPreferences.getInstance();
    final a = prefs.getDouble(_k(deviceId, 'a'));
    if (a == null) return null;
    return SignalCalibration(a, prefs.getDouble(_k(deviceId, 'n')));
  }

  static Future<void> save(String deviceId, SignalCalibration c) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_k(deviceId, 'a'), c.rssiAt1m);
    if (c.exponent == null) {
      await prefs.remove(_k(deviceId, 'n'));
    } else {
      await prefs.setDouble(_k(deviceId, 'n'), c.exponent!);
    }
  }

  static Future<void> clear(String deviceId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_k(deviceId, 'a'));
    await prefs.remove(_k(deviceId, 'n'));
  }
}
