// Demo mode (FR-08): a simulated METOS 5 station for reviewers without
// hardware. It goes through the same StationRepository interface and the
// same byte encoders/decoders as the real station, so the demo also
// exercises the protocol models.
//
// Test data: system info, sensor list and sensor settings are the values
// read from a real METOS 5 LTE-IoT station (S/N 05000107, firmware 2.09)
// during the BLE spike on 28 Dec 2026 — no dummy values.

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/models/models.dart';
import '../../domain/station_exception.dart';
import '../../domain/station_repository.dart';

class SimulatedStationRepository implements StationRepository {
  static const demoId = 'demo-station';

  final math.Random _rnd;
  final Duration latency;

  /// Base duration of the simulated connection setup (~3 s in total).
  final Duration connectStep;

  final _state = StreamController<LinkState>.broadcast();
  LinkState _current = LinkState.disconnected;
  LinkInfo _info = const LinkInfo();
  final _start = DateTime.now();

  late SensSettings _settings = SensSettings.fromBytes(_realSensSettings);
  LteConfig _config = LteConfig(apnName: 'iot.1nce.net', registrationTimeout: 240);

  SimulatedStationRepository({
    int? seed,
    this.latency = const Duration(milliseconds: 300),
    this.connectStep = const Duration(seconds: 1),
  }) : _rnd = math.Random(seed);

  @override
  String get id => demoId;

  @override
  String get advertisedName => 'METOS5-DEMO';

  @override
  bool get isSimulated => true;

  @override
  Stream<LinkState> get linkState => _state.stream;

  @override
  LinkState get currentLinkState => _current;

  @override
  LinkInfo get linkInfo => _current.isReady
      ? _info.copyWith(lastAnswer: DateTime.now(), lastRoundTrip: latency * 1.1)
      : _info;

  void _emit(LinkState s) {
    _current = s;
    if (!_state.isClosed) _state.add(s);
  }

  Future<void> _delay([Duration? d]) => Future<void>.delayed(d ?? latency);

  void _requireReady() {
    if (!_current.isReady) throw const StationNotConnectedException();
  }

  @override
  Future<void> connect() async {
    if (_current.isReady || _current.isBusy) return;
    final sw = Stopwatch()..start();
    _cancelled = false;
    // Attempt 1 misses the advertising packet, attempt 2 succeeds —
    // the same pattern as with the real low-power station, only faster.
    _emit(LinkState(LinkPhase.connecting, attempt: 1, elapsed: sw.elapsed));
    await _delay(connectStep * 1.5);
    if (_cancelled) return;
    _emit(LinkState(LinkPhase.connecting, attempt: 2, elapsed: sw.elapsed));
    await _delay(connectStep);
    if (_cancelled) return;
    _emit(LinkState(LinkPhase.preparing, attempt: 2, elapsed: sw.elapsed));
    await _delay(connectStep * 0.6);
    if (_cancelled) return;
    _info = LinkInfo(
        mtu: 247, chunkSize: 214, connectTime: sw.elapsed, connectAttempts: 2, connectedAt: DateTime.now());
    _emit(LinkState(LinkPhase.ready, attempt: 2, elapsed: sw.elapsed));
  }

  bool _cancelled = false;

  @override
  Future<void> disconnect() async {
    _cancelled = true;
    _emit(LinkState.disconnected);
  }

  /// A technician walking slowly between ~1 m and ~15 m from the station
  /// (period 60 s), log-distance model with A = -60 dBm, n = 2.5 and
  /// Gaussian noise (σ = 3 dB).
  @override
  Future<int> readRssi() async {
    _requireReady();
    await _delay(const Duration(milliseconds: 40));
    final t = DateTime.now().difference(_start).inMilliseconds / 1000.0;
    final d = 8 - 7 * math.cos(2 * math.pi * t / 60);
    final rssi = -60 - 25 * math.log(d) / math.ln10 + 3 * _gauss();
    return rssi.round().clamp(-100, -30);
  }

  double _gauss() {
    final u1 = 1 - _rnd.nextDouble(), u2 = _rnd.nextDouble();
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }

  @override
  Future<ModuleType> getModuleInfo() async {
    _requireReady();
    await _delay();
    return ModuleType.lteIot;
  }

  @override
  Future<SysInfo> getSysInfo() async {
    _requireReady();
    await _delay();
    return SysInfo.fromBytes(_realSysInfo);
  }

  @override
  Future<List<SensorInfo>> getSensorList() async {
    _requireReady();
    await _delay();
    return SensorInfo.listFromBytes(_realSensorList);
  }

  @override
  Future<List<SensorMeas>> runSensorTest() async {
    _requireReady();
    await _delay(const Duration(seconds: 3)); // the station measures all inputs
    final hour = DateTime.now().hour;
    final daylight = math.max(0.0, math.sin(math.pi * (hour - 6) / 14));
    final list = [
      SensorMeas(
          channel: 1, sensCode: 0x0007, status: 0, valueType: 0,
          rawValue: 6280 + _rnd.nextInt(60), shortName: 'BATTR', unit: 'mV'),
      SensorMeas(
          channel: 2, sensCode: 0x001E, status: 0, valueType: 0,
          rawValue: (8600 * daylight + _rnd.nextInt(150)).round(), shortName: 'SOLPN', unit: 'mV'),
    ];
    // Round trip through the wire format, like the real station.
    return SensorMeas.listFromBytes(SensorMeas.listToBytes(list));
  }

  @override
  Future<SensSettings> getSensSettings() async {
    _requireReady();
    await _delay();
    return SensSettings.fromBytes(_settings.toBytes());
  }

  @override
  Future<void> setSensSettings(SensSettings settings) async {
    _requireReady();
    await _delay();
    _settings = SensSettings.fromBytes(settings.toBytes());
  }

  @override
  Future<SensorMapResult> rebuildSensorMap() async {
    _requireReady();
    await _delay(latency * 12); // the station measures all inputs (~4 s)
    // The demo station has fixed sensors (battery, solar panel): the rebuilt
    // map always equals the stored one, so nothing is discarded.
    return SensorMapResult(
        unchanged: true,
        sensorCount: SensorInfo.listFromBytes(_realSensorList).length,
        pendingRecords: 0);
  }

  @override
  Future<LteConfig> getConfig() async {
    _requireReady();
    await _delay();
    return LteConfig.fromBytes(_config.toBytes());
  }

  @override
  Future<void> setConfig(LteConfig config) async {
    _requireReady();
    await _delay(const Duration(milliseconds: 500)); // two fragments
    _config = LteConfig.fromBytes(config.toBytes());
  }

  @override
  Future<void> resetConfig() async {
    _requireReady();
    await _delay();
    _config = LteConfig();
  }

  @override
  Future<void> reboot() async {
    _requireReady();
    await _delay();
    _emit(const LinkState(LinkPhase.disconnected, message: 'The device is restarting.'));
  }

  @override
  Future<void> dispose() async {
    await _state.close();
  }

  // ── Payloads read from the real station (28 Dec 2026) ─────────────────────

  static final Uint8List _realSysInfo = _hex(
      '02090505 1D00 AA010000 50000000 07010005 '
      '323032362D31312D32302031343A33343A3030000000 '
      '4D65746F732076352E30204C5445496F542053746174696F6E20202020202020000000000000 '
      '01 2C010000 2C010000 58020000 00000000 00000000 00000000 00');

  static final Uint8List _realSensorList = _hex(
      '02 '
      '0100 0700 424154545200 6D560000000000000000 00 02 00 01 '
      '0200 1E00 534F4C504E00 6D560000000000000000 00 02 00 01');

  static final Uint8List _realSensSettings = _hex(
      '000101000000 E8030000 00000000 E8030000 00000000 0101010100 00010000 '
      'E8030000 00000000 E8030000 00000000 00');

  static Uint8List _hex(String s) {
    final clean = s.replaceAll(' ', '');
    return Uint8List.fromList([
      for (var i = 0; i < clean.length; i += 2) int.parse(clean.substring(i, i + 2), radix: 16)
    ]);
  }
}
