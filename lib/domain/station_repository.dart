// Port between the UI and a METOS 5 station (ADR-0002).
//
// Two implementations:
//  * BleStationRepository       — real station over Bluetooth LE (universal_ble)
//  * SimulatedStationRepository — demo mode without hardware (FR-08)
//
// The UI only depends on this interface, so screens, tests and the demo
// mode do not know which one they talk to.

import 'models/models.dart';

enum LinkPhase {
  disconnected,

  /// Waiting for the station's advertising (every ~10 s) and connecting.
  connecting,

  /// Connected; negotiating MTU, discovering services, enabling notifications.
  preparing,

  /// Ready for commands.
  ready,

  /// Connecting failed (see [LinkState.message]).
  failed,
}

class LinkState {
  final LinkPhase phase;
  final int attempt;
  final Duration elapsed;
  final String? message;

  const LinkState(this.phase, {this.attempt = 0, this.elapsed = Duration.zero, this.message});

  static const disconnected = LinkState(LinkPhase.disconnected);

  bool get isReady => phase == LinkPhase.ready;
  bool get isBusy => phase == LinkPhase.connecting || phase == LinkPhase.preparing;
}

/// Technical details shown in the station header and in the signal analyzer.
class LinkInfo {
  final int? mtu;
  final int? chunkSize;
  final Duration? connectTime;
  final int connectAttempts;

  /// Requests that needed at least one retry.
  final int retries;

  /// Requests sent on this connection.
  final int requests;

  /// When the link became ready.
  final DateTime? connectedAt;

  /// Last valid frame received from the device.
  final DateTime? lastAnswer;

  /// Round trip of the last short request (write until the answer).
  final Duration? lastRoundTrip;

  const LinkInfo({
    this.mtu,
    this.chunkSize,
    this.connectTime,
    this.connectAttempts = 0,
    this.retries = 0,
    this.requests = 0,
    this.connectedAt,
    this.lastAnswer,
    this.lastRoundTrip,
  });

  LinkInfo copyWith({int? retries, int? requests, DateTime? lastAnswer, Duration? lastRoundTrip}) => LinkInfo(
        mtu: mtu,
        chunkSize: chunkSize,
        connectTime: connectTime,
        connectAttempts: connectAttempts,
        retries: retries ?? this.retries,
        requests: requests ?? this.requests,
        connectedAt: connectedAt,
        lastAnswer: lastAnswer ?? this.lastAnswer,
        lastRoundTrip: lastRoundTrip ?? this.lastRoundTrip,
      );
}

abstract class StationRepository {
  /// Platform id (MAC address on Android, UUID on iOS, "demo" for the simulation).
  String get id;

  /// Advertised name, e.g. "METOS5-05000107".
  String get advertisedName;

  bool get isSimulated;

  Stream<LinkState> get linkState;
  LinkState get currentLinkState;
  LinkInfo get linkInfo;

  /// Connects and prepares the link. Retries while the station is not
  /// advertising (low-power advertising every ~10 s, ADR-0005).
  Future<void> connect();
  Future<void> disconnect();

  /// Signal strength of the open connection in dBm.
  Future<int> readRssi();

  Future<ModuleType> getModuleInfo();
  Future<SysInfo> getSysInfo();
  Future<List<SensorInfo>> getSensorList();
  Future<List<SensorMeas>> runSensorTest();
  Future<SensSettings> getSensSettings();
  Future<void> setSensSettings(SensSettings settings);

  /// Rebuilds the station's sensor map from the current sensor settings and
  /// the sensors found on the inputs (terminal menu option 8). Needed after
  /// [setSensSettings]: the sensor list and data logging keep the old map
  /// until then. If the map changes, records not uploaded yet are discarded.
  /// Throws [StationRejectedException] (invalid command) on firmware without
  /// this command.
  Future<SensorMapResult> rebuildSensorMap();
  Future<LteConfig> getConfig();
  Future<void> setConfig(LteConfig config);
  Future<void> resetConfig();
  Future<void> reboot();

  Future<void> dispose();
}
