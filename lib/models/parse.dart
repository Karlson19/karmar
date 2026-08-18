/// Defensive parsing helpers for Firebase Realtime Database values.
///
/// RTDB hands back loosely typed `Object?` values: a number may arrive as `int`
/// or `double`, a boolean may be missing entirely, a whole node may be `null`
/// before the ESP32 has ever written it. Every model parses through these so a
/// half-populated or absent node never crashes the UI.
library;

double asDouble(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

int asInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.round();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

bool asBool(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v.toLowerCase() == 'true';
  return fallback;
}

String asString(Object? v, [String fallback = '']) {
  if (v is String) return v;
  if (v == null) return fallback;
  return v.toString();
}

/// Normalises a RTDB snapshot value into a `Map<String, Object?>`.
/// Returns an empty map for `null` or unexpected shapes.
Map<String, Object?> asMap(Object? v) {
  if (v is Map) {
    return v.map((key, value) => MapEntry(key.toString(), value));
  }
  return const {};
}
