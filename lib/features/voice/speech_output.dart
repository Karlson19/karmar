import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import 'khaya_service.dart';
import 'voice_replies.dart';
import 'voice_result.dart';

/// Speaks KARMAR's replies aloud, in the language it was addressed in.
///
/// Two voices, because there is only one way to get each:
///  - **English** — the device's own TTS engine. Offline, instant, always
///    available, and the fallback for everything.
///  - **Twi** — Khaya's TTS endpoint, because Android ships no Twi voice.
///    Network, so it can fail; when it does we say the English line instead.
///    A reply is a nicety and must never break a command that already worked.
///
/// ## The feedback loop
/// [isSpeaking] exists because a wake-word listener will otherwise hear the
/// app's own voice, match "closing the curtain" against the phrase table, and
/// send a second command. The listener must check this flag (or await
/// [announce]) before it resumes. This is the single most important thing
/// about this class.
class SpeechOutput {
  SpeechOutput({KhayaService? khaya, AudioPlayer? player})
    : _khaya = khaya ?? KhayaService(),
      _ownsKhaya = khaya == null,
      _player = player ?? AudioPlayer();

  final KhayaService _khaya;

  /// Only dispose the Khaya client if we made it. When it is injected it is
  /// shared with the resolver and owned by the provider that created it —
  /// closing its http client here would break voice *recognition* as a side
  /// effect of tearing down voice *replies*.
  final bool _ownsKhaya;

  final AudioPlayer _player;
  FlutterTts? _tts;

  bool _speaking = false;

  /// True while a reply is being spoken. Anything holding the microphone open
  /// must not listen while this is true.
  bool get isSpeaking => _speaking;

  Future<FlutterTts> _engine() async {
    final existing = _tts;
    if (existing != null) return existing;

    final tts = FlutterTts();
    // Ghanaian English is not an available voice; en-GB is the closest common
    // one and reads Ghanaian place and product names more naturally than en-US.
    await tts.setLanguage('en-GB');
    await tts.setSpeechRate(0.5); // platform scale — ~normal pace on Android
    await tts.setPitch(1.0);
    // Lets `speak` actually await the end of the utterance instead of
    // returning the moment playback starts, which is what makes the
    // feedback-loop guard work.
    await tts.awaitSpeakCompletion(true);
    _tts = tts;
    return tts;
  }

  /// Says the appropriate reply for [result]. Never throws.
  Future<void> announce(
    VoiceResult result, [
    ReplyContext ctx = ReplyContext.empty,
  ]) async {
    _speaking = true;
    try {
      if (result.spokenTwi) {
        final spoken = await _speakTwi(VoiceReplies.twi(result));
        if (spoken) return;
        // Khaya unreachable — better to answer in English than not at all.
      }
      await _speakEnglish(VoiceReplies.english(result, ctx));
    } catch (e) {
      debugPrint('[tts] reply failed: $e');
    } finally {
      _speaking = false;
    }
  }

  /// Speaks arbitrary English text — used for prompts like "Yes?" that are not
  /// tied to a resolved command.
  Future<void> say(String text) async {
    _speaking = true;
    try {
      await _speakEnglish(text);
    } catch (e) {
      debugPrint('[tts] say failed: $e');
    } finally {
      _speaking = false;
    }
  }

  Future<void> _speakEnglish(String text) async {
    if (text.trim().isEmpty) return;
    final tts = await _engine();
    await tts.stop();
    await tts.speak(text);
  }

  /// Returns true if the Twi audio actually played.
  Future<bool> _speakTwi(String twi) async {
    final bytes = await _khaya.twiSpeech(twi);
    if (bytes == null || bytes.isEmpty) return false;

    try {
      final done = _player.onPlayerComplete.first;
      await _player.play(BytesSource(bytes));
      // Guard against a stream that never fires (a codec the device cannot
      // decode) so a failed reply can never wedge the listener permanently.
      await done.timeout(const Duration(seconds: 15), onTimeout: () {});
      return true;
    } catch (e) {
      debugPrint('[tts] twi playback failed: $e');
      return false;
    }
  }

  Future<void> stop() async {
    await _tts?.stop();
    await _player.stop();
    _speaking = false;
  }

  Future<void> dispose() async {
    await _tts?.stop();
    await _player.dispose();
    if (_ownsKhaya) _khaya.dispose();
  }
}
