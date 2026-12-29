// Station system information (GET_SYS_INFO), 104 bytes on the wire.
// Origin: author's prototype (prototype/utils/ble_protocol.dart).
// Change: a too short payload now throws instead of returning empty values.

import 'dart:typed_data';

class SysInfo {
  static const int minLength = 80;

  final int fwVersionHigh;
  final int fwVersionLow;
  final int hwVersionHigh;
  final int hwVersionLow;
  final int hwIdHigh;
  final int hwIdLow;
  final int deviceId;
  final int serialNumber;
  final String fwRevision;
  final String deviceDesc;
  final bool measRunning;
  final int measInterval;
  final int logInterval;
  final int transmitInterval;
  final bool gnssValid;
  final int latitude; // degrees * 1e7
  final int longitude; // degrees * 1e7
  final int altitude; // m

  const SysInfo({
    required this.fwVersionHigh,
    required this.fwVersionLow,
    required this.hwVersionHigh,
    required this.hwVersionLow,
    required this.hwIdHigh,
    required this.hwIdLow,
    required this.deviceId,
    required this.serialNumber,
    required this.fwRevision,
    required this.deviceDesc,
    required this.measRunning,
    required this.measInterval,
    required this.logInterval,
    required this.transmitInterval,
    required this.gnssValid,
    required this.latitude,
    required this.longitude,
    required this.altitude,
  });

  String get fwVersion => 'v$fwVersionHigh.${fwVersionLow.toString().padLeft(2, '0')}';
  String get hwVersion => (hwVersionHigh == 0 && hwVersionLow == 0)
      ? 'unknown'
      : 'v$hwVersionHigh.${hwVersionLow.toString().padLeft(2, '0')}';
  String get hwId =>
      '${hwIdHigh.toString().padLeft(2, '0')}-${hwIdLow.toString().padLeft(4, '0')}';

  /// The serial number is shown as the 8 hex digits printed on the station label.
  String get serial => serialNumber.toRadixString(16).toUpperCase().padLeft(8, '0');

  factory SysInfo.fromBytes(Uint8List bytes) {
    if (bytes.length < minLength) {
      throw FormatException('System info: only ${bytes.length} bytes');
    }
    final bd = ByteData.sublistView(bytes);
    var o = 0;
    int u8() => bytes[o++];
    int u16() {
      final v = bd.getUint16(o, Endian.little);
      o += 2;
      return v;
    }

    int u32() {
      final v = bd.getUint32(o, Endian.little);
      o += 4;
      return v;
    }

    int i32() {
      if (o + 4 > bytes.length) return 0;
      final v = bd.getInt32(o, Endian.little);
      o += 4;
      return v;
    }

    String str(int len) {
      final s = String.fromCharCodes(bytes.sublist(o, o + len).takeWhile((b) => b != 0));
      o += len;
      return s;
    }

    final fwH = u8(), fwL = u8(), hwH = u8(), hwL = u8();
    final hwIdHigh = u16();
    final hwIdLow = u32();
    final deviceId = u32();
    final serial = u32();
    final rev = str(22);
    final desc = str(38);
    final running = u8() == 1;
    final measInt = u32();
    final logInt = u32();
    final txInt = u32();
    final lat = i32();
    final lon = i32();
    final alt = i32();
    final gnss = o < bytes.length ? u8() == 1 : false;

    return SysInfo(
      fwVersionHigh: fwH,
      fwVersionLow: fwL,
      hwVersionHigh: hwH,
      hwVersionLow: hwL,
      hwIdHigh: hwIdHigh,
      hwIdLow: hwIdLow,
      deviceId: deviceId,
      serialNumber: serial,
      fwRevision: rev,
      deviceDesc: desc.trim(),
      measRunning: running,
      measInterval: measInt,
      logInterval: logInt,
      transmitInterval: txInt,
      gnssValid: gnss,
      latitude: lat,
      longitude: lon,
      altitude: alt,
    );
  }

  Uint8List toBytes() {
    final bd = ByteData(104);
    var o = 0;
    void u8(int v) => bd.setUint8(o++, v);
    void u16(int v) {
      bd.setUint16(o, v, Endian.little);
      o += 2;
    }

    void u32(int v) {
      bd.setUint32(o, v, Endian.little);
      o += 4;
    }

    void i32(int v) {
      bd.setInt32(o, v, Endian.little);
      o += 4;
    }

    void str(String s, int len) {
      final cu = s.codeUnits.take(len - 1).toList();
      for (var i = 0; i < len; i++) {
        bd.setUint8(o + i, i < cu.length ? cu[i] : 0);
      }
      o += len;
    }

    u8(fwVersionHigh);
    u8(fwVersionLow);
    u8(hwVersionHigh);
    u8(hwVersionLow);
    u16(hwIdHigh);
    u32(hwIdLow);
    u32(deviceId);
    u32(serialNumber);
    str(fwRevision, 22);
    str(deviceDesc, 38);
    u8(measRunning ? 1 : 0);
    u32(measInterval);
    u32(logInterval);
    u32(transmitInterval);
    i32(latitude);
    i32(longitude);
    i32(altitude);
    u8(gnssValid ? 1 : 0);
    return bd.buffer.asUint8List();
  }
}
