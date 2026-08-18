import 'voice_phrases.dart';

/// Detects the "KARMAR" wake word in a transcript.
///
/// Speech engines rarely return an unusual proper noun cleanly — "KARMAR" comes
/// back as "karma", "car mar", "calmer" and worse. Matching only the exact
/// spelling would make hands-free listening feel broken, so a set of realistic
/// mishearings is accepted. They are all distinctive enough not to fire on
/// ordinary speech.
abstract final class WakeWord {
  /// Accepted forms, already normalised (lowercase, no punctuation).
  ///
  /// Deliberately excludes near-misses that are ordinary English — "calmer",
  /// "commar", "calmar". With the microphone open all day those fire on normal
  /// conversation, and a curtain that moves when nobody addressed it is worse
  /// than one that occasionally needs the name repeated.
  static const variants = <String>[
    'karmar',
    'karma',
    'kamar',
    'kammar',
    'carmar',
    'car mar',
    'kar mar',
    'car marr',
    'karmara',
    'karmarr',
  ];

  /// The wake word must start within this many tokens of the utterance.
  ///
  /// People address a device by name first — "KARMAR, open the curtain", or
  /// "hey KARMAR". Requiring that stops a stray "karma" mid-sentence ("that's
  /// karma for you") from being taken as a command.
  static const maxLeadingTokens = 2;

  /// True if [transcript] contains the wake word.
  static bool isPresent(String transcript) => _find(transcript) != null;

  /// Everything the user said *after* the wake word, so one breath can carry
  /// both: "KARMAR, open the curtain" → "open the curtain".
  ///
  /// Returns null when the wake word isn't there. Returns an empty string when
  /// the wake word was said on its own — the caller should then listen on for
  /// the command.
  static String? commandAfterWake(String transcript) {
    final tokens = _tokens(transcript);
    final hit = _find(transcript);
    if (hit == null) return null;
    return tokens.sublist(hit.end).join(' ');
  }

  static List<String> _tokens(String transcript) => VoicePhrases.normalize(
    transcript,
  ).split(' ').where((t) => t.isNotEmpty).toList();

  /// Locates the wake word, preferring the longest (most specific) variant so
  /// "car mar" wins over "car" fragments.
  static ({int start, int end})? _find(String transcript) {
    final tokens = _tokens(transcript);
    if (tokens.isEmpty) return null;

    ({int start, int end})? best;
    var bestLen = 0;
    for (final variant in variants) {
      final parts = variant.split(' ');
      for (var i = 0; i + parts.length <= tokens.length; i++) {
        var matched = true;
        for (var j = 0; j < parts.length; j++) {
          if (tokens[i + j] != parts[j]) {
            matched = false;
            break;
          }
        }
        // Only accept the name where a person would actually say it.
        if (matched && i <= maxLeadingTokens && parts.length > bestLen) {
          best = (start: i, end: i + parts.length);
          bestLen = parts.length;
        }
      }
    }
    return best;
  }
}
