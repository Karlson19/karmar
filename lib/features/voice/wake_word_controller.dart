import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/providers.dart';
import '../../services/history_store.dart';
import 'background/background_wake_service.dart';
import 'speech_service.dart';
import 'voice_providers.dart';
import 'voice_replies.dart';
import 'voice_result.dart';
import 'wake_word.dart';

/// What hands-free listening is currently doing, for the UI to show.
enum WakeStatus {
  off,

  /// Listening for the name.
  waiting,

  /// The name was heard on its own — the next thing said is treated as the
  /// command.
  armed,

  /// Resolving and sending a command.
  working,
}

class WakeWordState {
  const WakeWordState({
    this.status = WakeStatus.off,
    this.heard = '',
    this.lastResult,
  });

  final WakeStatus status;

  /// The most recent transcript, shown so the user can see it is hearing them.
  final String heard;

  /// The last command it acted on.
  final VoiceResult? lastResult;

  bool get isOn => status != WakeStatus.off;

  WakeWordState copyWith({
    WakeStatus? status,
    String? heard,
    VoiceResult? lastResult,
  }) => WakeWordState(
    status: status ?? this.status,
    heard: heard ?? this.heard,
    lastResult: lastResult ?? this.lastResult,
  );
}

/// Always-on "KARMAR" listening.
///
/// ## Where the microphone lives
///
/// **Here, in the main isolate** — not in the foreground service. Android's
/// `SpeechRecognizer` needs an Activity binding, which a
/// `flutter_foreground_task` isolate does not have, so the old design (the
/// whole pipeline inside the service) could never have worked. See
/// [WakeWordTaskHandler] for the full account.
///
/// The service still runs, and still matters: it holds process priority and a
/// wake lock, which is what keeps this loop alive with the app backgrounded
/// and the screen off. What it cannot survive is the app being swiped out of
/// recents — that kills this isolate, and listening stops with it.
///
/// Off by default — it holds the microphone open and shows a permanent
/// notification, so it is firmly the user's choice.
class WakeWordController extends Notifier<WakeWordState> {
  static const _prefKey = 'wakeWordEnabled';

  final _speech = SpeechService();

  /// How long "KARMAR" on its own waits for a follow-up command.
  static const armedWindow = Duration(seconds: 8);

  bool _looping = false;
  bool _armed = false;
  DateTime? _armedAt;

  @override
  WakeWordState build() {
    final store = ref.watch(historyStoreProvider);

    // Mirror anything the background isolate reports, so the Home banner shows
    // what it heard while the app was open.
    void onData(Object data) {
      if (data is Map && data['transcript'] is String) {
        state = state.copyWith(
          status: WakeStatus.waiting,
          heard: data['transcript'] as String,
        );
      }
    }

    FlutterForegroundTask.addTaskDataCallback(onData);
    ref.onDispose(() => FlutterForegroundTask.removeTaskDataCallback(onData));

    final wanted = store?.getBool(_prefKey) ?? false;

    // Reconcile with reality. The service outlives the app (that is the point),
    // and Android restarts it on its own, so what is actually running is the
    // truth — not what the preference remembers. Without this the switch can
    // read "off" while the microphone is genuinely open, which is exactly the
    // kind of surprise a listening feature must never spring on anyone.
    Future.microtask(() async {
      final running = await BackgroundWakeService.isRunning;
      if (wanted && !running) {
        await BackgroundWakeService.start();
      } else if (!wanted && running) {
        // Orphaned service — the user never asked for this. Shut it down.
        await BackgroundWakeService.stop();
      }
      if (running != wanted) {
        state = running && wanted
            ? const WakeWordState(status: WakeStatus.waiting)
            : state;
      }
      // The microphone lives in this isolate now, so a fresh launch with the
      // setting already on has to start the loop itself — the service coming
      // back up no longer brings listening with it.
      if (wanted) unawaited(_startLoop());
    });

    return wanted
        ? const WakeWordState(status: WakeStatus.waiting)
        : const WakeWordState();
  }

  /// Turns always-on listening on or off, reporting exactly why if it could
  /// not start so the UI can tell the user what to do about it.
  Future<WakeSetupResult> setEnabled(bool value) async {
    if (!value) {
      _looping = false;
      await _speech.cancel();
      await BackgroundWakeService.stop();
      await ref.read(historyStoreProvider)?.setBool(_prefKey, false);
      state = const WakeWordState();
      return WakeSetupResult.started;
    }

    final result = await BackgroundWakeService.enable();
    if (result != WakeSetupResult.started) {
      await ref.read(historyStoreProvider)?.setBool(_prefKey, false);
      state = const WakeWordState();
      return result;
    }

    await ref.read(historyStoreProvider)?.setBool(_prefKey, true);
    state = const WakeWordState(status: WakeStatus.waiting);
    unawaited(_startLoop());
    return result;
  }

  // ---- The listening loop ---------------------------------------------------

  /// Starts the capture loop if it is not already running. Safe to call twice.
  Future<void> _startLoop() async {
    if (_looping) return;

    if (!await _speech.initialize()) {
      debugPrint('[wake] speech unavailable — cannot listen');
      state = const WakeWordState();
      return;
    }

    _looping = true;
    ref.onDispose(() {
      _looping = false;
      _speech.cancel();
    });

    while (_looping) {
      // Never listen while we are talking, or the reply gets transcribed and
      // "closing the curtain" comes straight back in as a second command.
      final voice = ref.read(speechOutputProvider);
      if (voice.isSpeaking) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        continue;
      }

      final heard = await _listenOnce();
      if (!_looping) return;

      if (heard.trim().isNotEmpty) {
        await _handle(heard);
      }
      // A beat between captures; back-to-back listen() calls make the Android
      // recogniser throw ERROR_RECOGNIZER_BUSY.
      await Future<void>.delayed(const Duration(milliseconds: 400));
    }
  }

  Future<String> _listenOnce() async {
    final completer = Completer<String>();
    try {
      await _speech.listen(
        onPartial: (_) {},
        onFinal: (t) {
          if (!completer.isCompleted) completer.complete(t);
        },
      );
    } catch (e) {
      debugPrint('[wake] listen failed: $e');
      await Future<void>.delayed(const Duration(seconds: 2));
      return '';
    }
    return completer.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => '',
    );
  }

  Future<void> _handle(String transcript) async {
    // Expire a stale armed window.
    if (_armed &&
        _armedAt != null &&
        DateTime.now().difference(_armedAt!) > armedWindow) {
      _armed = false;
    }

    String command;
    if (_armed) {
      command = transcript;
      _armed = false;
    } else {
      final after = WakeWord.commandAfterWake(transcript);
      if (after == null) return; // not addressed to us
      if (after.trim().isEmpty) {
        _armed = true;
        _armedAt = DateTime.now();
        state = state.copyWith(status: WakeStatus.armed, heard: transcript);
        await ref.read(speechOutputProvider).say('Yes?');
        return;
      }
      command = after;
    }

    state = state.copyWith(status: WakeStatus.working, heard: command);

    final result = await ref.read(voiceResolverProvider).resolve(command);

    // Say it before sending on a miss; on a hit, send first so the curtain
    // starts moving while the reply is still being spoken.
    if (result.understood) {
      try {
        await ref
            .read(curtainRepositoryProvider)
            .sendCommand(
              result.command.command,
              targetPosition: result.command.targetPosition,
              source: 'voice',
            );
      } catch (e) {
        debugPrint('[wake] command write failed: $e');
        await ref
            .read(speechOutputProvider)
            .say("I couldn't reach the curtain.");
        state = state.copyWith(status: WakeStatus.waiting);
        return;
      }
    }

    await ref.read(speechOutputProvider).announce(result, _replyContext());

    state = state.copyWith(status: WakeStatus.waiting, lastResult: result);
  }

  /// Room context for the reply, read from whatever the streams already hold.
  /// Everything is optional — a reply must not wait on a sensor.
  ReplyContext _replyContext() {
    return ReplyContext(
      temperature: ref.read(sensorsProvider).value?.temperature,
      position: ref.read(positionProvider).value?.current.round(),
      now: DateTime.now(),
    );
  }
}

final wakeWordProvider = NotifierProvider<WakeWordController, WakeWordState>(
  WakeWordController.new,
);

/// Convenience flag for the Settings toggle.
final wakeWordEnabledProvider = Provider<bool>(
  (ref) => ref.watch(wakeWordProvider).isOn,
);

/// Key used by the Settings toggle for the stored preference.
const wakeWordPrefKey = 'wakeWordEnabled';

// Kept for symmetry with the other local prefs.
extension WakeWordPrefs on HistoryStore {
  bool get wakeWordEnabled => getBool(wakeWordPrefKey);
}
