import 'package:speech_to_text/speech_to_text.dart';

/// Thin wrapper over `speech_to_text` for capturing a single spoken phrase.
/// Keeps the device/plugin details out of the UI. Initialising also triggers
/// the microphone-permission prompt on first use (v2 spec 3.1.4).
class SpeechService {
  final SpeechToText _speech = SpeechToText();

  bool _available = false;
  bool get isAvailable => _available;
  bool get isListening => _speech.isListening;

  /// Returns true if speech recognition is ready (permission granted, engine
  /// present). False means we should show the plain permission explanation.
  Future<bool> initialize({void Function(String error)? onError}) async {
    try {
      _available = await _speech.initialize(
        onError: (e) => onError?.call(e.errorMsg),
        onStatus: (_) {},
      );
    } catch (_) {
      _available = false;
    }
    return _available;
  }

  /// Streams partial transcripts via [onPartial] and the settled transcript via
  /// [onFinal]. Listens for English by default; the phrase table and Khaya
  /// handle Twi words the engine transcribes phonetically.
  Future<void> listen({
    required void Function(String transcript) onPartial,
    required void Function(String transcript) onFinal,
    void Function(double level)? onSoundLevel,
  }) async {
    if (!_available) return;
    await _speech.listen(
      onResult: (r) {
        onPartial(r.recognizedWords);
        if (r.finalResult) onFinal(r.recognizedWords);
      },
      onSoundLevelChange: onSoundLevel,
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenFor: const Duration(seconds: 8),
        pauseFor: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> stop() => _speech.stop();
  Future<void> cancel() => _speech.cancel();
}
