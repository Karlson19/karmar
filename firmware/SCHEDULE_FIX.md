# Why the schedule never fires — and the fix

The app's schedule format is **correct**. It writes exactly what the firmware
reads, and `test/schedule_format_test.dart` pins that contract:

```json
{ "openTime": "07:30", "closeTime": "18:00", "enabled": true,
  "days": { "mon": true, "tue": true, "wed": true, "thu": true,
            "fri": true, "sat": false, "sun": false } }
```

The bugs are all on the firmware side.

---

## Bug 1 — `fbdo` is reused while its JSON is still being iterated (**this is the one**)

In `checkSchedules()`:

```cpp
FirebaseJson &root = fbdo.jsonObject();   // reference INTO fbdo
size_t count = root.iteratorBegin();

for (size_t i = 0; i < count; i++) {
  root.iteratorGet(i, type, scheduleId, raw);
  ...
  Firebase.getBool(fbdo, base + "/enabled");     // <-- overwrites fbdo
  Firebase.getString(fbdo, base + "/openTime");  // <-- and again
}
```

`root` is a **reference to `fbdo`'s internal JSON object**. Every
`Firebase.getX(fbdo, ...)` inside the loop overwrites that same buffer, so the
iterator is reading memory that has already been replaced.

The practical result: `openTime` and `closeTime` come back **empty strings**,
`"" == nowStr` is never true, and the schedule silently never fires. With more
than one schedule the iteration itself also breaks after the first entry.

**Fix:** pull every field out of the one JSON payload. No nested Firebase calls.

## Bug 2 — an exact `HH:mm` match is too brittle

`checkSchedules()` runs every 30 s, but it is skipped entirely while the motor
is moving (`if (isMoving) return;` in `loop()`), and each Firebase call blocks
for a few hundred ms. If the ESP32 is busy across the target minute, that minute
is missed and the schedule does not fire until the next day.

**Fix:** fire if the target time was reached within the last few minutes, and
remember what already ran today so it cannot repeat.

## Bug 3 — timestamps are `millis()`, not unix time

```cpp
Firebase.setInt(fbdo, "smartcurtain/sensors/lastUpdated", (int)(millis()));
```

`millis()` is milliseconds since **boot** (e.g. `45000`). The schema says unix
ms. Read literally, every reading is dated **1 January 1970**, so:

- "Updated …" showed a nonsense age, and
- every history reading was older than the 7-day retention window and was
  **pruned the instant it was stored** — which is why the History charts stayed
  empty.

The app now defends against this (`lib/utils/device_time.dart` treats an uptime
value as "just now"), but the firmware should send real time. The clock is
already synced via NTP, so it costs nothing.

## Bug 4 — `source` is always overwritten with `"app"`

```cpp
Firebase.setString(fbdo, "smartcurtain/control/source", "app");
```

`pollControl()` stamps `"app"` after **every** command, so a voice command is
reported as a manual tap and the "Moved by voice" chip can never show. The app
already sets `source` correctly before the firmware sees it — the firmware
should leave it alone.

---

## The corrected code

Replace `checkSchedules()` and add the two helpers. Also apply the small edits
in Bug 3 and Bug 4.

```cpp
// Fires a schedule if its time arrived within this window, so a busy minute
// is not missed entirely.
const int SCHEDULE_GRACE_MIN = 3;

// Remembers what already ran today: "<id>-open-<yyyymmdd>".
String lastFiredTag = "";

long nowUnixMs() {
  time_t s = time(nullptr);
  return (long)s * 1000L;          // real wall-clock ms, not millis()
}

int minutesOf(const String &hhmm) {
  int c = hhmm.indexOf(':');
  if (c < 1) return -1;
  return hhmm.substring(0, c).toInt() * 60 + hhmm.substring(c + 1).toInt();
}

void checkSchedules() {
  if (!Firebase.ready() || !timeSynced) return;

  struct tm t;
  if (!getLocalTime(&t)) return;

  const int  nowMin = t.tm_hour * 60 + t.tm_min;
  const String today = dayKey(t.tm_wday);
  char dayBuf[9];
  sprintf(dayBuf, "%04d%02d%02d", t.tm_year + 1900, t.tm_mon + 1, t.tm_mday);
  const String stamp = String(dayBuf);

  if (!Firebase.getJSON(fbdo, "smartcurtain/schedule")) return;

  // Copy the payload out of fbdo FIRST. After this we never touch fbdo until
  // the iteration is finished — that was Bug 1.
  FirebaseJson schedules;
  schedules.setJsonData(fbdo.jsonString());

  size_t count = schedules.iteratorBegin();
  String pendingId = "", pendingKind = "";
  int    pendingPercent = -1;

  for (size_t i = 0; i < count; i++) {
    int type = 0; String id, raw;
    schedules.iteratorGet(i, type, id, raw);
    if (id.length() == 0) continue;

    FirebaseJsonData f;

    schedules.get(f, id + "/enabled");
    if (f.success && !f.boolValue) continue;

    schedules.get(f, id + "/days/" + today);
    if (!f.success || !f.boolValue) continue;   // absent day = do not run

    schedules.get(f, id + "/openTime");
    const int openMin = f.success ? minutesOf(cleanTime(f.stringValue)) : -1;

    schedules.get(f, id + "/closeTime");
    const int closeMin = f.success ? minutesOf(cleanTime(f.stringValue)) : -1;

    if (openMin >= 0 && nowMin >= openMin &&
        nowMin - openMin <= SCHEDULE_GRACE_MIN &&
        lastFiredTag != id + "-open-" + stamp) {
      pendingId = id; pendingKind = "open"; pendingPercent = 100;
      break;
    }
    if (closeMin >= 0 && nowMin >= closeMin &&
        nowMin - closeMin <= SCHEDULE_GRACE_MIN &&
        lastFiredTag != id + "-close-" + stamp) {
      pendingId = id; pendingKind = "close"; pendingPercent = 0;
      break;
    }
  }
  schedules.iteratorEnd();

  // Safe to use fbdo again now.
  if (pendingPercent >= 0) {
    Serial.println(">> SCHEDULE: " + pendingKind + " (" + pendingId + ")");
    moveToPercent(pendingPercent);
    lastFiredTag = pendingId + "-" + pendingKind + "-" + stamp;
    tagSource("schedule");
  }
}
```

**Bug 3** — replace all three `(int)(millis())` timestamp writes:

```cpp
Firebase.setDouble(fbdo, "smartcurtain/sensors/lastUpdated", (double)nowUnixMs());
Firebase.setDouble(fbdo, "smartcurtain/device/lastSeen",     (double)nowUnixMs());
```

(`setDouble`, not `setInt` — unix ms overflows a 32-bit int.)

And in `tagSource()`:

```cpp
Firebase.setDouble(fbdo, "smartcurtain/control/timestamp", (double)nowUnixMs());
```

**Bug 4** — in `pollControl()`, delete the line that overwrites `source`:

```cpp
Firebase.setString(fbdo, "smartcurtain/control/command", "NONE");
// DELETE: Firebase.setString(fbdo, "smartcurtain/control/source", "app");
// DELETE: Firebase.setInt(fbdo, "smartcurtain/control/timestamp", ...);
```

The app already writes `source` and `timestamp` with every command, so the
firmware only needs to clear `command`.

---

## How to test it

1. Flash, and watch the serial monitor for `Clock synced: HH:MM  <day>`. If the
   clock did not sync, schedules are disabled for that session by design.
2. In the app, add a schedule for **two minutes from now**, with today ticked.
3. Confirm in the Firebase console that the entry looks exactly like the JSON
   at the top of this file.
4. Wait. The serial monitor should print `>> SCHEDULE: open (<id>)`.
