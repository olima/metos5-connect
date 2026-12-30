// Request/response layer on top of the frame codec.
//
// Independent of the BLE plugin: it only needs a function that writes one
// frame and a stream of received notification packets. This keeps the
// protocol logic unit-testable with a fake transport (test/metos_link_test.dart).
//
// Exchange rules (METOS 5 BLE interface v1):
//  * every request gets a new sequence number (0..255, wraps)
//  * the firmware answers with ACK [cmd, err] (or NACK) carrying the same seq
//  * getters are followed by a response frame with the same seq
//  * a request with more than one fragment waits for FRAG_ACK (0x8F)
//    after every fragment except the last one
//
// Origin: request logic of the author's prototype (prototype/utils/ble_protocol.dart)
// and of the BLE spike, merged and made transport-independent.

import 'dart:async';
import 'dart:typed_data';

import '../../domain/station_exception.dart';
import 'frame_codec.dart';
import 'metos_commands.dart';

typedef FrameWriter = Future<void> Function(Uint8List frame);
typedef LinkLogger = void Function(String message);

class MetosLink {
  final FrameWriter _write;
  final int chunkSize;
  final LinkLogger? log;

  final _assembler = FrameAssembler();
  final _frames = StreamController<Frame>.broadcast();
  StreamSubscription<List<int>>? _rxSub;

  int _seq = 0;
  Future<void> _queue = Future.value();
  bool _closed = false;

  /// Requests that needed at least one retry (statistics for the test report).
  int retryCount = 0;

  /// Requests sent on this link.
  int requestCount = 0;

  /// Round trip of the last short request (slow ones like the sensor test,
  /// which measure first, are not counted).
  Duration? lastRoundTrip;

  /// Time of the last valid frame received from the station. The firmware
  /// disconnects after 120 s without a valid frame from the app.
  DateTime lastActivity = DateTime.now();

  MetosLink({
    required FrameWriter write,
    required Stream<List<int>> incoming,
    this.chunkSize = FrameCodec.maxTestedChunk,
    this.log,
  }) : _write = write {
    _rxSub = incoming.listen(_onPacket);
  }

  void _onPacket(List<int> data) {
    try {
      final f = _assembler.add(data);
      if (f != null) {
        lastActivity = DateTime.now();
        _frames.add(f);
      }
    } on FormatException catch (e) {
      log?.call('RX dropped: ${e.message}');
    }
  }

  /// Sends [cmd] and returns the payload of the response frame [response].
  /// For setters pass `response: null`: an ACK with error code 0 completes
  /// the request and an empty payload is returned.
  ///
  /// [retries] new attempts (new seq) are made after a timeout or NACK.
  /// With [retryOnResponseTimeout] = false a missing response frame after a
  /// valid ACK is not retried (used for the slow sensor test).
  Future<Uint8List> request(
    int cmd, {
    int? response,
    Uint8List? payload,
    Duration ackTimeout = const Duration(seconds: 2),
    Duration responseTimeout = const Duration(seconds: 3),
    int retries = 2,
    bool retryOnResponseTimeout = true,
  }) {
    // Requests are serialized: the station handles one command at a time.
    final result = _queue.then((_) => _requestWithRetry(cmd, response, payload,
        ackTimeout, responseTimeout, retries, retryOnResponseTimeout));
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<Uint8List> _requestWithRetry(
      int cmd,
      int? response,
      Uint8List? payload,
      Duration ackTimeout,
      Duration responseTimeout,
      int retries,
      bool retryOnResponseTimeout) async {
    requestCount++;
    for (var attempt = 0;; attempt++) {
      if (_closed) throw const StationNotConnectedException();
      try {
        final sw = Stopwatch()..start();
        final result = await _once(cmd, response, payload ?? Uint8List(0), ackTimeout,
            responseTimeout);
        if (responseTimeout <= const Duration(seconds: 10)) lastRoundTrip = sw.elapsed;
        return result;
      } on _ResponseTimeout catch (e) {
        if (!retryOnResponseTimeout || attempt >= retries) {
          throw StationTimeoutException(e.message);
        }
      } on StationException {
        if (attempt >= retries) rethrow;
      }
      retryCount++;
      log?.call('retry ${MetosCmd.name(cmd)} (attempt ${attempt + 2})');
    }
  }

  Future<Uint8List> _once(int cmd, int? response, Uint8List payload,
      Duration ackTimeout, Duration responseTimeout) async {
    final seq = _seq = (_seq + 1) & 0xFF;
    final name = MetosCmd.name(cmd);

    final ack = Completer<void>();
    final fragAck = StreamController<void>.broadcast();
    final result = Completer<Uint8List>();

    // Registered BEFORE writing, so a fast answer cannot be missed.
    final sub = _frames.stream.where((f) => f.seq == seq).listen((f) {
      if (f.cmd == MetosCmd.fragAck) {
        fragAck.add(null);
      } else if (f.cmd == MetosCmd.nack) {
        // Payload [cmd, err] like an ACK; older firmware may send only [cmd].
        final err = f.payload.length > 1 ? f.payload[1] : null;
        final why = err == null ? '' : ': ${MetosError.describe(err)}';
        _fail(ack, result,
            StationRejectedException('$name rejected$why (NACK, seq $seq)', errorCode: err));
      } else if (f.cmd == MetosCmd.ack) {
        final err = f.payload.length > 1 ? f.payload[1] : -1;
        if (err != MetosError.ok) {
          _fail(ack, result,
              StationRejectedException('$name failed: ${MetosError.describe(err)}',
                  errorCode: err));
          return;
        }
        if (!ack.isCompleted) ack.complete();
        if (response == null && !result.isCompleted) result.complete(Uint8List(0));
      } else if (response != null && f.cmd == response) {
        if (!ack.isCompleted) ack.complete(); // ACK lost, response is enough
        if (!result.isCompleted) result.complete(f.payload);
      }
    });

    try {
      final frames = FrameCodec.encode(cmd, seq, payload, chunkSize: chunkSize);
      for (var i = 0; i < frames.length; i++) {
        final waitFragAck = i < frames.length - 1
            ? fragAck.stream.first.timeout(ackTimeout,
                onTimeout: () => throw StationTimeoutException(
                    '$name: no FRAG_ACK for fragment ${i + 1}/${frames.length}'))
            : null;
        // Mark as handled in case the write throws before it is awaited.
        waitFragAck?.ignore();
        await _write(frames[i]);
        if (waitFragAck != null) await waitFragAck;
      }

      await Future.any([ack.future, result.future]).timeout(ackTimeout,
          onTimeout: () => throw StationTimeoutException('$name: no ACK (seq $seq)'));

      return await result.future.timeout(responseTimeout,
          onTimeout: () => throw _ResponseTimeout('$name: no response (seq $seq)'));
    } finally {
      await sub.cancel();
      await fragAck.close();
    }
  }

  static void _fail(Completer<void> ack, Completer<Uint8List> result, Object error) {
    if (!ack.isCompleted) ack.completeError(error);
    if (!result.isCompleted) result.completeError(error);
    // Avoid "unhandled error" for the completer nobody awaits anymore.
    ack.future.ignore();
    result.future.ignore();
  }

  Future<void> close() async {
    _closed = true;
    await _rxSub?.cancel();
    await _frames.close();
    _assembler.clear();
  }
}

class _ResponseTimeout implements Exception {
  final String message;
  _ResponseTimeout(this.message);
}
