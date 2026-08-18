import 'package:flutter_foreground_task/flutter_foreground_task.dart';

/// Entry point for the foreground-service isolate. Must be a top-level function
/// annotated for the VM so it survives tree-shaking in release builds.
@pragma('vm:entry-point')
void startWakeWordTask() {
  FlutterForegroundTask.setTaskHandler(WakeWordTaskHandler());
}

/// Keeps the app process alive and its microphone access legal while
/// hands-free listening is on.
///
/// ## Why this handler no longer listens
///
/// It used to run the whole pipeline in here — `speech_to_text`, the resolver,
/// a second Firebase connection. It never worked, and it could not: on Android,
/// `SpeechRecognizer` needs an Activity binding, and a `flutter_foreground_task`
/// isolate has none. `SpeechService.initialize()` therefore returned false
/// every time, `onStart` logged `[wake] speech unavailable in background
/// isolate` and gave up. Worse, `onRepeatEvent` then restarted a loop whose
/// `listen()` call returns immediately, so each cycle burned the full 15-second
/// timeout doing nothing — a service that showed "Listening" in the tray while
/// deaf, costing battery.
///
/// So the split is now honest about what Android actually permits:
///  - **This service** owns process priority, the wake lock and the ongoing
///    notification. That is what stops the system killing the app while it
///    listens with the screen off.
///  - **The main isolate** ([WakeWordController]) owns the microphone, because
///    that is the only isolate where the recogniser will start.
///
/// The consequence, stated plainly: listening survives the app being
/// backgrounded and the screen being off, but **not** the app being swiped out
/// of recents — that kills the isolate holding the microphone. `stopWithTask`
/// is therefore true, so the notification disappears at the same moment the
/// listening actually stops, rather than lingering as a lie.
class WakeWordTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {}

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
}
