import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import '../speech_service.dart';
import 'wake_word_task_handler.dart';

/// Why always-on listening could not be switched on, so the UI can say
/// something specific rather than "it didn't work".
enum WakeSetupResult {
  started,

  /// The microphone permission was refused. Android will not start a
  /// microphone-type foreground service without it.
  microphoneDenied,

  /// The ongoing notification was refused. Android requires it for any
  /// foreground service.
  notificationDenied,

  /// Permissions were fine but the service itself refused to start.
  serviceFailed,
}

/// Starts and stops the always-on "KARMAR" listener.
///
/// The listener lives in an Android foreground service so it keeps running when
/// the app is in the background or closed. Android requires a visible, ongoing
/// notification for this — which is also the honest thing to show, since the
/// microphone really is open.
abstract final class BackgroundWakeService {
  static const _channelId = 'karmar_wake_word';

  static bool _initialised = false;

  static void _init() {
    if (_initialised) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: _channelId,
        channelName: 'KARMAR voice',
        channelDescription: 'Shown while KARMAR is listening for its name.',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(60000),
        // The microphone lives in the main isolate (see WakeWordTaskHandler for
        // why it has to). These three are therefore all false on purpose:
        // starting this service without the app running would show a
        // "Listening" notification over a process that cannot hear anything.
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: false,
        allowAutoRestart: false,
        // What the service is genuinely for: priority and wake locks, so
        // listening survives the screen going off and the app going to the
        // background.
        allowWakeLock: true,
        allowWifiLock: true,
        // Swiping the app away kills the isolate that holds the microphone, so
        // the notification must go with it rather than linger as a lie.
        stopWithTask: true,
      ),
    );
    _initialised = true;
  }

  /// Gets the permissions in place, then starts the service.
  ///
  /// Order matters. Android 14+ refuses to start a **microphone**-type
  /// foreground service unless RECORD_AUDIO is already *granted at runtime* —
  /// declaring it in the manifest is not enough. The refusal surfaces as a
  /// `SecurityException` thrown deep inside the service, not as a denied
  /// permission, so the microphone is requested first, before anything else.
  static Future<WakeSetupResult> enable() async {
    final mic = await _ensureMicrophone();
    debugPrint('[wake] microphone ready: $mic');
    if (!mic) return WakeSetupResult.microphoneDenied;

    final notifications = await _ensureNotifications();
    debugPrint('[wake] notifications ready: $notifications');
    if (!notifications) return WakeSetupResult.notificationDenied;

    if (!await FlutterForegroundTask.isIgnoringBatteryOptimizations) {
      // Best effort — the user may decline, and the service still mostly works.
      await FlutterForegroundTask.requestIgnoreBatteryOptimization();
    }

    final started = await start();
    debugPrint('[wake] service started: $started');
    return started ? WakeSetupResult.started : WakeSetupResult.serviceFailed;
  }

  /// Obtains RECORD_AUDIO by initialising speech recognition, which prompts
  /// for it. Using the speech engine itself avoids a second permission plugin,
  /// and it doubles as a check that recognition works on this device at all —
  /// there is no point starting the service if it does not.
  static Future<bool> _ensureMicrophone() async {
    return SpeechService().initialize();
  }

  static Future<bool> _ensureNotifications() async {
    final current = await FlutterForegroundTask.checkNotificationPermission();
    if (current == NotificationPermission.granted) return true;
    final result = await FlutterForegroundTask.requestNotificationPermission();
    return result == NotificationPermission.granted;
  }

  static Future<bool> start() async {
    _init();
    if (await FlutterForegroundTask.isRunningService) return true;
    final result = await FlutterForegroundTask.startService(
      // microphone: what makes background mic access legal on Android 11+.
      serviceTypes: [ForegroundServiceTypes.microphone],
      notificationTitle: 'Listening for "KARMAR"',
      notificationText: 'Say the name, then your command.',
      callback: startWakeWordTask,
    );
    if (result is ServiceRequestSuccess) return true;
    // A half-started service gets auto-restarted by Android every 5 seconds,
    // which would retry the failing start forever. Tear it down instead.
    await stop();
    return false;
  }

  static Future<void> stop() async {
    if (await FlutterForegroundTask.isRunningService) {
      await FlutterForegroundTask.stopService();
    }
  }

  static Future<bool> get isRunning => FlutterForegroundTask.isRunningService;
}
