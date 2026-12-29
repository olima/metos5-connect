// StationRepository for a real METOS 5 station over Bluetooth LE.
//
// BLE library: universal_ble (BSD-3-Clause), see ADR-0004.
// GATT: service FFF1, FFF2 = write (app -> station), FFF3 = notify (station -> app).

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:universal_ble/universal_ble.dart';

import '../../domain/models/models.dart';
import '../../domain/station_exception.dart';
import '../../domain/station_repository.dart';
import '../protocol/frame_codec.dart';
import '../protocol/metos_commands.dart';
import '../protocol/metos_link.dart';

class BleStationRepository implements StationRepository {
  static final serviceUuid = BleUuidParser.string('FFF1');
  static final txUuid = BleUuidParser.string('FFF2');
  static final rxUuid = BleUuidParser.string('FFF3');

  /// The station advertises every 8.1–10.24 s. 45 s covers four advertising
  /// intervals; on Android a single attempt often fails with GATT error 133
  /// after ~5 s (measured in the spike, Dec 2026), so several attempts are normal.
  static const connectDeadline = Duration(seconds: 45);
  static const retryPause = Duration(milliseconds: 500);
  static const requestedMtu = 247;
  static const settleDelay = Duration(milliseconds: 500);

  final BleDevice _device;
  final void Function(String)? log;

  final _state = StreamController<LinkState>.broadcast();
  LinkState _current = LinkState.disconnected;
  LinkInfo _info = const LinkInfo();
  MetosLink? _link;
  StreamSubscription<bool>? _connSub;
  bool _userDisconnect = false;
  bool _disposed = false;

  /// Incremented by connect() and disconnect(); an older connect loop stops.
  int _generation = 0;

  BleStationRepository(this._device, {this.log});

  @override
  String get id => _device.deviceId;

  @override
  String get advertisedName => _device.name ?? _device.deviceId;

  @override
  bool get isSimulated => false;

  @override
  Stream<LinkState> get linkState => _state.stream;

  @override
  LinkState get currentLinkState => _current;

  @override
  LinkInfo get linkInfo => _info.copyWith(retries: _link?.retryCount ?? 0);

  void _emit(LinkState s) {
    _current = s;
    if (!_state.isClosed) _state.add(s);
  }

  void _log(String m) {
    debugPrint('[BLE] $m');
    log?.call(m);
  }

  // ── Connection ────────────────────────────────────────────────────────────

  @override
  Future<void> connect() async {
    if (_current.isBusy || _current.isReady) return;
    _userDisconnect = false;
    final gen = ++_generation;
    bool cancelled() => gen != _generation || _disposed;
    final sw = Stopwatch()..start();
    var attempt = 0;

    try {
      // 1. Connect, retrying until the deadline.
      while (true) {
        if (cancelled()) return; // cancelled by the user
        attempt++;
        _emit(LinkState(LinkPhase.connecting, attempt: attempt, elapsed: sw.elapsed));
        final remaining = connectDeadline - sw.elapsed;
        try {
          await _device.connect(timeout: remaining);
          if (cancelled()) {
            await _device.disconnect(); // cancelled while the attempt was running
            return;
          }
          _log('connected after ${sw.elapsedMilliseconds} ms (attempt $attempt)');
          break;
        } catch (e) {
          _log('connect attempt $attempt failed after ${sw.elapsedMilliseconds} ms: $e');
          try {
            await _device.disconnect(); // release the failed GATT client (Android)
          } catch (_) {}
          if (cancelled()) return;
          if (sw.elapsed + retryPause >= connectDeadline) {
            throw StationTimeoutException(
                'Station not reachable after ${sw.elapsed.inSeconds} s '
                '($attempt attempts). Move closer and try again.');
          }
          await Future<void>.delayed(retryPause);
        }
      }

      // 2. Prepare the link.
      _emit(LinkState(LinkPhase.preparing, attempt: attempt, elapsed: sw.elapsed));
      var mtu = 23;
      try {
        mtu = await _device.requestMtu(requestedMtu);
      } catch (e) {
        _log('requestMtu failed, using 23: $e'); // iOS negotiates automatically
      }
      final chunk = FrameCodec.chunkSizeForMtu(mtu);

      await _device.discoverServices();
      final tx = await _device.getCharacteristic(txUuid, service: serviceUuid);
      final rx = await _device.getCharacteristic(rxUuid, service: serviceUuid);

      final link = MetosLink(
        write: (frame) => tx.write(frame, withResponse: true),
        incoming: rx.onValueReceived,
        chunkSize: chunk,
        log: _log,
      );
      await rx.notifications.subscribe();
      // Short pause before the first command: right after connecting the BLE
      // module still renegotiates the connection parameters (+QBLECONNPARAM in
      // the station log). The prototype used the same 500 ms.
      await Future<void>.delayed(settleDelay);
      _link = link;

      _connSub?.cancel();
      _connSub = _device.connectionStream.listen(_onConnectionChanged);

      _info = LinkInfo(
          mtu: mtu, chunkSize: chunk, connectTime: sw.elapsed, connectAttempts: attempt);
      _emit(LinkState(LinkPhase.ready, attempt: attempt, elapsed: sw.elapsed));
      _log('ready after ${sw.elapsedMilliseconds} ms, MTU $mtu, chunk $chunk');
    } on StationException catch (e) {
      _emit(LinkState(LinkPhase.failed, attempt: attempt, elapsed: sw.elapsed, message: e.message));
      rethrow;
    } catch (e) {
      try {
        await _device.disconnect();
      } catch (_) {}
      final msg = 'Connection setup failed: $e';
      _emit(LinkState(LinkPhase.failed, attempt: attempt, elapsed: sw.elapsed, message: msg));
      throw StationException(msg);
    }
  }

  void _onConnectionChanged(bool connected) {
    if (connected || !_current.isReady) return;
    final last = _link?.lastActivity;
    _closeLink();
    final idle = last == null ? null : DateTime.now().difference(last);
    _emit(LinkState(
      LinkPhase.disconnected,
      message: _userDisconnect
          ? null
          // The firmware closes the link after 120 s without a valid frame.
          : (idle != null && idle.inSeconds >= 110
              ? 'The station closed the connection after 2 minutes without activity.'
              : 'Connection lost.'),
    ));
  }

  void _closeLink() {
    final link = _link;
    _link = null;
    link?.close();
  }

  @override
  Future<void> disconnect() async {
    _userDisconnect = true;
    _generation++;
    _closeLink();
    try {
      await _device.disconnect();
    } catch (e) {
      _log('disconnect: $e');
    }
    _emit(LinkState.disconnected);
  }

  @override
  Future<int> readRssi() async {
    if (!_current.isReady) throw const StationNotConnectedException();
    return _device.readRssi();
  }

  // ── Commands ──────────────────────────────────────────────────────────────

  MetosLink get _l {
    final link = _link;
    if (link == null || !_current.isReady) throw const StationNotConnectedException();
    return link;
  }

  Future<Uint8List> _get(int cmd, int resp,
          {Duration timeout = const Duration(seconds: 3)}) =>
      _l.request(cmd, response: resp, responseTimeout: timeout);

  Future<void> _set(int cmd, {Uint8List? payload, int retries = 2}) =>
      _l.request(cmd, payload: payload, ackTimeout: const Duration(seconds: 3), retries: retries);

  T _parse<T>(String what, T Function() parse) {
    try {
      return parse();
    } on FormatException catch (e) {
      throw StationException('Invalid $what from station: ${e.message}');
    }
  }

  @override
  Future<ModuleType> getModuleInfo() async {
    final p = await _get(MetosCmd.getModuleInfo, MetosCmd.moduleInfoResp);
    if (p.isEmpty) throw const StationException('Empty module info');
    return ModuleType.fromValue(p[0].toSigned(8));
  }

  @override
  Future<SysInfo> getSysInfo() async {
    final p = await _get(MetosCmd.getSysInfo, MetosCmd.sysInfoResp);
    return _parse('system info', () => SysInfo.fromBytes(p));
  }

  @override
  Future<List<SensorInfo>> getSensorList() async {
    final p = await _get(MetosCmd.getSensorList, MetosCmd.sensorListResp,
        timeout: const Duration(seconds: 8));
    return SensorInfo.listFromBytes(p);
  }

  /// The station measures every input before it answers; with SDI-12 probes
  /// (address scan 0..9) this can take a minute. Firmware up to 2.09 sends the
  /// ACK only after measuring, newer firmware sends it first — the long ACK
  /// timeout covers both. No retry: a second request would measure again.
  static const sensorTestTimeout = Duration(seconds: 90);

  @override
  Future<List<SensorMeas>> runSensorTest() async {
    final p = await _l.request(MetosCmd.sensorTest,
        response: MetosCmd.sensorTestResp,
        ackTimeout: sensorTestTimeout,
        responseTimeout: sensorTestTimeout,
        retries: 0,
        retryOnResponseTimeout: false);
    return SensorMeas.listFromBytes(p);
  }

  @override
  Future<SensSettings> getSensSettings() async {
    final p = await _get(MetosCmd.getSensSettings, MetosCmd.sensSettingsResp);
    return _parse('sensor settings', () => SensSettings.fromBytes(p));
  }

  @override
  Future<void> setSensSettings(SensSettings settings) =>
      _set(MetosCmd.setSensSettings, payload: settings.toBytes());

  /// The rebuild measures every input in configuration mode (SDI-12 scan
  /// included) and writes the map to the DataFlash: up to about a minute.
  static const sensorMapTimeout = Duration(seconds: 90);

  @override
  Future<SensorMapResult> rebuildSensorMap() async {
    // No retry: a second request would rebuild the map again.
    final Uint8List p;
    try {
      p = await _l.request(MetosCmd.newSensCfg,
          response: MetosCmd.newSensCfgResp,
          ackTimeout: const Duration(seconds: 5),
          responseTimeout: sensorMapTimeout,
          retries: 0,
          retryOnResponseTimeout: false);
    } on StationRejectedException catch (e) {
      if (e.errorCode != MetosError.invalidCmd) rethrow;
      throw const StationUnsupportedException(
          'This station firmware cannot rebuild the sensor map over Bluetooth. '
          'Restart the station, or use option 8 in the service terminal.');
    }
    return _parse('sensor map result', () => SensorMapResult.fromBytes(p));
  }

  @override
  Future<LteConfig> getConfig() async {
    final p = await _get(MetosCmd.getConfig, MetosCmd.configResp,
        timeout: const Duration(seconds: 5));
    return _parse('configuration', () => LteConfig.fromBytes(p));
  }

  @override
  Future<void> setConfig(LteConfig config) =>
      _set(MetosCmd.setConfig, payload: config.toBytes());

  @override
  Future<void> resetConfig() => _set(MetosCmd.resetConfig);

  @override
  Future<void> reboot() async {
    // No retry: a second REBOOT would restart the station twice.
    await _set(MetosCmd.reboot, retries: 0);
    _userDisconnect = true; // the station drops the link itself
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    await _connSub?.cancel();
    // Always, also after a failed connect: a native connect attempt may still
    // be pending, and a link left open stops the station from advertising
    // (it would then be missing from the scan list until its 2 min timeout).
    await disconnect();
    await _state.close();
  }
}

extension on LinkInfo {
  LinkInfo copyWith({int? retries}) => LinkInfo(
        mtu: mtu,
        chunkSize: chunkSize,
        connectTime: connectTime,
        connectAttempts: connectAttempts,
        retries: retries ?? this.retries,
      );
}
