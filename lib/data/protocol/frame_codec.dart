// METOS 5 BLE frame codec — pure Dart (no Flutter, no BLE plugin), so it can
// be unit-tested on any machine.
//
// Frame layout (identical on app and firmware side):
//   cmd(1) | seq(1) | len(1) | chk(1) | frag_n(1) | frag_t(1) | payload(len)
//   chk = cmd ^ seq ^ len
//
// Origin: the encoder/assembler of the author's 2026 prototype
// (prototype/utils/ble_protocol.dart), rewritten during the BLE spike
// (Dec 2026) with stricter validation.

import 'dart:typed_data';

/// One complete (re-assembled) message.
class Frame {
  final int cmd;
  final int seq;
  final Uint8List payload;

  const Frame(this.cmd, this.seq, this.payload);

  @override
  String toString() =>
      'Frame(cmd=0x${cmd.toRadixString(16)}, seq=$seq, ${payload.length} bytes)';
}

class FrameCodec {
  static const int headerSize = 6;

  /// The length field is one byte, so a fragment carries at most 255 bytes.
  static const int maxPayloadPerFragment = 255;

  /// Largest fragment the firmware has been tested with (MTU 223 in the
  /// prototype, 247 in the spike: 247 - 3 - 6 = 238, but 214 is the tested limit).
  static const int maxTestedChunk = 214;

  static int checksum(int cmd, int seq, int len) => (cmd ^ seq ^ len) & 0xFF;

  /// Largest payload per fragment for a negotiated ATT MTU
  /// (ATT write overhead is 3 bytes, our header is 6 bytes).
  static int chunkSizeForMtu(int mtu) {
    final size = mtu - 3 - headerSize;
    if (size < 1) return 1;
    if (size > maxTestedChunk) return maxTestedChunk;
    return size;
  }

  /// Splits [payload] into one or more frames ready to be written.
  static List<Uint8List> encode(int cmd, int seq, Uint8List payload,
      {int chunkSize = maxTestedChunk}) {
    if (chunkSize < 1 || chunkSize > maxPayloadPerFragment) {
      throw ArgumentError.value(chunkSize, 'chunkSize');
    }
    final total =
        payload.isEmpty ? 1 : (payload.length + chunkSize - 1) ~/ chunkSize;
    if (total > 255) {
      throw ArgumentError('Payload too large: ${payload.length} bytes');
    }
    final frames = <Uint8List>[];
    for (var n = 0; n < total; n++) {
      final start = n * chunkSize;
      final end = payload.isEmpty
          ? 0
          : (start + chunkSize > payload.length ? payload.length : start + chunkSize);
      final chunk = payload.isEmpty ? Uint8List(0) : payload.sublist(start, end);
      final b = BytesBuilder()
        ..addByte(cmd & 0xFF)
        ..addByte(seq & 0xFF)
        ..addByte(chunk.length)
        ..addByte(checksum(cmd, seq, chunk.length))
        ..addByte(n)
        ..addByte(total)
        ..add(chunk);
      frames.add(b.toBytes());
    }
    return frames;
  }
}

/// Re-assembles fragmented notifications into complete frames.
///
/// Compared with the prototype it also
///  - rejects frames whose length field does not match the data,
///  - ignores duplicate fragments,
///  - drops incomplete messages after [fragmentTimeout].
class FrameAssembler {
  final Duration fragmentTimeout;
  final Map<int, _Pending> _pending = {};

  /// A full sensor test (up to 100 values, ~26 fragments of 108 bytes with
  /// 100 ms pauses) takes a few seconds; 20 s leaves room for slow links.
  FrameAssembler({this.fragmentTimeout = const Duration(seconds: 20)});

  /// Returns a complete frame, or null while fragments are still missing.
  /// Throws [FormatException] for an invalid header.
  Frame? add(List<int> data, {DateTime? now}) {
    final t = now ?? DateTime.now();
    _pending.removeWhere((_, p) => t.difference(p.started) > fragmentTimeout);

    if (data.length < FrameCodec.headerSize) {
      throw FormatException('Frame too short: ${data.length} bytes');
    }
    final cmd = data[0], seq = data[1], len = data[2], chk = data[3];
    final fragN = data[4], fragT = data[5];

    if (FrameCodec.checksum(cmd, seq, len) != chk) {
      throw FormatException('Invalid checksum (cmd=0x${cmd.toRadixString(16)})');
    }
    if (data.length < FrameCodec.headerSize + len) {
      throw FormatException(
          'Length field $len but only ${data.length - FrameCodec.headerSize} payload bytes');
    }
    if (fragT == 0 || fragN >= fragT) {
      throw FormatException('Invalid fragment index $fragN/$fragT');
    }

    final payload = Uint8List.fromList(
        data.sublist(FrameCodec.headerSize, FrameCodec.headerSize + len));
    if (fragT == 1) return Frame(cmd, seq, payload);

    final key = (cmd << 8) | seq;
    final p = _pending.putIfAbsent(key, () => _Pending(fragT, t));
    p.parts[fragN] = payload; // a duplicate simply overwrites the same index
    if (p.parts.length < p.total) return null;

    _pending.remove(key);
    final b = BytesBuilder();
    for (var i = 0; i < p.total; i++) {
      b.add(p.parts[i]!);
    }
    return Frame(cmd, seq, b.toBytes());
  }

  int get pendingMessages => _pending.length;

  void clear() => _pending.clear();
}

class _Pending {
  final int total;
  final DateTime started;
  final Map<int, Uint8List> parts = {};
  _Pending(this.total, this.started);
}

String hexBytes(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join(' ').toUpperCase();
