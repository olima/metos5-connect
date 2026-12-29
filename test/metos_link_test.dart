// Request/response logic against a fake station (no Bluetooth needed).

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:metos_connect/data/protocol/frame_codec.dart';
import 'package:metos_connect/data/protocol/metos_commands.dart';
import 'package:metos_connect/data/protocol/metos_link.dart';
import 'package:metos_connect/domain/station_exception.dart';

/// Behaves like the METOS 5 firmware: FRAG_ACK after each fragment except the
/// last, then ACK [cmd, err] and (for getters) a response with the same seq,
/// sent in 108-byte fragments like the real firmware.
class FakeStation {
  final toApp = StreamController<List<int>>.broadcast();
  final received = <Uint8List>[];
  final requests = <Frame>[];
  final _assembler = FrameAssembler();

  /// Response payload per command code (command not listed = setter, ACK only).
  final Map<int, (int, Uint8List)> responses = {};
  int nackCount = 0; // answer the next n requests with NACK
  int ackError = 0; // error code in the ACK
  int? nackError; // error code in the NACK payload (null: payload [cmd] only)
  bool silent = false; // never answer
  bool sendFragAck = true;

  Future<void> write(Uint8List frame) async {
    received.add(frame);
    if (silent) return;
    final fragN = frame[4], fragT = frame[5];
    if (fragN < fragT - 1) {
      if (sendFragAck) _send(MetosCmd.fragAck, frame[1], Uint8List(0));
      _assembler.add(frame);
      return;
    }
    final req = _assembler.add(frame)!;
    requests.add(req);
    scheduleMicrotask(() => _answer(req));
  }

  void _answer(Frame req) {
    if (nackCount > 0) {
      nackCount--;
      _send(MetosCmd.nack, req.seq,
          Uint8List.fromList([req.cmd, ?nackError]));
      return;
    }
    _send(MetosCmd.ack, req.seq, Uint8List.fromList([req.cmd, ackError]));
    final r = responses[req.cmd];
    if (r != null && ackError == 0) _send(r.$1, req.seq, r.$2);
  }

  void _send(int cmd, int seq, Uint8List payload) {
    for (final f in FrameCodec.encode(cmd, seq, payload, chunkSize: 108)) {
      toApp.add(f);
    }
  }
}

void main() {
  late FakeStation station;
  late MetosLink link;

  MetosLink newLink({int chunk = 214}) =>
      MetosLink(write: station.write, incoming: station.toApp.stream, chunkSize: chunk);

  setUp(() {
    station = FakeStation();
    link = newLink();
  });

  tearDown(() => link.close());

  Uint8List bytes(int n) => Uint8List.fromList(List.generate(n, (i) => (i * 13) & 0xFF));

  test('getter: ACK + response returns the response payload', () async {
    station.responses[MetosCmd.getSysInfo] = (MetosCmd.sysInfoResp, bytes(104));
    final p = await link.request(MetosCmd.getSysInfo, response: MetosCmd.sysInfoResp);
    expect(p, bytes(104));
    expect(station.received, hasLength(1));
  });

  test('response split into several fragments is re-assembled', () async {
    station.responses[MetosCmd.getConfig] = (MetosCmd.configResp, bytes(317));
    final p = await link.request(MetosCmd.getConfig, response: MetosCmd.configResp);
    expect(p.length, 317);
    expect(p, bytes(317));
  });

  test('setter: ACK with error code 0 completes the request', () async {
    final p = await link.request(MetosCmd.setSensSettings, payload: bytes(48));
    expect(p, isEmpty);
    expect(station.requests.single.payload, bytes(48));
  });

  test('payload bytes 0x0A/0x0D are sent unchanged', () async {
    final payload = Uint8List.fromList([0x0D, 0x0A, 0x0A, 0x0D, 0x00, 0x0D]);
    await link.request(MetosCmd.setSensSettings, payload: payload);
    expect(station.requests.single.payload, payload);
  });

  test('NACK is retried with a new sequence number', () async {
    station.nackCount = 1;
    station.responses[MetosCmd.getSensorList] = (MetosCmd.sensorListResp, bytes(49));
    final p = await link.request(MetosCmd.getSensorList, response: MetosCmd.sensorListResp);
    expect(p, bytes(49));
    expect(link.retryCount, 1);
    expect(station.requests.map((r) => r.seq).toSet(), hasLength(2));
  });

  test('ACK with an error code is reported after the retries', () async {
    station.ackError = MetosError.invalidLen;
    await expectLater(
      link.request(MetosCmd.setSensSettings, payload: bytes(10), retries: 1),
      throwsA(isA<StationRejectedException>()
          .having((e) => e.message, 'message', contains('invalid length'))),
    );
    expect(station.requests, hasLength(2));
  });

  test('NACK error code is reported (unknown command on old firmware)', () async {
    station.nackCount = 1;
    station.nackError = MetosError.invalidCmd;
    await expectLater(
      link.request(MetosCmd.newSensCfg, response: MetosCmd.newSensCfgResp, retries: 0),
      throwsA(isA<StationRejectedException>()
          .having((e) => e.errorCode, 'errorCode', MetosError.invalidCmd)
          .having((e) => e.message, 'message', contains('invalid command'))),
    );
  });

  test('no answer gives a timeout', () async {
    station.silent = true;
    await expectLater(
      link.request(MetosCmd.getSysInfo,
          response: MetosCmd.sysInfoResp,
          ackTimeout: const Duration(milliseconds: 50),
          retries: 0),
      throwsA(isA<StationTimeoutException>()),
    );
  });

  test('multi-fragment request waits for FRAG_ACK between fragments', () async {
    await link.request(MetosCmd.setConfig, payload: bytes(317));
    expect(station.received.map((f) => f[2]), [214, 103]);
    expect(station.requests.single.payload, bytes(317));
  });

  test('missing FRAG_ACK stops the request', () async {
    station.sendFragAck = false;
    await expectLater(
      link.request(MetosCmd.setConfig,
          payload: bytes(317), ackTimeout: const Duration(milliseconds: 50), retries: 0),
      throwsA(isA<StationTimeoutException>()),
    );
    expect(station.received, hasLength(1)); // second fragment never sent
  });

  test('concurrent requests are serialized and get different seq numbers', () async {
    station.responses[MetosCmd.getSysInfo] = (MetosCmd.sysInfoResp, bytes(104));
    station.responses[MetosCmd.getSensorList] = (MetosCmd.sensorListResp, bytes(49));
    final results = await Future.wait([
      link.request(MetosCmd.getSysInfo, response: MetosCmd.sysInfoResp),
      link.request(MetosCmd.getSensorList, response: MetosCmd.sensorListResp),
    ]);
    expect(results[0].length, 104);
    expect(results[1].length, 49);
    expect(station.requests[0].seq, isNot(station.requests[1].seq));
  });

  test('sequence number wraps from 255 to 0', () async {
    for (var i = 0; i < 257; i++) {
      await link.request(MetosCmd.reboot, retries: 0);
    }
    expect(station.requests[254].seq, 255);
    expect(station.requests[255].seq, 0);
  });

  test('a closed link rejects new requests', () async {
    await link.close();
    await expectLater(link.request(MetosCmd.getSysInfo, response: MetosCmd.sysInfoResp),
        throwsA(isA<StationNotConnectedException>()));
  });
}
