/// Communication module built into the station (GET_MODULE_INFO).
/// Origin: author's prototype; the icon moved to the UI layer.
enum ModuleType {
  unknown(-1, 'Unknown'),
  lteIot(0, 'LTE-IoT'),
  wifi(1, 'WiFi'),
  lora(2, 'LoRa');

  final int value;
  final String label;
  const ModuleType(this.value, this.label);

  static ModuleType fromValue(int v) =>
      ModuleType.values.firstWhere((e) => e.value == v, orElse: () => ModuleType.unknown);

  /// LTE-IoT and WiFi stations have a configurable data connection.
  bool get hasConfig => this == lteIot || this == wifi;
}
