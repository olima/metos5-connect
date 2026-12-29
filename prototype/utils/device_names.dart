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