<h1 align="center">KARMAR</h1>

<p align="center">
  <em>What goes around comes around.</em><br>
  A Flutter control app for an ESP32 motorised smart curtain, built around a
  shared realtime database contract.
</p>

<p align="center">
  <a href="https://github.com/Karlson19/karmar/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/Karlson19/karmar/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.41-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.11-0175C2?logo=dart&logoColor=white">
  <img alt="Tests" src="https://img.shields.io/badge/tests-83%20passing-4C9A7C">
  <img alt="Analyzer" src="https://img.shields.io/badge/flutter%20analyze-0%20issues-4C9A7C">
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-MIT-blue"></a>
</p>

---

## What this is

KARMAR opens and closes a real curtain. A stepper motor drives the fabric, an
ESP32 drives the motor, and this app drives the ESP32.

The phone and the microcontroller never speak to each other directly. They meet
in a Firebase Realtime Database that both sides treat as a fixed contract: the
firmware publishes what it senses, the app publishes what the user wants, and
each side is written to keep working when the other one disappears.

That constraint is the interesting part of the project, and most of the design
decisions below fall out of it.

**Stack:** Flutter (Android first, iOS ready), Riverpod for state, Firebase
Realtime Database and Auth for transport, Hive for on-device history.

<details>
<summary><strong>Table of contents</strong></summary>

- [Highlights](#highlights)
- [System overview](#system-overview)
- [Architecture](#architecture)
- [The data contract](#the-data-contract)
- [Engineering notes](#engineering-notes)
  - [Voice control in Twi and English](#voice-control-in-twi-and-english)
  - [Routine learning](#routine-learning)
  - [Weather pre-emption](#weather-pre-emption)
  - [The always-on wake word](#the-always-on-wake-word)
  - [Open-loop position and the calibration escape hatch](#open-loop-position-and-the-calibration-escape-hatch)
- [Getting started](#getting-started)
- [Testing](#testing)
- [Project layout](#project-layout)
- [Security](#security)
- [Known limitations](#known-limitations)
- [License](#license)

</details>

---

## Highlights

If you only read one section, read this one. Each row links to the code that
backs the claim.

| | What | Where |
|---|---|---|
| **Single data gateway** | Exactly one class touches `FirebaseDatabase`. Every screen reads a typed stream and calls a typed method. Swapping the transport would touch one file. | [`curtain_repository.dart`](lib/services/curtain_repository.dart) |
| **Defensive parsing at the boundary** | Realtime Database hands back untyped `Object?`. A number may arrive as `int`, `double` or `String`, and a whole node may be missing before the firmware has ever written it. Every model parses through four small coercion helpers, so a half-written node degrades instead of crashing. | [`parse.dart`](lib/models/parse.dart) |
| **Fails safe, not open** | `deviceOnlineProvider` returns `false` while the heartbeat stream is loading or errored. Controls stay disabled until a real `true` arrives, so a slow network can never present a live-looking button that goes nowhere. | [`providers.dart`](lib/providers/providers.dart) |
| **Offline-first voice** | The voice pipeline tries a local phrase table before it tries any network service. A demo with dead venue wifi still opens the curtain. | [`voice_resolver.dart`](lib/features/voice/voice_resolver.dart) |
| **Suggests, never acts** | The routine learner detects habits from the user's own command log and proposes a schedule. It has no code path that writes one by itself. | [`routine_learner.dart`](lib/features/routines/routine_learner.dart) |
| **No new schema for new features** | Voice, weather and learned routines all express themselves as one of the firmware's five existing commands. The v2 feature set added zero database paths. | [`curtain_repository.dart`](lib/services/curtain_repository.dart) |

83 tests, `flutter analyze` clean, no generated-code build step to keep in sync.

---

## System overview

```mermaid
flowchart LR
    subgraph Hardware
        S["DHT11 + LDR<br/>sensors"] --> E["ESP32"]
        E --> M["Stepper motor<br/>+ curtain"]
    end

    subgraph Cloud["Firebase"]
        DB[("Realtime Database<br/>smartcurtain/")]
        AU["Email / password auth"]
    end

    subgraph App["KARMAR (Flutter)"]
        R["CurtainRepository"] --> P["Riverpod<br/>StreamProviders"]
        P --> U["Screens"]
        U -->|"user intent"| R
    end

    E -->|"writes sensors, position, device"| DB
    DB -->|"reads control, settings, schedule"| E
    DB <-->|"streams and writes"| R
    AU -.->|"gates every read and write"| DB

    style DB fill:#F2A65A,stroke:#1B2230,color:#1B2230
    style E fill:#4C9A7C,stroke:#1B2230,color:#fff
```

Reading it in one sentence: the ESP32 publishes what it senses, the app
publishes what the user wants, and neither one blocks on the other being alive.

**Why no direct connection?** A phone and a microcontroller on the same wifi
could talk over HTTP or MQTT, and that would be faster. It would also mean the
curtain is only controllable from inside the building, that the app has to
discover the device address, and that a firmware reboot drops the session.
Routing through the database buys remote control, a durable last-known state,
free reconnection, and authentication, at the cost of roughly a round trip of
latency. For a curtain that takes seconds to travel, that trade is not close.

---

## Architecture

Five layers, each with one job. Data flows down, intent flows up.

| Layer | Directory | Responsibility |
|---|---|---|
| **Models** | [`lib/models/`](lib/models) | One immutable class per schema node. All construction goes through `parse.dart`. No behaviour beyond formatting and derived labels. |
| **Services** | [`lib/services/`](lib/services) | `CurtainRepository` (the only Firebase caller), `AuthService` (translates error codes into human sentences), `HistoryStore` (local Hive time-series). |
| **Providers** | [`lib/providers/`](lib/providers) | Riverpod wiring. One `StreamProvider` per schema node, plus derived providers like `deviceOnlineProvider`. |
| **Features** | [`lib/features/`](lib/features) | One folder per screen. Screens watch providers and call repository methods. No Firebase import appears anywhere in this tree. |
| **Theme and widgets** | [`lib/theme/`](lib/theme), [`lib/widgets/`](lib/widgets) | The "Daylight" palette, the type scale, and the shared painters. |

### Three rules that keep the layering honest

1. **Nothing above `services/` imports `firebase_database`.** This is
   greppable, and it is why the data layer is testable without a network. The
   widget tests inject a [`FakeRepository`](test/support/fake_repository.dart)
   and drive the whole UI from plain Dart streams.
2. **Every control write stamps `source` and `timestamp`.** The repository does
   it, so no caller can forget. That single invariant is what makes the "moved
   by" indicator possible: the app can always answer who moved this, and when.
3. **One `StreamProvider` per node, never a merged one.** Each part of the UI
   rebuilds on exactly the data it watches. The sensor card does not repaint
   because the schedule list changed.

### Data flow, end to end

```mermaid
sequenceDiagram
    participant U as User
    participant S as Screen
    participant R as CurtainRepository
    participant DB as Firebase RTDB
    participant E as ESP32

    U->>S: taps Open (or says "bue")
    S->>R: sendCommand("OPEN", source: "voice")
    R->>DB: control/ = {command, source, timestamp}
    Note over R: also appends to local history,<br/>only for user-issued commands
    DB-->>E: control/ listener fires
    E->>E: drives stepper, counts steps
    E->>DB: position/ = {current, state: "moving"}
    DB-->>R: position stream emits
    R-->>S: CurtainPosition(current: 42, moving)
    S-->>U: slats part, amber glow widens
```

The local history append is deliberately filtered. Only commands with source
`app` or `voice` are logged, because the routine learner must learn what the
person does, not echo the app's own automation back at itself.

---

## The data contract

The schema is shared with the firmware team and is treated as locked. Changing
a node means changing the spec first, then both sides.

```
smartcurtain/
├── sensors/     temperature, humidity, lux, lastUpdated              app reads
├── position/    current (0-100), steps, state                        app reads
├── control/     command, targetPosition, source, timestamp           app writes
├── settings/    mode, automationEnabled, luxThreshold, tempThreshold app reads and writes
├── schedule/    {autoId}/ openTime, closeTime, enabled, days         app reads and writes
└── device/      online, lastSeen, wifiStrength, firmwareVersion      app reads
```

**Invariants the app upholds:**

- Position is percent open everywhere, on both sides of the wire. `0` is
  closed, `100` is open. There is no second unit anywhere in the codebase.
- The app writes only to `control/`, `settings/` and `schedule/`. It never
  writes a sensor or position value, even to correct one.
- Every `control/command` write carries `source` and a server timestamp.
- Times are `"HH:mm"`, zero padded, because that is the exact string the
  firmware compares against. This is pinned by
  [`schedule_format_test.dart`](test/schedule_format_test.dart) so a refactor
  cannot quietly change the format and break the hardware.
- Toggling automation also flips `mode`, so the two can never disagree.

**Commands:** `OPEN`, `CLOSE`, `STOP`, `GOTO` (with `targetPosition`), and
`CALIBRATE` (see [below](#open-loop-position-and-the-calibration-escape-hatch)).

**Security rules** live in [`database.rules.json`](database.rules.json) and are
part of the repo on purpose. The root denies everything, `smartcurtain/`
requires `auth != null` for both read and write, and every leaf carries a type
validation so a malformed write is rejected at the server rather than parsed
around on the client.

---

## Engineering notes

The decisions in this section are the ones where the obvious approach was not
the one that shipped.

### Voice control in Twi and English

Commands resolve through three tiers, and **the order is deliberate**:

```mermaid
flowchart TD
    T["Transcript"] --> L{"Local phrase table<br/>offline, instant"}
    L -->|hit| C["Command"]
    L -->|miss| K{"Khaya<br/>Twi to English"}
    K -->|"translated, re-matched"| C
    K -->|miss| G{"Gemini<br/>free-form intent"}
    G -->|"strict JSON"| C
    G -->|miss| N["Show what was heard,<br/>offer a retry"]

    style C fill:#4C9A7C,stroke:#1B2230,color:#fff
    style N fill:#5A6472,stroke:#1B2230,color:#fff
```

Local first is the whole point. A network call in front of the table would make
a live demonstration depend on venue wifi, and it would add a second of latency
to the common case that a lookup answers instantly.

**The part worth reading the code for:** the Twi trigger lists in
[`voice_phrases.dart`](lib/features/voice/voice_phrases.dart) contain
deliberately misspelled entries. Android speech recognition has no Twi or Akan
locale, so it transcribes Twi as though it were English. Say *bue* ("open") and
the recogniser returns "bway", "boo way" or "boy no". Matching only correct Twi
orthography meant the Twi rows could essentially never fire, and Khaya could not
rescue it either, because by the time the translator sees the string it is
already mangled English rather than Twi.

So each entry also carries the shapes the English engine actually returns. The
bar for adding one is explicit in the source: it has to be distinctive enough
that it will not turn up in ordinary speech. Bare "boy", "far" and "jay" are
excluded by name, because a curtain that closes when someone says "boy" is worse
than one that occasionally needs the word repeated.

An empty API key does not break anything. It disables that one tier and the
resolver falls through to the next.

### Routine learning

The learner reads the local command log and looks for a habit, defined as:

- at least **5** occurrences of the same command on the same weekday,
- with a standard deviation under **30 minutes**, since tighter than that is a
  habit and looser is noise,
- with the mean rounded to the nearest **5 minutes**, because "6:38" reads like
  a machine and "6:40" reads like a person.

Days with means within 20 minutes of each other are merged, so five separate
weekday habits surface as one suggestion that says "on weekdays". The merged
mean is weighted by how much evidence each day contributes.

It then says: *"You usually open the curtain around 6:40 am on weekdays. Want
KARMAR to do it for you?"* and stops there. Accepting it writes a normal
schedule entry the user can see and edit. Dismissing it stays quiet for 7 days,
keyed on command and days but **not** on the exact minute, so a habit that
drifts by three minutes is still the same dismissed suggestion rather than a new
one that pops straight back up.

Only `OPEN` and `CLOSE` are considered, because those are the only two intents
the firmware schedule format can express.

### Weather pre-emption

Open-Meteo, no API key required. Off by default, and it always asks before
acting, because the failure mode of an over-eager curtain is someone waking up
to their bedroom being opened to the street.

Every failure path returns `null` and the card simply does not render. A
forecast is a nicety, so it is never allowed to become a blocker. Location
permission refused falls back to fixed coordinates rather than showing an error.

### The always-on wake word

Enabling **Settings, Voice, Listen for "KARMAR"** starts an Android foreground
service that listens in its own isolate. It keeps working when the app is
backgrounded, the screen is off, or the app has been swiped away, and it writes
straight to `control/` without needing the UI to be alive.

Three things this depends on, all wired and all easy to get wrong:

- `RECORD_AUDIO` and `FOREGROUND_SERVICE_MICROPHONE` permissions.
- An explicit `<service android:foregroundServiceType="microphone">` entry in
  `AndroidManifest.xml`. **The plugin does not declare this for you.** Without
  it, the service silently refuses to start on Android 14 and later, with no
  error worth reading.
- The ongoing notification. Android requires it, and it happens to be honest:
  the microphone genuinely is open.

Say "KARMAR, open the curtain" in one breath, or just "KARMAR" and then the
command within 8 seconds. The wake word carries the same misheard-variant
treatment as the Twi phrases ("karma", "car mar").

### Open-loop position and the calibration escape hatch

This is the most instructive bug in the project, and it is not in the app.

The firmware never senses where the curtain is. It counts steps and assumes the
motor obeyed, starting from `currentStep = 0` on boot. Two ordinary events break
that assumption:

1. **A reboot while open.** The firmware restarts itself whenever wifi drops. A
   curtain at 100 percent open comes back believing it is at 0. `OPEN` then
   drives further into the end stop, and `CLOSE` does nothing.
2. **Skipped steps.** A stepper under load can skip with no way to know, and
   the drift accumulates.

**The app cannot fix this, and it does not pretend to.** It only ever displays
what the ESP32 publishes. If the controller number is wrong, the app is
faithfully showing a wrong number, and inventing a correction on the client
would just be a second wrong number that disagrees with the hardware.

What it does instead is provide `calibrateTo(percent)`, which tells the
controller where the curtain actually is without moving it, surfaced as a
recalibration sheet. The real fix belongs in firmware, and it is written up with
the code to do it in [`firmware/POSITION_SYNC.md`](firmware/POSITION_SYNC.md):
drive to the closed end on boot so `currentStep = 0` is true rather than hoped
for.

[`firmware/SCHEDULE_FIX.md`](firmware/SCHEDULE_FIX.md) documents a second
hardware-side bug found the same way. The schedule never fired, and the app was
the prime suspect. It turned out the firmware reuses its Firebase response
buffer while still iterating the JSON that lives inside it, so `openTime` and
`closeTime` come back as empty strings and never match. Both write-ups exist
because "the app is broken" and "the app is correctly reporting something
broken" look identical from the outside, and the difference is worth writing
down.

---

## Getting started

### Prerequisites

- Flutter **3.41** or later on the stable channel (Dart 3.11)
- An Android device or emulator, API 23 or later
- A Firebase project with Realtime Database and Email/Password auth

### 1. Clone and install

```bash
git clone https://github.com/Karlson19/karmar.git
```

```bash
cd karmar && flutter pub get
```

### 2. Create the API keys file

This step is required, not optional. `lib/config/api_keys.dart` is gitignored
and two services import it, so a fresh clone does not compile until it exists.

```bash
cp lib/config/api_keys.example.dart lib/config/api_keys.dart
```

Leave the keys empty to build and run right away. An empty key disables exactly
one voice tier and nothing else. Fill them in later from
[Khaya](https://translation.ghananlp.org) and
[Google AI Studio](https://aistudio.google.com/apikey) when you want Twi
translation and the LLM fallback.

### 3. Connect Firebase

1. Create a project at [console.firebase.google.com](https://console.firebase.google.com).
2. Enable **Realtime Database** (not Firestore) and **Email/Password**
   authentication.
3. Register an Android app with the package name `com.karmar.karmar`, which is
   already set in `android/app/build.gradle.kts`.
4. Download `google-services.json` into `android/app/`. This file is gitignored
   because it is project specific, so every developer downloads their own.
5. Publish the rules from [`database.rules.json`](database.rules.json) into
   Realtime Database, Rules. **Do not ship the default open rules.**
6. If you are pointing at your own project rather than the original, update
   `kDatabaseUrl` in [`lib/providers/providers.dart`](lib/providers/providers.dart).

Until `google-services.json` exists, the app still launches. It shows a calm
setup screen instead of crashing, which is handled in
[`main.dart`](lib/main.dart) by catching the init failure rather than letting it
propagate.

> **iOS:** add `GoogleService-Info.plist` to `ios/Runner/` the same way. Android
> is the primary target and the only one tested on hardware.

### 4. Run

```bash
flutter run
```

### Driving the UI without an ESP32

The whole app can be exercised by hand-editing values in the Firebase console.
Type values under `smartcurtain/` that match the schema above and they appear in
the app within about a second. Set `device/online` to `false` to watch the
offline state disable every control.

### A note on two pinned dependency versions

`firebase_database` is pinned to exactly **12.4.4** and `firebase_auth` to
**6.5.4**, deliberately not the newer `.5` releases. Those releases still
reference `FirebasePlugin`, a base class that was renamed to
`FirebasePluginPlatform` in `firebase_core_platform_interface` 7.x, so they
fail to compile. The `.4` releases are the last good ones. Do not loosen these
to a caret range until upstream fixes it, and re-pin only after confirming a
build.

---

## Testing

```bash
flutter analyze
```

```bash
flutter test
```

Static analysis reports 0 issues and the suite runs 83 tests with no network and
no API keys required. Every test that would otherwise need Firebase injects
[`FakeRepository`](test/support/fake_repository.dart), which implements the same
interface over plain Dart streams.

| Suite | Tests | What it protects |
|---|---:|---|
| [`voice_test.dart`](test/voice_test.dart) | 15 | Resolver tier order, phrase matching, misheard Twi variants |
| [`voice_replies_test.dart`](test/voice_replies_test.dart) | 17 | Spoken reply selection and language matching |
| [`routine_learner_test.dart`](test/routine_learner_test.dart) | 11 | Habit thresholds, day merging, dismissal keys |
| [`weather_test.dart`](test/weather_test.dart) | 10 | Open-Meteo parsing, including malformed payloads |
| [`widget_test.dart`](test/widget_test.dart) | 9 | Model round-trips, wifi buckets, relative time |
| [`wake_word_test.dart`](test/wake_word_test.dart) | 8 | Wake word variants and the follow-up window |
| [`schedule_format_test.dart`](test/schedule_format_test.dart) | 5 | **The firmware wire format.** Breaking this breaks hardware |
| [`schedule_settings_test.dart`](test/schedule_settings_test.dart) | 3 | Schedule and settings screens |
| [`home_screen_test.dart`](test/home_screen_test.dart) | 3 | Home rendering and the offline state |
| [`control_screen_test.dart`](test/control_screen_test.dart) | 2 | Controls disabled while the device is offline |

One suite is excluded from the default run on purpose:

```bash
flutter test test/live/voice_live.dart
```

It calls the real Khaya and Gemini endpoints. It exists to prove the keys work
before a demonstration, and it is kept out of the normal suite so the build
never depends on someone else uptime.

---

## Project layout

```
lib/
├── main.dart              Entry point. Catches Firebase and Hive init failures
├── app.dart               MaterialApp, theme, splash into the auth gate
├── config/                API keys (gitignored) and the committed template
├── models/                One immutable class per schema node, plus parse.dart
├── services/              CurtainRepository, AuthService, HistoryStore
├── providers/             Riverpod wiring, one StreamProvider per node
├── theme/                 The "Daylight" palette and type scale
├── widgets/               Shared painters, cards, skeletons
└── features/
    ├── auth/              Login, register, and the gate
    ├── home/              Sensor cards and the light-curtain hero
    ├── control/           Manual control and the recalibration sheet
    ├── schedule/          Schedule list and editor
    ├── history/           7 day charts with command markers
    ├── settings/          Automation, thresholds, voice, weather
    ├── routines/          Habit detection and suggestion cards
    ├── voice/             Resolver, Khaya, Gemini, wake word, background service
    ├── weather/           Open-Meteo forecast and pre-emption
    ├── shell/             Bottom navigation
    ├── splash/            Curtain-reveal splash
    └── setup/             The "almost there" screen when Firebase is unconfigured

test/                      83 offline tests, plus test/live for real API checks
firmware/                  Write-ups of two hardware-side bugs, with fixes
database.rules.json        Realtime Database security rules, deploy these
```

The signature widget is
[`light_curtain.dart`](lib/features/home/widgets/light_curtain.dart), a
`CustomPainter` of vertical slats that part to reveal an amber glow. It animates
on position change, drifts while `state` is `"moving"`, and falls back to an
instant snap when the operating system reports reduced motion.

---

## Security

- **No secrets in the repository.** `lib/config/api_keys.dart` and
  `android/app/google-services.json` are both gitignored, and a committed
  template documents the shape of the first.
- **The database denies by default.** The root is `".read": false` and
  `".write": false`. Access is granted only under `smartcurtain/`, only to
  authenticated users, and every leaf validates its type.
- **Raw error codes never reach the user.**
  [`AuthService`](lib/services/auth_service.dart) maps each
  `FirebaseAuthException` code to a plain sentence, which keeps internal detail
  out of the UI and keeps the copy consistent.
- **The client refuses to write outside its lane.** The repository exposes no
  method that writes to `sensors/`, `position/` or `device/`, so there is no
  path to reach them by mistake.

If you fork this and point it at your own Firebase project, deploy
`database.rules.json` before the first run.

---

## Known limitations

Written down because a reviewer will find them anyway, and because knowing where
the edges are is part of the design.

- **Position is open-loop.** Accuracy depends entirely on firmware step counting
  and survives neither a mid-travel reboot nor a skipped step. The app exposes
  recalibration; the durable fix is the homing routine in
  [`POSITION_SYNC.md`](firmware/POSITION_SYNC.md).
- **One curtain, one shared database path.** `smartcurtain/` is a fixed root
  rather than a per-user or per-device tree. Multi-device support would mean
  reworking the schema, not just the app.
- **Any authenticated user controls the curtain.** The rules distinguish signed
  in from signed out, not owner from stranger. Per-user ownership is the obvious
  next rules change.
- **Speech recognition has no Twi locale.** The misheard-variant table is a
  workaround for a platform gap, not a solution. It will need extending as more
  phrasings turn up in real use.
- **History is device local.** Hive keeps 7 days and prunes. Reinstalling the
  app loses the log, and with it the evidence the routine learner runs on.
- **iOS is untested on hardware.** The code paths exist and the project builds,
  but the wake-word foreground service is Android specific.

---

## License

[MIT](LICENSE)

Built by Karl and Marcel. KARMAR is the two names, and the tagline came with
them.
