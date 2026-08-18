import 'gemini_service.dart';
import 'khaya_service.dart';
import 'voice_phrases.dart';
import 'voice_result.dart';

/// Turns a spoken transcript into a curtain command by trying each resolver in
/// the mandated order and stopping at the first match (v2 spec 3.1):
///
///   1. Local phrase table  — instant, offline, Twi + English.
///   2. Khaya AI            — translate the Twi transcript to English, re-match.
///   3. Gemini (LLM)        — free-form intent → strict JSON command.
///   4. None                — report what was heard, plainly.
///
/// **This order is deliberate and must not be reordered.** The local table
/// means a live demo still works if the venue wifi is bad or an API is down.
class VoiceResolver {
  VoiceResolver({required this.khaya, required this.gemini});

  final KhayaService khaya;
  final GeminiService gemini;

  Future<VoiceResult> resolve(String transcript) async {
    final t = transcript.trim();
    if (t.isEmpty) return VoiceResult.notUnderstood(transcript);

    // 1. Local phrase table — no network.
    final local = VoicePhrases.matchDetail(t);
    if (local != null) {
      return VoiceResult(
        transcript: t,
        command: local.command,
        matchedBy: VoiceMatchedBy.local,
        spokenTwi: local.twi,
      );
    }

    // 2. Khaya: translate Twi -> English, then re-match the table.
    final english = await khaya.twiToEnglish(t);
    if (english != null) {
      final viaKhaya = VoicePhrases.match(english);
      if (viaKhaya != null) {
        return VoiceResult(
          transcript: t,
          command: viaKhaya,
          matchedBy: VoiceMatchedBy.khaya,
          note: 'Understood as "$english"',
          // Reaching Khaya at all means the local table missed, and Khaya only
          // ever gets asked to translate *from* Twi — so if it produced
          // something matchable, the user was speaking Twi.
          spokenTwi: true,
        );
      }
    }

    // 3. LLM fallback for free-form phrasings.
    final llm = await gemini.resolve(t);
    if (llm != null && llm.command.isActionable) {
      return VoiceResult(
        transcript: t,
        command: llm.command,
        matchedBy: VoiceMatchedBy.llm,
        note: llm.reason,
      );
    }

    // 4. Nothing matched — the caller shows the transcript and offers a retry.
    return VoiceResult.notUnderstood(t);
  }
}
