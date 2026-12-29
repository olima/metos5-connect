import 'dart:async';
import 'dart:typed_data';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// ── UUIDs ─────────────────────────────────────────────────────────────────────
const String kServiceUUID = "FFF1";
const String kTxUUID      = "FFF2";  // APP → FIRMWARE
const String kRxUUID      = "FFF3";  // FIRMWARE → APP

// ── Commands APP → FIRMWARE ───────────────────────────────────────────────────
const int CMD_GET_CONFIG          = 0x01;
const int CMD_SET_CONFIG          = 0x02;
const int CMD_GET_DATA            = 0x03;
const int CMD_REBOOT              = 0x04;
const int CMD_RESET_CONFIG        = 0x05;
const int CMD_GET_MODULE_INFO     = 0x06;
const int CMD_GET_SENSOR_LIST     = 0x07;
const int CMD_SENSOR_TEST         = 0x08;
const int CMD_GET_SENS_SETTINGS   = 0x09;
const int CMD_SET_SENS_SETTINGS   = 0x0B;
const int CMD_GET_SYS_INFO        = 0x0C;

// ── Responses FIRMWARE → APP ──────────────────────────────────────────────────
const int CMD_ACK                = 0x80;
const int CMD_NACK               = 0x81;
const int CMD_CONFIG_RESP        = 0x82;
const int CMD_DATA_RESP          = 0x83;
const int CMD_MODULE_INFO_RESP   = 0x84;
const int CMD_SENSOR_LIST_RESP   = 0x85;
const int CMD_SENSOR_TEST_RESP   = 0x86;
const int CMD_SENS_SETTINGS_RESP = 0x87;
const int CMD_SYS_INFO_RESP      = 0x88;

// ── Error codes ───────────────────────────────────────────────────────────────
const int BLE_ERR_OK          = 0x00;
const int BLE_ERR_INVALID_CMD = 0x01;
const int BLE_ERR_INVALID_LEN = 0x02;
const int BLE_ERR_INVALID_CHK = 0x03;

// ── Header size ───────────────────────────────────────────────────────────────


// ── Header size ───────────────────────────────────────────────────────────────
// cmd(1) + seq(1) + len(1) + chk(1) + frag_n(1) + frag_t(1)
const int kHeaderSize = 6;

// ── Parsed BLE packet (single fragment) ───────────────────────────────────────
class BlePacket {
  final int cmd;
  final int seq;
  final int fragN;    // Current fragment index (0-based)
  final int fragT;    // Total number of fragments
  final Uint8List payload;

  BlePacket({
    required this.cmd,
    required this.seq,
    required this.fragN,
    required this.fragT,
    required this.payload,
  });
}

// ── Fully assembled BLE response (all fragments merged) ───────────────────────
class BleResponse {
  final int cmd;
  final int seq;
  final Uint8List payload;

  BleResponse({
    required this.cmd,
    required this.seq,
    required this.payload,
  });
}

// ── Sensor value attributes ───────────────────────────────────────────────────
class SensorAttributes {
  final int raw;
  const SensorAttributes(this.raw);

  bool get hasLast => (raw & 0x01) != 0;  // Last measured value
  bool get hasSum  => (raw & 0x02) != 0;  // Sum
  bool get hasAvg  => (raw & 0x04) != 0;  // Average
  bool get hasMin  => (raw & 0x08) != 0;  // Minimum
  bool get hasMax  => (raw & 0x10) != 0;  // Maximum
  bool get hasTime => (raw & 0x20) != 0;  // Time interval
  bool get hasUser => (raw & 0x40) != 0;  // User defined
  bool get hasAdir => (raw & 0x80) != 0;  // Average direction

  /// Returns a compact label string, e.g. "AVG MIN MAX"
  String get label {
    final parts = <String>[];
    if (hasLast) parts.add("LAST");
    if (hasSum)  parts.add("SUM");
    if (hasAvg)  parts.add("AVG");
    if (hasMin)  parts.add("MIN");
    if (hasMax)  parts.add("MAX");
    if (hasTime) parts.add("TIME");
    if (hasAdir) parts.add("ADIR");
    return parts.join(" ");
  }
}

// ── Sensor info model — mirrors BLE_SensorInfo_t on the firmware ──────────────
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

  // sizeof(BLE_SensorInfo_t) = 24 bytes
  static const int _stride = 24;

  /// Deserialize a list of sensors from raw BLE payload bytes.
  /// Byte 0 = sensor count, followed by _stride bytes per sensor entry.
  static List<SensorInfo> fromBytes(Uint8List bytes) {
    if (bytes.isEmpty) return [];

    final count  = bytes[0];
    final result = <SensorInfo>[];
    int   offset = 1;

    for (int i = 0; i < count; i++) {
      if (offset + _stride > bytes.length) break;

      // Channel and sensor code — little-endian uint16
      final channel  = bytes[offset]     | (bytes[offset + 1] << 8);
      final sensCode = bytes[offset + 2] | (bytes[offset + 3] << 8);

      // Null-terminated short name — 6 bytes
      final shortName = String.fromCharCodes(
        bytes.sublist(offset + 4, offset + 10).takeWhile((b) => b != 0),
      );

      // Null-terminated unit string — 11 bytes
      final unit = String.fromCharCodes(
        bytes.sublist(offset + 10, offset + 21).takeWhile((b) => b != 0),
      );

      final valSize    = bytes[offset + 21];
      final isNegative = bytes[offset + 22] != 0;
      final valAttr    = bytes.length > offset + 23 ? bytes[offset + 23] : 0;

      result.add(SensorInfo(
        channel:    channel,
        sensCode:   sensCode,
        shortName:  shortName,
        unit:       unit,
        valSize:    valSize,
        isNegative: isNegative,
        attributes: SensorAttributes(valAttr),
      ));

      offset += _stride;
    }

    return result;
  }
}

// Value type labels
const List<String> kValueTypeLabel = [
  "LAST", "SUM", "AVG", "MIN", "MAX", "TIME"
];

// Single sensor measurement result
class SensorMeas {
  final int channel;
  final int sensCode;
  final int status;       // 0=OK 1=unavailable 2=error
  final int rawValue;     // Raw value from firmware
  final int valueType;    // 0=LAST 1=SUM 2=AVG 3=MIN 4=MAX 5=TIME
  final String shortName; // Sensor short name (e.g. "BATTR")
  final String unit;      // Measurement unit (e.g. "mV")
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

  // sizeof(BLE_SensorMeas_t) = 27 + 2 (divFactor) = 29 bytes
  static const int _stride = 29;

  static List<SensorMeas> fromBytes(Uint8List bytes) {
    if (bytes.isEmpty) return [];

    final count  = bytes[0];
    final result = <SensorMeas>[];
    int   offset = 1;

    for (int i = 0; i < count; i++) {
      if (offset + _stride > bytes.length) break;

      // channel and sensCode — little-endian uint16
      final channel  = bytes[offset]     | (bytes[offset + 1] << 8);
      final sensCode = bytes[offset + 2] | (bytes[offset + 3] << 8);
      final status   = bytes[offset + 4];

      // value — little-endian int32
      final rawValue = ByteData.sublistView(
        Uint8List.fromList(bytes.sublist(offset + 5, offset + 9)),
      ).getInt32(0, Endian.little);

      final valueType = bytes[offset + 9];

      // Null-terminated short name — 6 bytes
      final shortName = String.fromCharCodes(
        bytes.sublist(offset + 10, offset + 16).takeWhile((b) => b != 0),
      );

      // Null-terminated unit string — 11 bytes
      final unit = String.fromCharCodes(
        bytes.sublist(offset + 16, offset + 27).takeWhile((b) => b != 0),
      );

      final divFactor = bytes.length > offset + 27
          ? (bytes[offset + 27] | (bytes[offset + 28] << 8))
          : 1;

      result.add(SensorMeas(
        channel:   channel,
        sensCode:  sensCode,
        status:    status,
        rawValue:  rawValue,
        valueType: valueType,
        shortName: shortName,
        unit:      unit,
        divFactor: divFactor == 0 ? 1 : divFactor,
      ));

      offset += _stride;
    }

    return result;
  }
}

// ── Sensor settings model ─────────────────────────────────────────────────────
class SensSettings {
  // RAIN
  int rainInputType;      // 0=Rain Gauge, 1=Water Meter RST, 2=Water Meter NRST
  int rainGaugeRes;       // 0=0.1mm, 1=0.2mm, 2=0.5mm
  int waterMeterRes;      // 0=0.1L, 1=1L, 2=10L, 3=100L, 4=1000L
  // SENS inputs
  int sens1Type;
  int sens2Type;
  int sens3Type;
  int sens4Type;
  // Soil media
  int soilMediaType;      // 0=Mineral, 1=Potting, 2=Rockwool, 3=Perlite, 4=Peat
  // Analog sensors
  int analogSens1ScaleEnd;
  int analogSens1Offset;
  int analogSens2ScaleEnd;
  int analogSens2Offset;
  int analogSens3ScaleEnd;
  int analogSens3Offset;
  int analogSens4ScaleEnd;
  int analogSens4Offset;
  // USWS
  int uswsType;           // 0=DC/PI-BUS, 1=UART, 2=PI-BUS
  // REED
  int reedInputType;
  int reedRainGaugeRes;
  int reedWaterMeterRes;
  // TEMP
  int temp1Type;          // 0=Air, 1=Soil, 2=Dry bulb, 3=Wet bulb
  int temp2Type;
  // Features
  bool frostMonitoring;
  bool waterMark;

  SensSettings({
    this.rainInputType      = 0,
    this.rainGaugeRes       = 1,
    this.waterMeterRes      = 1,
    this.sens1Type          = 0,
    this.sens2Type          = 0,
    this.sens3Type          = 0,
    this.sens4Type          = 0,
    this.soilMediaType      = 0,
    this.analogSens1ScaleEnd = 1000,
    this.analogSens1Offset  = 0,
    this.analogSens2ScaleEnd = 1000,
    this.analogSens2Offset  = 0,
    this.analogSens3ScaleEnd = 1000,
    this.analogSens3Offset  = 0,
    this.analogSens4ScaleEnd = 1000,
    this.analogSens4Offset  = 0,
    this.uswsType           = 0,
    this.reedInputType      = 0,
    this.reedRainGaugeRes   = 1,
    this.reedWaterMeterRes  = 1,
    this.temp1Type          = 0,
    this.temp2Type          = 1,
    this.frostMonitoring    = false,
    this.waterMark          = false,
  });

  factory SensSettings.fromBytes(Uint8List bytes) {
    if (bytes.isEmpty) return SensSettings();
    final bd = ByteData.sublistView(bytes);
    int o = 0;

    int u8()  { final v = bytes[o]; o += 1; return v; }
    int u32() { final v = bd.getUint32(o, Endian.little); o += 4; return v; }
    int i32() { final v = bd.getInt32(o, Endian.little); o += 4; return v; }
    void skip(int n) { o += n; }

    final rainInputType       = u8();
    final rainGaugeRes        = u8();
    final waterMeterRes       = u8();
    final sens1Type           = u8();
    final sens2Type           = u8();
    final soilMediaType       = u8();
    final analogSens1ScaleEnd = u32();
    final analogSens1Offset   = i32();
    final analogSens2ScaleEnd = u32();
    final analogSens2Offset   = i32();
    final uswsType            = u8();
    final reedInputType       = u8();
    final reedRainGaugeRes    = u8();
    final reedWaterMeterRes   = u8();
    final frostMonitoring     = u8() == 1;
    final temp1Type           = u8();
    final temp2Type           = u8();
    final sens3Type           = u8();
    final sens4Type           = u8();
    final analogSens3ScaleEnd = u32();
    final analogSens3Offset   = i32();
    final analogSens4ScaleEnd = u32();
    final analogSens4Offset   = i32();
    final waterMark           = u8() == 1;

    return SensSettings(
      rainInputType:       rainInputType,
      rainGaugeRes:        rainGaugeRes,
      waterMeterRes:       waterMeterRes,
      sens1Type:           sens1Type,
      sens2Type:           sens2Type,
      soilMediaType:       soilMediaType,
      analogSens1ScaleEnd: analogSens1ScaleEnd,
      analogSens1Offset:   analogSens1Offset,
      analogSens2ScaleEnd: analogSens2ScaleEnd,
      analogSens2Offset:   analogSens2Offset,
      uswsType:            uswsType,
      reedInputType:       reedInputType,
      reedRainGaugeRes:    reedRainGaugeRes,
      reedWaterMeterRes:   reedWaterMeterRes,
      frostMonitoring:     frostMonitoring,
      temp1Type:           temp1Type,
      temp2Type:           temp2Type,
      sens3Type:           sens3Type,
      sens4Type:           sens4Type,
      analogSens3ScaleEnd: analogSens3ScaleEnd,
      analogSens3Offset:   analogSens3Offset,
      analogSens4ScaleEnd: analogSens4ScaleEnd,
      analogSens4Offset:   analogSens4Offset,
      waterMark:           waterMark,
    );
  }

  Uint8List toBytes() {
    final bd = ByteData(48);
    int o = 0;

    void u8(int v)   { bd.setUint8(o, v & 0xFF); o += 1; }
    void u32(int v)  { bd.setUint32(o, v, Endian.little); o += 4; }
    void i32(int v)  { bd.setInt32(o, v, Endian.little); o += 4; }
    void pad(int n)  { o += n; } // write zeros (ByteData is zero-initialized)

    u8(rainInputType);
    u8(rainGaugeRes);
    u8(waterMeterRes);
    u8(sens1Type);
    u8(sens2Type);
    u8(soilMediaType);
    u32(analogSens1ScaleEnd);
    i32(analogSens1Offset);
    u32(analogSens2ScaleEnd);
    i32(analogSens2Offset);
    u8(uswsType);
    u8(reedInputType);
    u8(reedRainGaugeRes);
    u8(reedWaterMeterRes);
    u8(frostMonitoring ? 1 : 0);
    u8(temp1Type);
    u8(temp2Type);
    u8(sens3Type);
    u8(sens4Type);
    u32(analogSens3ScaleEnd);
    i32(analogSens3Offset);
    u32(analogSens4ScaleEnd);
    i32(analogSens4Offset);
    u8(waterMark ? 1 : 0);

    return bd.buffer.asUint8List();
  }
}

class SysInfo {
  final int    fwVersionHigh;
  final int    fwVersionLow;
  final int    hwVersionHigh;
  final int    hwVersionLow;
  final int    hwIdHigh;
  final int    hwIdLow;
  final int    deviceId;
  final int    serialNumber;
  final String fwRevision;
  final String deviceDesc;
  final bool   measRunning;
  final int    measInterval;
  final int    logInterval;
  final int    transmitInterval;
  final bool   gnssValid;
  final int    latitude;
  final int    longitude;
  final int    altitude;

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

  String get fwVersion => 'v${fwVersionHigh}.${fwVersionLow.toString().padLeft(2, '0')}';
  String get hwVersion => (hwVersionHigh == 0 && hwVersionLow == 0)
      ? 'unknown'
      : 'v${hwVersionHigh}.${hwVersionLow.toString().padLeft(2, '0')}';
  String get hwId => '${hwIdHigh.toString().padLeft(2, '0')}-${hwIdLow.toString().padLeft(4, '0')}';
  String get serial => serialNumber.toRadixString(16).toUpperCase().padLeft(8, '0');

  factory SysInfo.fromBytes(Uint8List bytes) {
    if (bytes.length < 80) return SysInfo._empty();
    final bd = ByteData.sublistView(bytes);
    int o = 0;

    int u8()  { final v = bytes[o]; o++; return v; }
    int u16() { final v = bd.getUint16(o, Endian.little); o += 2; return v; }
    int u32() { final v = bd.getUint32(o, Endian.little); o += 4; return v; }
    int i32() { final v = bd.getInt32(o, Endian.little); o += 4; return v; }
    String str(int len) {
      final s = String.fromCharCodes(
        bytes.sublist(o, o + len).takeWhile((b) => b != 0));
      o += len;
      return s;
    }

    final fwVersionHigh    = u8();
    final fwVersionLow     = u8();
    final hwVersionHigh    = u8();
    final hwVersionLow     = u8();
    final hwIdHigh         = u16();
    final hwIdLow          = u32();
    final deviceId         = u32();
    final serialNumber     = u32();
    final fwRevision       = str(22);
    final deviceDesc       = str(38);
    final measRunning      = u8() == 1;
    final measInterval     = u32();
    final logInterval      = u32();
    final transmitInterval = u32();
    final latitude         = i32();
    final longitude        = i32();
    final altitude         = i32();
    final gnssValid        = u8() == 1;

    return SysInfo(
      fwVersionHigh: fwVersionHigh,
      fwVersionLow:  fwVersionLow,
      hwVersionHigh: hwVersionHigh,
      hwVersionLow:  hwVersionLow,
      hwIdHigh:      hwIdHigh,
      hwIdLow:       hwIdLow,
      deviceId:      deviceId,
      serialNumber:  serialNumber,
      fwRevision:    fwRevision,
      deviceDesc:    deviceDesc,
      measRunning:   measRunning,
      measInterval:  measInterval,
      logInterval:   logInterval,
      transmitInterval: transmitInterval,
      gnssValid:     gnssValid,
      latitude:      latitude,
      longitude:     longitude,
      altitude:      altitude,
    );
  }

  factory SysInfo._empty() => const SysInfo(
    fwVersionHigh: 0, fwVersionLow: 0,
    hwVersionHigh: 0, hwVersionLow: 0,
    hwIdHigh: 0, hwIdLow: 0,
    deviceId: 0, serialNumber: 0,
    fwRevision: '', deviceDesc: '',
    measRunning: false,
    measInterval: 0, logInterval: 0, transmitInterval: 0,
    gnssValid: false, latitude: 0, longitude: 0, altitude: 0,
  );
}

// ── BLE Protocol handler ──────────────────────────────────────────────────────
class BleProtocol {
  final BluetoothDevice device;

  BluetoothCharacteristic? _txChar;  // Write characteristic (FFF2)
  BluetoothCharacteristic? _rxChar;  // Notify characteristic (FFF3)

  // Fragment reassembly buffer — key: (cmd << 8) | seq
  final Map<int, List<BlePacket>> _fragmentBuffer = {};

  // Broadcast stream of fully assembled responses
  final StreamController<BleResponse> _responseController =
      StreamController.broadcast();

  Stream<BleResponse> get responses => _responseController.stream;

  StreamSubscription? _notifySubscription;

// Rolling sequence number (0–255)
  int _seq = 0;

  // Module info retry attempt notifier
  final StreamController<int> _moduleInfoAttemptController =
      StreamController<int>.broadcast();
  Stream<int> get moduleInfoAttempts => _moduleInfoAttemptController.stream;

  BleProtocol({required this.device});

  // ── Setup ──────────────────────────────────────────────────────────────────

  /// Discover FFF2/FFF3 characteristics and subscribe to FFF3 notifications.
  Future<bool> setup(List<BluetoothService> services) async {
    for (final service in services) {
      if (service.uuid.str.toUpperCase().contains(kServiceUUID)) {
        for (final char in service.characteristics) {
          final uuid = char.uuid.str.toUpperCase();
          if (uuid.contains(kTxUUID)) _txChar = char;
          if (uuid.contains(kRxUUID)) _rxChar = char;
        }
      }
    }

    if (_txChar == null || _rxChar == null) {
      debugPrint("[BLE] Characteristics not found");
      return false;
    }

    // Enable notifications on FFF3
    await _rxChar!.setNotifyValue(true);
    _notifySubscription = _rxChar!.onValueReceived.listen(_onDataReceived);

    debugPrint("[BLE] Protocol ready — FFF3 notifying: ${_rxChar!.isNotifying}");
    return true;
  }

void dispose() {
    _notifySubscription?.cancel();
    _responseController.close();
    _moduleInfoAttemptController.close();
  }

  // ── Receive & reassemble fragments ─────────────────────────────────────────

  void _onDataReceived(List<int> data) {
    if (data.length < kHeaderSize) {
      debugPrint("[BLE] Packet too short: ${data.length} bytes");
      return;
    }

    final int cmd   = data[0];
    final int seq   = data[1];
    final int len   = data[2];
    final int chk   = data[3];
    final int fragN = data[4];
    final int fragT = data[5];

    // Validate header checksum
    final int calcChk = (cmd ^ seq ^ len) & 0xFF;
    if (calcChk != chk) {
      debugPrint("[BLE] Invalid checksum: got $chk expected $calcChk");
      return;
    }

    final Uint8List payload = Uint8List.fromList(
      data.sublist(kHeaderSize, kHeaderSize + len),
    );

    debugPrint("[BLE] Fragment $fragN/$fragT cmd=0x${cmd.toRadixString(16)}");

    // Single packet — emit directly without reassembly
    if (fragT == 1) {
      _responseController.add(BleResponse(cmd: cmd, seq: seq, payload: payload));
      return;
    }

    // Multi-fragment — accumulate until all fragments arrive
    final int key = (cmd << 8) | seq;
    _fragmentBuffer[key] ??= [];
    _fragmentBuffer[key]!.add(BlePacket(
      cmd: cmd, seq: seq, fragN: fragN, fragT: fragT, payload: payload,
    ));

    if (_fragmentBuffer[key]!.length == fragT) {
      // Sort by fragment index and concatenate payloads
      _fragmentBuffer[key]!.sort((a, b) => a.fragN.compareTo(b.fragN));

      final assembled = BytesBuilder();
      for (final frag in _fragmentBuffer[key]!) {
        assembled.add(frag.payload);
      }

      _fragmentBuffer.remove(key);

      _responseController.add(BleResponse(
        cmd: cmd,
        seq: seq,
        payload: assembled.toBytes(),
      ));

      debugPrint("[BLE] Assembled $fragT fragments — total ${assembled.length} bytes");
    }
  }

  // ── Send command ───────────────────────────────────────────────────────────

  /// Build and send a BLE command packet over FFF2.
  /// The app always sends single-fragment packets (frag_n=0, frag_t=1).
  Future<bool> sendCommand(int cmd, {Uint8List? payload}) async {
    if (_txChar == null) {
      debugPrint("[BLE] TX characteristic not ready");
      return false;
    }

    final int seq      = _seq++ & 0xFF;
    _lastCmdSeq        = seq;
    final Uint8List data = payload ?? Uint8List(0);

    // BLE write limit: MTU(223) - ATT overhead(3) = 220 bytes max per write
    // 220 - 6 (header) = 214 bytes max payload per fragment
    const int maxChunk = 214;
    final int totalFrags = data.isEmpty
        ? 1
        : ((data.length + maxChunk - 1) ~/ maxChunk);

    debugPrint("[BLE] Sending cmd=0x${cmd.toRadixString(16)} seq=$seq totalLen=${data.length} fragments=$totalFrags");

    for (int fragN = 0; fragN < totalFrags; fragN++) {
      final int offset = fragN * maxChunk;
      final int end    = (offset + maxChunk).clamp(0, data.length);
      final Uint8List chunk = data.isEmpty
          ? Uint8List(0)
          : Uint8List.fromList(data.sublist(offset, end));

      final int len = chunk.length;
      final int chk = (cmd ^ seq ^ len) & 0xFF;

      // Build 6-byte header + chunk
      final builder = BytesBuilder();
      builder.addByte(cmd);
      builder.addByte(seq);
      builder.addByte(len);
      builder.addByte(chk);
      builder.addByte(fragN);       // frag_n
      builder.addByte(totalFrags);  // frag_t
      if (chunk.isNotEmpty) builder.add(chunk);

      try {
        await _txChar!.write(builder.toBytes(), withoutResponse: false);
        debugPrint("[BLE] Sent fragment ${fragN + 1}/$totalFrags len=$len");
      } catch (e) {
        debugPrint("[BLE] Send error on fragment ${fragN + 1}: $e");
        return false;
      }

      // Wait for FRAG_ACK before sending next fragment
      if (fragN < totalFrags - 1) {
        final fragAck = await waitResponse(
          expectedCmd: 0x8F,
          timeout: const Duration(seconds: 3),
        );
        if (fragAck == null) {
          debugPrint("[BLE] FRAG_ACK timeout on fragment ${fragN + 1}");
          return false;
        }
        debugPrint("[BLE] FRAG_ACK received — sending fragment ${fragN + 2}");
      }
    }

    return true;
  }

  // ── Wait for response ──────────────────────────────────────────────────────
  int _lastCmdSeq = -1;
  /// Wait for a specific response command on the notification stream.
  /// Only accepts responses with seq matching the last sent command.
  Future<BleResponse?> waitResponse({
    required int expectedCmd,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    try {
      // Accept expected command or NACK — prevents blocking on error responses
      return await responses
          .where((r) =>
              (r.cmd == expectedCmd || r.cmd == CMD_NACK) &&
              r.seq == _lastCmdSeq)
          .first
          .timeout(timeout);
    } catch (e) {
      debugPrint("[BLE] Timeout waiting for cmd=0x${expectedCmd.toRadixString(16)}");
      return null;
    }
  }

  // ── High-level commands ────────────────────────────────────────────────────

  /// Read the LTE configuration from the station.
  /// Discard any pending responses still in the stream buffer.
  void _flushResponses() {
    _fragmentBuffer.clear();
  }

    /// Send a command and wait for ACK, retrying once on NACK.
  /// Returns the ACK response or null on failure.
  /*Future<BleResponse?> _sendAndAck(int cmd, {Uint8List? payload}) async {
    await sendCommand(cmd, payload: payload);

    BleResponse? ack;
    try {
      ack = await responses
          .where((r) =>
              (r.cmd == CMD_ACK || r.cmd == CMD_NACK) &&
              r.seq == _lastCmdSeq)
          .first
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      debugPrint("[BLE] _sendAndAck: ACK timeout cmd=0x${cmd.toRadixString(16)}");
      return null;
    }

    if (ack.cmd == CMD_NACK) {
      debugPrint("[BLE] _sendAndAck: NACK — retrying once...");
      _flushResponses();
      await Future.delayed(const Duration(milliseconds: 800));
      await sendCommand(cmd, payload: payload);
      try {
        ack = await responses
            .where((r) =>
                (r.cmd == CMD_ACK || r.cmd == CMD_NACK) &&
                r.seq == _lastCmdSeq)
            .first
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        debugPrint("[BLE] _sendAndAck: retry ACK timeout");
        return null;
      }
      if (ack.cmd == CMD_NACK) {
        debugPrint("[BLE] _sendAndAck: retry NACK — aborting");
        return null;
      }
    }

    if (ack.payload.length < 2 || ack.payload[1] != BLE_ERR_OK) {
      debugPrint("[BLE] _sendAndAck: ACK error code ${ack.payload.elementAtOrNull(1)}");
      return null;
    }

    return ack;
  }*/

  Future<BleResponse?> getConfig() async {
    for (int attempt = 1; attempt <= 3; attempt++) {
      _flushResponses();
      await Future.delayed(Duration(milliseconds: attempt == 1 ? 500 : 800));
      await sendCommand(CMD_GET_CONFIG);
      final ack = await waitResponse(expectedCmd: CMD_ACK);
      if (ack == null) {
        debugPrint("[BLE] getConfig: ACK timeout attempt $attempt/3");
        continue;
      }
      if (ack.cmd == CMD_NACK) {
        debugPrint("[BLE] getConfig: NACK attempt $attempt/3 — retrying");
        continue;
      }
      if (ack.payload.length < 2 || ack.payload[1] != BLE_ERR_OK) {
        debugPrint("[BLE] getConfig: ACK error attempt $attempt/3");
        continue;
      }
      final resp = await waitResponse(
        expectedCmd: CMD_CONFIG_RESP,
        timeout: const Duration(seconds: 10),
      );
      if (resp == null) {
        debugPrint("[BLE] getConfig: response timeout attempt $attempt/3");
        continue;
      }
      if (attempt > 1) debugPrint("[BLE] getConfig: success on attempt $attempt/3");
      return resp;
    }
    debugPrint("[BLE] getConfig: all 3 attempts failed");
    return null;
  }

  /// Write a new LTE configuration to the station.
  Future<bool> setConfig(Uint8List configPayload) async {
    for (int attempt = 1; attempt <= 3; attempt++) {
      _flushResponses();
      await Future.delayed(Duration(milliseconds: attempt == 1 ? 500 : 800));
      await sendCommand(CMD_SET_CONFIG, payload: configPayload);
      final ack = await waitResponse(expectedCmd: CMD_ACK);
      if (ack == null) {
        debugPrint("[BLE] setConfig: ACK timeout attempt $attempt/3");
        continue;
      }
      if (ack.cmd == CMD_NACK) {
        debugPrint("[BLE] setConfig: NACK attempt $attempt/3 — retrying");
        continue;
      }
      if (ack.payload.length < 2 || ack.payload[1] != BLE_ERR_OK) {
        debugPrint("[BLE] setConfig: ACK error attempt $attempt/3");
        continue;
      }
      if (attempt > 1) debugPrint("[BLE] setConfig: success on attempt $attempt/3");
      return true;
    }
    debugPrint("[BLE] setConfig: all 3 attempts failed");
    return false;
  }

  /// Read the latest weather sensor data from the station.
  Future<BleResponse?> getData() async {
    _flushResponses();
    await sendCommand(CMD_GET_DATA);
    final ack = await waitResponse(expectedCmd: CMD_ACK);
    if (ack == null || ack.payload[1] != BLE_ERR_OK) return null;
    return waitResponse(expectedCmd: CMD_DATA_RESP);
  }

  /// Trigger a system reboot on the station.
  Future<bool> reboot() async {
    _flushResponses();
    await sendCommand(CMD_REBOOT);
    final ack = await waitResponse(expectedCmd: CMD_ACK);
    return ack != null && ack.payload[1] == BLE_ERR_OK;
  }

  /// Reset the station configuration to factory defaults.
  Future<bool> resetConfig() async {
    _flushResponses();
    await sendCommand(CMD_RESET_CONFIG);
    final ack = await waitResponse(expectedCmd: CMD_ACK);
    return ack != null && ack.payload[1] == BLE_ERR_OK;
  }

  /// Request the IoT module type (LTE, WiFi, LoRa).
  /// Retries up to 3 times with increasing delays to handle firmware startup.
  Future<ModuleType> getModuleInfo() async {
    for (int attempt = 1; attempt <= 3; attempt++) {
      _flushResponses();
      _moduleInfoAttemptController.add(attempt);
      // Increasing delay between attempts to let firmware settle
      await Future.delayed(Duration(milliseconds: 500 * attempt));
      if (attempt > 1) {
        debugPrint("[BLE] getModuleInfo: retry $attempt/3...");
      }
      await sendCommand(CMD_GET_MODULE_INFO);
      final ack = await waitResponse(expectedCmd: CMD_ACK);
      if (ack == null || ack.cmd == CMD_NACK || ack.payload[1] != BLE_ERR_OK) {
        debugPrint("[BLE] getModuleInfo: ACK failed attempt $attempt/3");
        continue;
      }
      final resp = await waitResponse(expectedCmd: CMD_MODULE_INFO_RESP);
      if (resp == null || resp.payload.isEmpty) {
        debugPrint("[BLE] getModuleInfo: no response attempt $attempt/3");
        continue;
      }
      final type = ModuleType.fromValue(resp.payload[0].toSigned(8));
      if (type != ModuleType.unknown) {
        if (attempt > 1) debugPrint("[BLE] getModuleInfo: success on attempt $attempt/3");
        return type;
      }
    }
    debugPrint("[BLE] getModuleInfo: all 3 attempts failed");
    return ModuleType.unknown;
  }

  /// Request the list of configured sensors from the station.
  /// Returns an empty list on timeout or error.
  Future<List<SensorInfo>> getSensorList() async {
    for (int attempt = 1; attempt <= 3; attempt++) {
      _flushResponses();
      await Future.delayed(Duration(milliseconds: attempt == 1 ? 500 : 800));
      await sendCommand(CMD_GET_SENSOR_LIST);
      final ack = await waitResponse(expectedCmd: CMD_ACK);
      if (ack == null) {
        debugPrint("[BLE] getSensorList: ACK timeout attempt $attempt/3");
        continue;
      }
      if (ack.cmd == CMD_NACK) {
        debugPrint("[BLE] getSensorList: NACK attempt $attempt/3 — retrying");
        continue;
      }
      if (ack.payload.length < 2 || ack.payload[1] != BLE_ERR_OK) {
        debugPrint("[BLE] getSensorList: ACK error attempt $attempt/3");
        continue;
      }
      final resp = await waitResponse(
        expectedCmd: CMD_SENSOR_LIST_RESP,
        timeout: const Duration(seconds: 15),
      );
      if (resp == null) {
        debugPrint("[BLE] getSensorList: response timeout attempt $attempt/3");
        continue;
      }
      final sensors = SensorInfo.fromBytes(resp.payload);
      debugPrint("[BLE] getSensorList: received ${sensors.length} sensors");
      if (attempt > 1) debugPrint("[BLE] getSensorList: success on attempt $attempt/3");
      return sensors;
    }
    debugPrint("[BLE] getSensorList: all 3 attempts failed");
    return [];
  }

  /// Run a sensor test on the station and return all measured values.
  /// Allow extra timeout as measurements take time.
  /*Future<List<SensorMeas>> runSensorTest() async {
    _flushResponses();
    await Future.delayed(const Duration(milliseconds: 600));
    final ack = await _sendAndAck(CMD_SENSOR_TEST);
    if (ack == null) return [];
    final resp = await waitResponse(
      expectedCmd: CMD_SENSOR_TEST_RESP,
      timeout: const Duration(seconds: 30),
    );
    if (resp == null) return [];
    return SensorMeas.fromBytes(resp.payload);
  }*/

  /// Run a sensor test on the station and return all measured values.
  /// Allow extra timeout as measurements take time.
  Future<List<SensorMeas>> runSensorTest() async {
    _flushResponses();
    await Future.delayed(const Duration(milliseconds: 600));
    await sendCommand(CMD_SENSOR_TEST);

    // Wait for ACK or NACK — short timeout, NACK means invalid checksum
    BleResponse? ack;
    try {
      ack = await responses
          .where((r) =>
              (r.cmd == CMD_ACK || r.cmd == CMD_NACK) &&
              r.seq == _lastCmdSeq)
          .first
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      debugPrint("[BLE] runSensorTest: ACK timeout");
      return [];
    }

    if (ack.cmd == CMD_NACK) {
      debugPrint("[BLE] runSensorTest: NACK — retrying once...");
      _flushResponses();
      await Future.delayed(const Duration(milliseconds: 800));
      await sendCommand(CMD_SENSOR_TEST);
      try {
        ack = await responses
            .where((r) =>
                (r.cmd == CMD_ACK || r.cmd == CMD_NACK) &&
                r.seq == _lastCmdSeq)
            .first
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        debugPrint("[BLE] runSensorTest: retry ACK timeout");
        return [];
      }
      if (ack.cmd == CMD_NACK) {
        debugPrint("[BLE] runSensorTest: retry NACK — aborting");
        return [];
      }
    }

    if (ack.payload.length < 2 || ack.payload[1] != BLE_ERR_OK) {
      debugPrint("[BLE] runSensorTest: ACK error code ${ack.payload.elementAtOrNull(1)}");
      return [];
    }

    // ACK ok — now wait for the actual measurement response
    final resp = await waitResponse(
      expectedCmd: CMD_SENSOR_TEST_RESP,
      timeout: const Duration(seconds: 30),
    );
    if (resp == null) {
      debugPrint("[BLE] runSensorTest: response timeout");
      return [];
    }
    final measurements = SensorMeas.fromBytes(resp.payload);
    debugPrint("[BLE] runSensorTest: received ${measurements.length} measurements");
    return measurements;
  }

    /// Read sensor settings from the station.
  Future<SensSettings?> getSensSettings() async {
    for (int attempt = 1; attempt <= 3; attempt++) {
      _flushResponses();
      await Future.delayed(Duration(milliseconds: attempt == 1 ? 500 : 800));
      await sendCommand(CMD_GET_SENS_SETTINGS);
      final ack = await waitResponse(expectedCmd: CMD_ACK);
      if (ack == null) {
        debugPrint("[BLE] getSensSettings: ACK timeout attempt $attempt/3");
        continue;
      }
      if (ack.cmd == CMD_NACK) {
        debugPrint("[BLE] getSensSettings: NACK attempt $attempt/3 — retrying");
        continue;
      }
      if (ack.payload.length < 2 || ack.payload[1] != BLE_ERR_OK) {
        debugPrint("[BLE] getSensSettings: ACK error attempt $attempt/3");
        continue;
      }
      final resp = await waitResponse(
        expectedCmd: CMD_SENS_SETTINGS_RESP,
        timeout: const Duration(seconds: 10),
      );
      if (resp == null) {
        debugPrint("[BLE] getSensSettings: response timeout attempt $attempt/3");
        continue;
      }
      if (attempt > 1) debugPrint("[BLE] getSensSettings: success on attempt $attempt/3");
      return SensSettings.fromBytes(resp.payload);
    }
    debugPrint("[BLE] getSensSettings: all 3 attempts failed");
    return null;
  }

  Future<bool> setSensSettings(SensSettings settings) async {
    for (int attempt = 1; attempt <= 3; attempt++) {
      _flushResponses();
      await Future.delayed(Duration(milliseconds: attempt == 1 ? 500 : 800));
      final bytes = settings.toBytes();
      debugPrint("[BLE] setSensSettings: sending ${bytes.length} bytes attempt $attempt/3");
      await sendCommand(CMD_SET_SENS_SETTINGS, payload: bytes);
      final ack = await waitResponse(expectedCmd: CMD_ACK);
      if (ack == null) {
        debugPrint("[BLE] setSensSettings: ACK timeout attempt $attempt/3");
        continue;
      }
      if (ack.cmd == CMD_NACK) {
        debugPrint("[BLE] setSensSettings: NACK attempt $attempt/3 — retrying");
        continue;
      }
      if (ack.payload.length < 2 || ack.payload[1] != BLE_ERR_OK) {
        debugPrint("[BLE] setSensSettings: ACK error attempt $attempt/3");
        continue;
      }
      if (attempt > 1) debugPrint("[BLE] setSensSettings: success on attempt $attempt/3");
      return true;
    }
    debugPrint("[BLE] setSensSettings: all 3 attempts failed");
    return false;
  }

  /*Future<SysInfo?> getSysInfo() async {
    _flushResponses();
    await Future.delayed(const Duration(milliseconds: 600));
    final ack = await _sendAndAck(CMD_GET_SYS_INFO);
    if (ack == null) return null;
    final resp = await waitResponse(
      expectedCmd: CMD_SYS_INFO_RESP,
      timeout: const Duration(seconds: 3),
    );
    if (resp == null) {
      debugPrint("[BLE] getSysInfo: response timeout");
      return null;
    }
    return SysInfo.fromBytes(resp.payload);
  }*/

  Future<SysInfo?> getSysInfo() async {
    for (int attempt = 1; attempt <= 3; attempt++) {
      _flushResponses();
      await Future.delayed(Duration(milliseconds: attempt == 1 ? 500 : 800));
      await sendCommand(CMD_GET_SYS_INFO);

      final ack = await waitResponse(expectedCmd: CMD_ACK);
      if (ack == null) {
        debugPrint("[BLE] getSysInfo: ACK timeout attempt $attempt/3");
        continue;
      }
      if (ack.cmd == CMD_NACK) {
        debugPrint("[BLE] getSysInfo: NACK attempt $attempt/3 — retrying");
        continue;
      }
      if (ack.payload.length < 2 || ack.payload[1] != BLE_ERR_OK) {
        debugPrint("[BLE] getSysInfo: ACK error attempt $attempt/3");
        continue;
      }

      final resp = await waitResponse(
        expectedCmd: CMD_SYS_INFO_RESP,
        timeout: const Duration(seconds: 10),
      );
      if (resp == null) {
        debugPrint("[BLE] getSysInfo: response timeout attempt $attempt/3");
        continue;
      }

      if (attempt > 1) debugPrint("[BLE] getSysInfo: success on attempt $attempt/3");
      return SysInfo.fromBytes(resp.payload);
    }
    debugPrint("[BLE] getSysInfo: all 3 attempts failed");
    return null;
  }

}



// ── Module type ───────────────────────────────────────────────────────────────
enum ModuleType {
  unknown(-1, "Unknown", Icons.help_outline),
  lteIot(0,   "LTE-IoT", Icons.cell_tower),
  wifi(1,     "WiFi",    Icons.wifi),
  lora(2,     "LoRa",    Icons.router);

  final int value;
  final String label;
  final IconData icon;
  const ModuleType(this.value, this.label, this.icon);

  static ModuleType fromValue(int v) => ModuleType.values.firstWhere(
        (e) => e.value == v,
        orElse: () => ModuleType.unknown,
      );
}