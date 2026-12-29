import 'dart:typed_data';

/// Answer of NEW_SENS_CFG (0x0E -> 0x89): the station rebuilt its sensor map
/// (the list of configured sensors and their channels, terminal menu option 8).
///
/// Payload (6 bytes): `[restored u8][sensorCount u8][pendingRecords u32 LE]`
///  * restored = 1: the new map equals the stored one, nothing changed.
///  * restored = 0: a new map was saved and the data memory was reset; the
///    [pendingRecords] that were not uploaded yet are discarded.
class SensorMapResult {
  static const length = 6;

  final bool unchanged;
  final int sensorCount;

  /// Records not uploaded yet when the rebuild started.
  final int pendingRecords;

  const SensorMapResult({
    required this.unchanged,
    required this.sensorCount,
    required this.pendingRecords,
  });

  /// Records that were lost because the map changed.
  int get discardedRecords => unchanged ? 0 : pendingRecords;

  factory SensorMapResult.fromBytes(Uint8List b) {
    if (b.length < length) {
      throw FormatException('sensor map result: ${b.length} bytes, expected $length');
    }
    final bd = ByteData.sublistView(b);
    return SensorMapResult(
      unchanged: b[0] == 1,
      sensorCount: b[1],
      pendingRecords: bd.getUint32(2, Endian.little),
    );
  }

  Uint8List toBytes() {
    final b = Uint8List(length);
    b[0] = unchanged ? 1 : 0;
    b[1] = sensorCount;
    ByteData.sublistView(b).setUint32(2, pendingRecords, Endian.little);
    return b;
  }
}
