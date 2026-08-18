# The curtain moves the wrong way — position drift

## What is actually happening

The firmware never *senses* where the curtain is. It counts steps and assumes
the motor obeyed:

```cpp
// The curtain must be physically CLOSED when this boots.
currentStep = 0;
```

That assumption breaks in two ordinary situations.

**1. A reboot while the curtain is open.** This is not rare — the firmware
restarts *itself* whenever WiFi drops:

```cpp
if (millis() - start > 20000) { Serial.println(" FAILED, restarting"); ESP.restart(); }
```

So: curtain is 100 % open, WiFi hiccups, ESP32 reboots, and it now believes the
curtain is at 0 %. Send OPEN and it drives *further open* into the end stop.
Send CLOSE and it thinks it is already closed and does nothing. Exactly the
"wrong direction" behaviour you saw.

**2. Skipped steps.** Under load a stepper can skip without any way of knowing.
Each skip is permanent drift, and it accumulates over a day.

## Can the app fix it?

**No — not on its own.** The app only ever shows what the ESP32 publishes to
`position/current`. Nothing in the app can sense the fabric. If the controller
is wrong, the app is faithfully displaying a wrong number.

What the app *can* do — and now does — is give you a way to correct it, plus
never make it worse. See "What the app already does" at the end.

---

## Fix 1 — Home on boot (no extra hardware, do this first)

Instead of *assuming* closed at boot, *make* it closed: drive toward closed for
slightly more than the full travel. The curtain reaches the end and the motor
harmlessly stalls against it for the remaining steps. Now `currentStep = 0` is
true rather than hoped for.

Add this and call it from `setup()` in place of `currentStep = 0;`:

```cpp
// Drive to the closed end so the software position matches the real one.
// 10 % overshoot covers any drift; stalling into the stop is safe at the
// slow homing speed, which is why we do not use the normal ramp here.
const unsigned long HOME_STEP_US = 2200;   // gentle

void homeCurtain() {
  Serial.println("Homing: driving to the closed end...");
  digitalWrite(DIR_PIN, DIR_CLOSE);
  delayMicroseconds(10);

  const long steps = TOTAL_STEPS + (TOTAL_STEPS / 10);
  for (long i = 0; i < steps; i++) {
    digitalWrite(STEP_PIN, HIGH);
    delayMicroseconds(HOME_STEP_US / 2);
    digitalWrite(STEP_PIN, LOW);
    delayMicroseconds(HOME_STEP_US / 2);
  }

  currentStep = 0;
  targetStep  = 0;
  isMoving    = false;
  Serial.println("Homing done. Curtain is closed, position is 0.");
}
```

In `setup()`:

```cpp
- currentStep = 0;
- targetStep  = 0;
+ homeCurtain();
```

Cost: a slow, noisy ~30 s at every boot. Benefit: the position is *never* a
guess again.

## Fix 2 — Accept a correction from the app

The app now has **Control → "Not where it says it is?"**, which writes:

```
control/command        = "CALIBRATE"
control/targetPosition = <the true percent the user reports>
```

Handle it in `pollControl()`, alongside the existing commands:

```cpp
  if      (cmd == "OPEN")  moveToPercent(100);
  else if (cmd == "CLOSE") moveToPercent(0);
  else if (cmd == "STOP")  stopMotor();
  else if (cmd == "GOTO") {
    if (Firebase.getInt(fbdo, "smartcurtain/control/targetPosition"))
      moveToPercent(fbdo.intData());
  }
+ else if (cmd == "CALIBRATE") {
+   // Adopt the position the user reports, WITHOUT moving the motor.
+   if (Firebase.getInt(fbdo, "smartcurtain/control/targetPosition")) {
+     int pct  = constrain(fbdo.intData(), 0, 100);
+     currentStep = (long)((pct / 100.0) * TOTAL_STEPS);
+     targetStep  = currentStep;      // critical: do not start a move
+     isMoving    = false;
+     Serial.printf(">> CALIBRATED to %d%% (%ld steps)\n", pct, currentStep);
+     publishPosition();
+   }
+ }
```

> Note this adds a command string beyond the locked list in the v2 spec. It is
> deliberate: the spec assumed the firmware would not change, and there is no
> way to express "you are wrong about where you are" through OPEN/CLOSE/STOP/
> GOTO. The app never sends it unless the user explicitly asks.

## Fix 3 — A limit switch (the proper engineering answer)

Homing by stalling works, but a microswitch at the closed end is what a real
product does, and it is the answer an examiner will respect most.

Wire a cheap microswitch to a spare GPIO (say 27), normally open, to ground:

```cpp
#define LIMIT_PIN 27          // pinMode(LIMIT_PIN, INPUT_PULLUP) in setup()

void homeCurtain() {
  Serial.println("Homing to the limit switch...");
  digitalWrite(DIR_PIN, DIR_CLOSE);
  delayMicroseconds(10);

  long guard = TOTAL_STEPS + (TOTAL_STEPS / 5);   // never loop forever
  while (digitalRead(LIMIT_PIN) == HIGH && guard-- > 0) {
    digitalWrite(STEP_PIN, HIGH); delayMicroseconds(HOME_STEP_US / 2);
    digitalWrite(STEP_PIN, LOW);  delayMicroseconds(HOME_STEP_US / 2);
  }

  currentStep = 0;
  targetStep  = 0;
  isMoving    = false;
  Serial.println(guard > 0 ? "Homed on the switch." : "Homing guard hit.");
}
```

This also lets you re-home periodically (say once a night, or after every 20
moves) to wipe out accumulated drift without anyone noticing.

---

## What the app already does

- **Recalibration UI** — Control → *"Not where it says it is?"*: look at the
  window, set the real position, and the controller adopts it. Needs Fix 2.
- **Never invents a position.** The app only ever displays `position/current`
  as published; it does not predict or extrapolate, so it cannot add error of
  its own.
- **Defensive timestamps** — see `firmware/SCHEDULE_FIX.md`, Bug 3.

## Recommended order

1. **Fix 1 (home on boot)** — biggest win, no hardware, ~15 lines.
2. **Fix 2 (CALIBRATE)** — makes the app button work, ~10 lines.
3. **Fix 3 (limit switch)** — if you have a spare switch and 20 minutes, it
   turns homing from a stall into a real measurement.
