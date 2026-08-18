/// Unix ms for 2001-01-01. Anything below this cannot be a real wall-clock
/// timestamp, so it is almost certainly an uptime counter.
const _plausibleEpochFloor = 978307200000;

/// True when [raw] looks like a genuine unix-ms wall-clock timestamp.
bool isWallClockMs(int raw) => raw >= _plausibleEpochFloor;

/// Converts a timestamp written by the ESP32 into something the app can use.
///
/// The firmware currently writes `millis()` — milliseconds since the board
/// booted — into `sensors/lastUpdated`, `device/lastSeen` and
/// `control/timestamp`, where the schema calls for unix ms. Taken literally
/// those values land in January 1970, which would make every reading look
/// a lifetime old and get pruned the instant it was stored.
///
/// So: pass real wall-clock timestamps straight through, and treat an uptime
/// counter as "just now" (the value did after all arrive just now). The app
/// stays correct once the firmware is fixed, and stays usable until then.
int resolveDeviceTimestamp(int raw, {DateTime? now}) {
  if (isWallClockMs(raw)) return raw;
  return (now ?? DateTime.now()).millisecondsSinceEpoch;
}
