import 'parse.dart';

/// `smartcurtain/device` — read only (ESP32 heartbeat).
class DeviceStatus {
  const DeviceStatus({
    required this.online,
    required this.lastSeen,
    required this.wifiStrength,
    required this.firmwareVersion,
  });

  final bool online;

  /// Unix ms.
  final int lastSeen;

  /// dBm, e.g. -62.
  final int wifiStrength;

  final String firmwareVersion;

  /// Default is offline — the safe assumption before any heartbeat arrives.
  static const empty = DeviceStatus(
    online: false,
    lastSeen: 0,
    wifiStrength: 0,
    firmwareVersion: '—',
  );

  factory DeviceStatus.fromMap(Map<String, Object?> map) => DeviceStatus(
    online: asBool(map['online']),
    lastSeen: asInt(map['lastSeen']),
    wifiStrength: asInt(map['wifiStrength']),
    firmwareVersion: asString(map['firmwareVersion'], '—'),
  );

  /// A friendly signal label instead of raw dBm (Section 5.4).
  WifiQuality get wifiQuality => WifiQuality.fromDbm(wifiStrength);
}

/// Wi-Fi signal strength expressed in bars / a plain label rather than dBm.
enum WifiQuality {
  none('No signal', 0),
  weak('Weak', 1),
  fair('Fair', 2),
  good('Good', 3),
  strong('Strong', 4);

  const WifiQuality(this.label, this.bars);
  final String label;
  final int bars;

  static WifiQuality fromDbm(int dbm) {
    if (dbm == 0) return WifiQuality.none;
    if (dbm >= -55) return WifiQuality.strong;
    if (dbm >= -65) return WifiQuality.good;
    if (dbm >= -75) return WifiQuality.fair;
    return WifiQuality.weak;
  }
}
