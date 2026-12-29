// Sensor list and sensor test models.
// Byte layouts mirror BLE_SensorInfo_t / BLE_SensorMeas_t of the firmware.
// Origin: author's prototype (prototype/utils/ble_protocol.dart), unchanged
// except for the removed Flutter imports.

import 'dart:typed_data';

/// Bit field of the values a sensor provides.
class SensorAttributes {
  final int raw;
  const SensorAttributes(this.raw);

  bool get hasLast => (raw & 0x01) != 0; // Last measured value
  bool get hasSum => (raw & 0x02) != 0; // Sum
  bool get hasAvg => (raw & 0x04) != 0; // Average
  bool get hasMin => (raw & 0x08) != 0; // Minimum
  bool get hasMax => (raw & 0x10) != 0; // Maximum
  bool get hasTime => (raw & 0x20) != 0; // Time interval
  bool get hasUser => (raw & 0x40) != 0; // User defined
  bool get hasAdir => (raw & 0x80) != 0; // Average direction

  /// Compact label, e.g. "AVG MIN MAX".
  String get label {
    final parts = <String>[];
    if (hasLast) parts.add('LAST');
    if (hasSum) parts.add('SUM');
    if (hasAvg) parts.add('AVG');
    if (hasMin) parts.add('MIN');
    if (hasMax) parts.add('MAX');
    if (hasTime) parts.add('TIME');
    if (hasAdir) parts.add('ADIR');
    return parts.join(' ');
  }
}

String _cString(Uint8List bytes, int start, int length) =>
    String.fromCharCodes(bytes.sublist(start, start + length).takeWhile((b) => b != 0));

/// One configured sensor (GET_SENSOR_LIST).
class SensorInfo {
  final int channel;
  final int sensCode;
  final String shortName;
  final String unit;
  final int valSize;
  final bool isNegative;
  final SensorAttributes attributes;

  const SensorInfo({
    required this.channel,
    required this.sensCode,
    required this.shortName,
    required this.unit,
    required this.valSize,
    required this.isNegative,
    required this.attributes,
  });

  /// sizeof(BLE_SensorInfo_t) = 24 bytes
  static const int stride = 24;

  /// Byte 0 = sensor count, followed by [stride] bytes per sensor.
  static List<SensorInfo> listFromBytes(Uint8List bytes) {
    if (bytes.isEmpty) return [];
    final count = bytes[0];
    final result = <SensorInfo>[];
    var o = 1;
    for (var i = 0; i < count; i++) {
      if (o + stride > bytes.length) break;
      result.add(SensorInfo(
        channel: bytes[o] | (bytes[o + 1] << 8),
        sensCode: bytes[o + 2] | (bytes[o + 3] << 8),
        shortName: _cString(bytes, o + 4, 6),
        unit: _cString(bytes, o + 10, 11),
        valSize: bytes[o + 21],
        isNegative: bytes[o + 22] != 0,
        attributes: SensorAttributes(bytes[o + 23]),
      ));
      o += stride;
    }
    return result;
  }

  Uint8List toBytes() {
    final b = Uint8List(stride);
    b[0] = channel & 0xFF;
    b[1] = (channel >> 8) & 0xFF;
    b[2] = sensCode & 0xFF;
    b[3] = (sensCode >> 8) & 0xFF;
    b.setRange(4, 4 + shortName.length.clamp(0, 5), shortName.codeUnits);
    b.setRange(10, 10 + unit.length.clamp(0, 10), unit.codeUnits);
    b[21] = valSize;
    b[22] = isNegative ? 1 : 0;
    b[23] = attributes.raw;
    return b;
  }

  static Uint8List listToBytes(List<SensorInfo> sensors) {
    final b = BytesBuilder()..addByte(sensors.length);
    for (final s in sensors) {
      b.add(s.toBytes());
    }
    return b.toBytes();
  }
}

/// Value type labels (index = valueType of [SensorMeas]).
const List<String> kValueTypeLabel = ['LAST', 'SUM', 'AVG', 'MIN', 'MAX', 'TIME'];

/// One measured value of the sensor test (SENSOR_TEST).
class SensorMeas {
  final int channel;
  final int sensCode;
  final int status; // 0=OK 1=unavailable 2=error
  final int rawValue; // raw value from firmware
  final int valueType; // 0=LAST 1=SUM 2=AVG 3=MIN 4=MAX 5=TIME
  final String shortName; // e.g. "BATTR"
  final String unit; // e.g. "mV"
  final int divFactor;

  const SensorMeas({
    required this.channel,
    required this.sensCode,
    required this.status,
    required this.rawValue,
    required this.valueType,
    required this.shortName,
    required this.unit,
    this.divFactor = 1,
  });

  bool get isOk => status == 0;

  /// Value with the division factor applied.
  double get value => rawValue / (divFactor < 1 ? 1 : divFactor);

  /// sizeof(BLE_SensorMeas_t) = 27 + 2 (divFactor) = 29 bytes
  static const int stride = 29;

  static List<SensorMeas> listFromBytes(Uint8List bytes) {
    if (bytes.isEmpty) return [];
    final count = bytes[0];
    final result = <SensorMeas>[];
    var o = 1;
    for (var i = 0; i < count; i++) {
      if (o + stride > bytes.length) break;
      final bd = ByteData.sublistView(bytes, o, o + stride);
      final divFactor = bd.getUint16(27, Endian.little);
      result.add(SensorMeas(
        channel: bd.getUint16(0, Endian.little),
        sensCode: bd.getUint16(2, Endian.little),
        status: bytes[o + 4],
        rawValue: bd.getInt32(5, Endian.little),
        valueType: bytes[o + 9],
        shortName: _cString(bytes, o + 10, 6),
        unit: _cString(bytes, o + 16, 11),
        divFactor: divFactor == 0 ? 1 : divFactor,
      ));
      o += stride;
    }
    return result;
  }

  Uint8List toBytes() {
    final bd = ByteData(stride);
    bd.setUint16(0, channel, Endian.little);
    bd.setUint16(2, sensCode, Endian.little);
    bd.setUint8(4, status);
    bd.setInt32(5, rawValue, Endian.little);
    bd.setUint8(9, valueType);
    final b = bd.buffer.asUint8List();
    b.setRange(10, 10 + shortName.length.clamp(0, 5), shortName.codeUnits);
    b.setRange(16, 16 + unit.length.clamp(0, 10), unit.codeUnits);
    bd.setUint16(27, divFactor, Endian.little);
    return b;
  }

  static Uint8List listToBytes(List<SensorMeas> list) {
    final b = BytesBuilder()..addByte(list.length);
    for (final m in list) {
      b.add(m.toBytes());
    }
    return b.toBytes();
  }
}
