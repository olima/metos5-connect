// Sensor input settings (GET/SET_SENS_SETTINGS), 48 bytes on the wire.
// Origin: author's prototype (prototype/utils/ble_protocol.dart), unchanged
// layout; copy() added so the UI can edit a copy and discard changes.

import 'dart:typed_data';

class SensSettings {
  static const int byteLength = 48;

  // RAIN
  int rainInputType; // 0=Rain Gauge, 1=Water Meter RST, 2=Water Meter NRST
  int rainGaugeRes; // 0=0.1mm, 1=0.2mm, 2=0.5mm
  int waterMeterRes; // 0=0.1L, 1=1L, 2=10L, 3=100L, 4=1000L
  // SENS inputs
  int sens1Type;
  int sens2Type;
  int sens3Type;
  int sens4Type;
  // Soil media
  int soilMediaType; // 0=Mineral, 1=Potting, 2=Rockwool, 3=Perlite, 4=Peat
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
  int uswsType; // 0=DC/PI-BUS, 1=UART, 2=PI-BUS
  // REED
  int reedInputType;
  int reedRainGaugeRes;
  int reedWaterMeterRes;
  // TEMP
  int temp1Type; // 0=Air, 1=Soil, 2=Dry bulb, 3=Wet bulb
  int temp2Type;
  // Features
  bool frostMonitoring;
  bool waterMark;

  SensSettings({
    this.rainInputType = 0,
    this.rainGaugeRes = 1,
    this.waterMeterRes = 1,
    this.sens1Type = 0,
    this.sens2Type = 0,
    this.sens3Type = 0,
    this.sens4Type = 0,
    this.soilMediaType = 0,
    this.analogSens1ScaleEnd = 1000,
    this.analogSens1Offset = 0,
    this.analogSens2ScaleEnd = 1000,
    this.analogSens2Offset = 0,
    this.analogSens3ScaleEnd = 1000,
    this.analogSens3Offset = 0,
    this.analogSens4ScaleEnd = 1000,
    this.analogSens4Offset = 0,
    this.uswsType = 0,
    this.reedInputType = 0,
    this.reedRainGaugeRes = 1,
    this.reedWaterMeterRes = 1,
    this.temp1Type = 0,
    this.temp2Type = 1,
    this.frostMonitoring = false,
    this.waterMark = false,
  });

  factory SensSettings.fromBytes(Uint8List bytes) {
    if (bytes.length < byteLength) {
      throw FormatException('Sensor settings: ${bytes.length} of $byteLength bytes');
    }
    final bd = ByteData.sublistView(bytes);
    var o = 0;
    int u8() => bytes[o++];
    int u32() {
      final v = bd.getUint32(o, Endian.little);
      o += 4;
      return v;
    }

    int i32() {
      final v = bd.getInt32(o, Endian.little);
      o += 4;
      return v;
    }

    final s = SensSettings();
    s.rainInputType = u8();
    s.rainGaugeRes = u8();
    s.waterMeterRes = u8();
    s.sens1Type = u8();
    s.sens2Type = u8();
    s.soilMediaType = u8();
    s.analogSens1ScaleEnd = u32();
    s.analogSens1Offset = i32();
    s.analogSens2ScaleEnd = u32();
    s.analogSens2Offset = i32();
    s.uswsType = u8();
    s.reedInputType = u8();
    s.reedRainGaugeRes = u8();
    s.reedWaterMeterRes = u8();
    s.frostMonitoring = u8() == 1;
    s.temp1Type = u8();
    s.temp2Type = u8();
    s.sens3Type = u8();
    s.sens4Type = u8();
    s.analogSens3ScaleEnd = u32();
    s.analogSens3Offset = i32();
    s.analogSens4ScaleEnd = u32();
    s.analogSens4Offset = i32();
    s.waterMark = u8() == 1;
    return s;
  }

  Uint8List toBytes() {
    final bd = ByteData(byteLength);
    var o = 0;
    void u8(int v) => bd.setUint8(o++, v & 0xFF);
    void u32(int v) {
      bd.setUint32(o, v, Endian.little);
      o += 4;
    }

    void i32(int v) {
      bd.setInt32(o, v, Endian.little);
      o += 4;
    }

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
    // remaining bytes stay 0 (reserved)
    return bd.buffer.asUint8List();
  }

  SensSettings copy() => SensSettings.fromBytes(toBytes());
}
