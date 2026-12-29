import 'dart:typed_data';

// ── RAT options ───────────────────────────────────────────────────────────────
enum LteRat {
  catM1(0, "CAT-M1"),
  nb1(1, "NB1"),
  gsm(2, "GSM"),
  auto(3, "Auto"),
  onlyCatM1(4, "Only CAT-M1"),
  onlyNb1(5, "Only NB1"),
  onlyGsm(6, "Only GSM"),
  onlyLte(7, "Only LTE"),
  only3g(8, "Only 3G");

  final int value;
  final String label;
  const LteRat(this.value, this.label);
  static LteRat fromValue(int v) =>
      LteRat.values.firstWhere((e) => e.value == v, orElse: () => LteRat.auto);
}

// ── Protocol options ──────────────────────────────────────────────────────────
enum LteProtocol {
  udp(0, "UDP"),
  tcp(1, "TCP");

  final int value;
  final String label;
  const LteProtocol(this.value, this.label);
  static LteProtocol fromValue(int v) =>
      LteProtocol.values.firstWhere((e) => e.value == v, orElse: () => LteProtocol.tcp);
}

// ── Antenna options ───────────────────────────────────────────────────────────
enum LteAntenna {
  onboard(0, "Onboard"),
  external(1, "External");

  final int value;
  final String label;
  const LteAntenna(this.value, this.label);
  static LteAntenna fromValue(int v) =>
      LteAntenna.values.firstWhere((e) => e.value == v, orElse: () => LteAntenna.onboard);
}

// ── SIM options ───────────────────────────────────────────────────────────────
enum LteSim {
  uSim(0, "uSIM"),
  eSim(1, "eSIM");

  final int value;
  final String label;
  const LteSim(this.value, this.label);
  static LteSim fromValue(int v) =>
      LteSim.values.firstWhere((e) => e.value == v, orElse: () => LteSim.uSim);
}

// ── LTE Config model ──────────────────────────────────────────────────────────
class LteConfig {
  String   ipAddr;
  int      remotePort;
  String   apnName;
  String   login;
  String   password;
  int      registrationTimeout;
  int      mccMnc;
  LteRat   rat;
  LteProtocol dataTransferProtocol;
  String   customRemoteAddress;
  int      customRemotePort;
  LteAntenna antennaSelection;
  bool     failoverConnection;
  int      customTcpPayloadLimit;
  String   wifiSsid;
  String   wifiPassword;
  LteSim   simSelection;

  LteConfig({
    this.ipAddr                = "80.122.185.10",
    this.remotePort            = 44441,
    this.apnName               = "",
    this.login                 = "",
    this.password              = "",
    this.registrationTimeout   = 240,
    this.mccMnc                = 0,
    this.rat                   = LteRat.auto,
    this.dataTransferProtocol  = LteProtocol.tcp,
    this.customRemoteAddress   = "",
    this.customRemotePort      = 0,
    this.antennaSelection      = LteAntenna.onboard,
    this.failoverConnection    = true,
    this.customTcpPayloadLimit = 4200,
    this.wifiSsid              = "",
    this.wifiPassword          = "",
    this.simSelection          = LteSim.uSim,
  });

  // ── Deserialize from BLE bytes ─────────────────────────────────────────────
  factory LteConfig.fromBytes(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    int offset = 0;

    String readString(int maxLen) {
      final end = bytes.sublist(offset, offset + maxLen).indexOf(0);
      final str = String.fromCharCodes(
        bytes.sublist(offset, offset + (end == -1 ? maxLen : end)),
      );
      offset += maxLen;
      return str;
    }

    int readUint32() {
      final v = data.getUint32(offset, Endian.little);
      offset += 4;
      return v;
    }

    int readUint8() {
      final v = bytes[offset];
      offset += 1;
      return v;
    }

    return LteConfig(
      ipAddr:                readString(16),
      remotePort:            readUint32(),
      apnName:               readString(64),
      login:                 readString(25),
      password:              readString(25),
      registrationTimeout:   readUint32(),
      mccMnc:                readUint32(),
      rat:                   LteRat.fromValue(readUint8()),
      dataTransferProtocol:  LteProtocol.fromValue(readUint8()),
      customRemoteAddress:   readString(64),
      customRemotePort:      readUint32(),
      antennaSelection:      LteAntenna.fromValue(readUint8()),
      failoverConnection:    readUint8() == 1,
      customTcpPayloadLimit: readUint32(),
      wifiSsid:              readString(33),
      wifiPassword:          readString(65),
      simSelection:          LteSim.fromValue(readUint8()),
    );
  }

  // ── Serialize to BLE bytes ─────────────────────────────────────────────────
  Uint8List toBytes() {
    final builder = BytesBuilder();

    void writeString(String s, int maxLen) {
      final bytes = s.codeUnits.take(maxLen - 1).toList();
      builder.add(bytes);
      for (int i = bytes.length; i < maxLen; i++) builder.addByte(0);
    }

    void writeUint32(int v) {
      final bd = ByteData(4)..setUint32(0, v, Endian.little);
      builder.add(bd.buffer.asUint8List());
    }

    void writeUint8(int v) => builder.addByte(v & 0xFF);

    writeString(ipAddr,               16);
    writeUint32(remotePort);
    writeString(apnName,              64);
    writeString(login,                25);
    writeString(password,             25);
    writeUint32(registrationTimeout);
    writeUint32(mccMnc);
    writeUint8(rat.value);
    writeUint8(dataTransferProtocol.value);
    writeString(customRemoteAddress,  64);
    writeUint32(customRemotePort);
    writeUint8(antennaSelection.value);
    writeUint8(failoverConnection ? 1 : 0);
    writeUint32(customTcpPayloadLimit);
    writeString(wifiSsid,             33);
    writeString(wifiPassword,         65);
    writeUint8(simSelection.value);

    return builder.toBytes();
  }
}