// Command and response codes of the METOS 5 BLE interface v1.
// Source of truth: the station firmware's BLE interface definition (Pessl Instruments, internal).
//
// Codes 0x0A and 0x0D are never used as command codes: they are the ASCII
// LF/CR bytes of the AT interface between the MCU and the BLE module.

class MetosCmd {
  MetosCmd._();

  // App -> firmware
  static const int getConfig = 0x01;
  static const int setConfig = 0x02;
  static const int getData = 0x03;
  static const int reboot = 0x04;
  static const int resetConfig = 0x05;
  static const int getModuleInfo = 0x06;
  static const int getSensorList = 0x07;
  static const int sensorTest = 0x08;
  static const int getSensSettings = 0x09;
  static const int setSensSettings = 0x0B;
  static const int getSysInfo = 0x0C;
  static const int newSensCfg = 0x0E; // rebuild the sensor map (terminal menu option 8)

  // Firmware -> app
  static const int ack = 0x80;
  static const int nack = 0x81;
  static const int configResp = 0x82;
  static const int dataResp = 0x83;
  static const int moduleInfoResp = 0x84;
  static const int sensorListResp = 0x85;
  static const int sensorTestResp = 0x86;
  static const int sensSettingsResp = 0x87;
  static const int sysInfoResp = 0x88;
  static const int newSensCfgResp = 0x89;
  static const int fragAck = 0x8F;

  static String name(int code) => _names[code] ?? '0x${code.toRadixString(16)}';

  static const Map<int, String> _names = {
    getConfig: 'GET_CONFIG',
    setConfig: 'SET_CONFIG',
    getData: 'GET_DATA',
    reboot: 'REBOOT',
    resetConfig: 'RESET_CONFIG',
    getModuleInfo: 'GET_MODULE_INFO',
    getSensorList: 'GET_SENSOR_LIST',
    sensorTest: 'SENSOR_TEST',
    getSensSettings: 'GET_SENS_SETTINGS',
    setSensSettings: 'SET_SENS_SETTINGS',
    getSysInfo: 'GET_SYS_INFO',
    newSensCfg: 'NEW_SENS_CFG',
  };
}

/// Error codes in the second byte of an ACK payload ([cmd, err]).
class MetosError {
  MetosError._();
  static const int ok = 0x00;
  static const int invalidCmd = 0x01;
  static const int invalidLen = 0x02;
  static const int invalidChk = 0x03;
  static const int invalidValue = 0x04; // a field is outside its allowed range

  static String describe(int code) => switch (code) {
        ok => 'OK',
        invalidCmd => 'invalid command',
        invalidLen => 'invalid length',
        invalidChk => 'invalid checksum',
        invalidValue => 'value out of range',
        _ => 'error 0x${code.toRadixString(16)}',
      };
}
