import 'voice_result.dart';

/// One row of the local phrase table (v2 spec 3.1.1).
///
/// English and Twi triggers are kept in separate lists so the app can answer in
/// the language it was addressed in — see [VoicePhrases.matchDetail].
class PhraseEntry {
  const PhraseEntry({
    required this.english,
    required this.command,
    this.twi = const [],
    this.targetPosition,
  });

  /// Normalised English triggers (already lowercase, no punctuation).
  final List<String> english;

  /// Normalised Twi triggers — both the correct spelling and the shapes an
  /// English speech recogniser actually returns. See the note on [table].
  final List<String> twi;

  final String command;
  final int? targetPosition;

  VoiceCommand get asCommand =>
      VoiceCommand(command, targetPosition: targetPosition);
}

/// The local phrase table and matcher — instant, offline, Twi + English
/// (v2 spec 3.1.1). This is the FIRST resolution step and the reason a demo
/// still works with no network. Extend the table here without touching the
/// resolver.
abstract final class VoicePhrases {
  /// ## Why the Twi lists contain "wrong" spellings
  ///
  /// Android's speech recogniser has no Twi/Akan locale — it transcribes
  /// everything as English. Say *bue* and it hands back "boy" or "bway";
  /// *gyae* comes back as "jay"; *to mu* as "to move". Matching only correct
  /// Twi orthography meant the Twi rows could essentially never fire, and
  /// Khaya could not rescue it either, because by the time it sees the
  /// transcript it is mangled English rather than Twi.
  ///
  /// So each Twi list also carries the shapes the English engine returns. This
  /// is the same trick `WakeWord.variants` already uses for "KARMAR" →
  /// "karma" / "car mar".
  ///
  /// **The bar for adding one:** it must be distinctive enough that it will
  /// not turn up in ordinary speech. Bare "boy", "far" and "jay" are
  /// deliberately excluded — they are common English words, and a curtain that
  /// closes because someone said "boy" is worse than one that occasionally
  /// needs the word repeated. Multi-word forms are safest, which is why most
  /// of these are two tokens.
  static const table = <PhraseEntry>[
    PhraseEntry(
      english: ['open', 'open the curtain'],
      twi: [
        'bue',
        'bue no',
        'ebue',
        'buebue',
        // ...as the English recogniser hears it
        'bway',
        'bwe',
        'boo way',
        'boo eh',
        'bu way',
        'buoy no',
        'boy no',
        'a bway',
      ],
      command: 'OPEN',
    ),
    PhraseEntry(
      english: ['close', 'close the curtain'],
      twi: [
        'to mu',
        'to no mu',
        'toto mu',
        // ...as heard
        'to move',
        'to moo',
        'toe moo',
        'tomo',
        'tomu',
        'to no moo',
        'toe no moo',
        'total moo',
      ],
      command: 'CLOSE',
    ),
    PhraseEntry(
      english: ['stop'],
      twi: [
        'gyae',
        'gyae no',
        // ...as heard
        'jai',
        'jaye',
        'jye',
        'jay no',
        'chai no',
        'jah no',
      ],
      command: 'STOP',
    ),
    PhraseEntry(
      english: ['half', 'halfway', 'half open'],
      // Bare "fa" is safe because matching is whole-word — it cannot fire
      // inside "fast" (there is a test pinning exactly that). Bare "far" is
      // NOT safe: it is an ordinary English word on its own.
      twi: ['fa', 'fa mu', 'fa no', 'fah no', 'far no'],
      command: 'GOTO',
      targetPosition: 50,
    ),
    PhraseEntry(
      english: ['quarter', 'a little'],
      twi: ['kakra', 'cockra', 'kak ra', 'car cra', 'kakura', 'cocker up'],
      command: 'GOTO',
      targetPosition: 25,
    ),
    PhraseEntry(
      english: ['mostly open', 'three quarters'],
      command: 'GOTO',
      targetPosition: 75,
    ),
  ];

  /// Normalises a transcript for matching: lowercase, fold Twi vowels so a
  /// keyboard without them still matches (`ɛ`→`e`, `ɔ`→`o`), strip punctuation,
  /// collapse whitespace (v2 spec 3.1.1).
  static String normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll('ɛ', 'e')
        .replaceAll('ɔ', 'o')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Matches [transcript] against the table. Returns the best command, or null
  /// if nothing matched (so the resolver falls through to Khaya/LLM).
  static VoiceCommand? match(String transcript) =>
      matchDetail(transcript)?.command;

  /// As [match], but also reports whether the winning trigger was a Twi one,
  /// so the app can reply in the language it was spoken to in.
  ///
  /// Prefers the most specific match: "half open" resolves to GOTO 50, not
  /// OPEN, because its matched phrase is longer. Uses whole-word contiguous
  /// matching so short Twi tokens like "fa" don't match inside "fast".
  static ({VoiceCommand command, bool twi})? matchDetail(String transcript) {
    final tokens = normalize(
      transcript,
    ).split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return null;

    PhraseEntry? best;
    var bestLen = 0;
    var bestIsTwi = false;

    for (final entry in table) {
      for (final (phrases, isTwi) in [
        (entry.english, false),
        (entry.twi, true),
      ]) {
        for (final phrase in phrases) {
          final pTokens = phrase.split(' ');
          if (_containsSequence(tokens, pTokens) && pTokens.length > bestLen) {
            best = entry;
            bestLen = pTokens.length;
            bestIsTwi = isTwi;
          }
        }
      }
    }

    if (best == null) return null;
    return (command: best.asCommand, twi: bestIsTwi);
  }

  /// True if [needle] appears as a contiguous run within [haystack].
  static bool _containsSequence(List<String> haystack, List<String> needle) {
    if (needle.isEmpty || needle.length > haystack.length) return false;
    for (var i = 0; i <= haystack.length - needle.length; i++) {
      var ok = true;
      for (var j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          ok = false;
          break;
        }
      }
      if (ok) return true;
    }
    return false;
  }
}
