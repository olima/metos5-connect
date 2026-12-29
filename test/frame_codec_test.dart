import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:metos_connect/data/protocol/frame_codec.dart';
import 'package:metos_connect/data/protocol/metos_commands.dart';

void main() {
  group('FrameCodec', () {
    test('empty payload gives one 6-byte frame with a valid checksum', () {
      final frames = FrameCodec.encode(MetosCmd.getSysInfo, 7, Uint8List(0));
      expect(frames, hasLength(1));
      expect(frames.first, [0x0C, 7, 0, 0x0C ^ 7 ^ 0, 0, 1]);
    });

    test('payload is split into fragments of chunkSize', () {
      final payload = Uint8List.fromList(List.generate(500, (i) => i & 0xFF));
      final frames = FrameCodec.encode(0x02, 1, payload, chunkSize: 214);
      expect(frames.map((f) => f[2]), [214, 214, 72]);
      expect(frames.map((f) => f[4]), [0, 1, 2]);
      expect(frames.every((f) => f[5] == 3), isTrue);
    });

    test('chunk size follows the MTU and is limited to the tested 214 bytes', () {
      expect(FrameCodec.chunkSizeForMtu(23), 14);
      expect(FrameCodec.chunkSizeForMtu(223), 214);
      expect(FrameCodec.chunkSizeForMtu(247), 214);
      expect(FrameCodec.chunkSizeForMtu(517), 214);
    });
  });

  group('FrameAssembler', () {
    test('round trip: encoded fragments are re-assembled', () {
      final payload = Uint8List.fromList(List.generate(300, (i) => (i * 7) & 0xFF));
      final a = FrameAssembler();
      Frame? result;
      for (final f in FrameCodec.encode(0x85, 3, payload, chunkSize: 100)) {
        result = a.add(f);
      }
      expect(result, isNotNull);
      expect(result!.cmd, 0x85);
      expect(result.payload, payload);
      expect(a.pendingMessages, 0);
    });

    test('fragments arriving out of order are sorted', () {
      final payload = Uint8List.fromList(List.generate(30, (i) => i));
      final frames = FrameCodec.encode(0x85, 4, payload, chunkSize: 10);
      final a = FrameAssembler();
      expect(a.add(frames[2]), isNull);
      expect(a.add(frames[0]), isNull);
      expect(a.add(frames[1])!.payload, payload);
    });

    test('duplicate fragment does not complete the message early', () {
      final frames = FrameCodec.encode(0x85, 5, Uint8List(30), chunkSize: 10);
      final a = FrameAssembler();
      expect(a.add(frames[0]), isNull);
      expect(a.add(frames[0]), isNull);
      expect(a.add(frames[1]), isNull);
      expect(a.add(frames[2]), isNotNull);
    });

    test('invalid checksum is rejected', () {
      final f = FrameCodec.encode(0x88, 1, Uint8List(4)).first..[3] ^= 0xFF;
      expect(() => FrameAssembler().add(f), throwsFormatException);
    });

    test('truncated frame is rejected', () {
      final f = FrameCodec.encode(0x88, 1, Uint8List(10)).first;
      expect(() => FrameAssembler().add(f.sublist(0, 12)), throwsFormatException);
    });

    test('incomplete message is dropped after the timeout', () {
      final frames = FrameCodec.encode(0x85, 6, Uint8List(30), chunkSize: 10);
      final a = FrameAssembler(fragmentTimeout: const Duration(seconds: 5));
      final t0 = DateTime(2027);
      a.add(frames[0], now: t0);
      expect(a.pendingMessages, 1);
      a.add(FrameCodec.encode(0x88, 9, Uint8List(1)).first,
          now: t0.add(const Duration(seconds: 6)));
      expect(a.pendingMessages, 0);
    });
  });
}
