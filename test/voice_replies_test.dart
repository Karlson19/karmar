import 'package:flutter_test/flutter_test.dart';
import 'package:karmar/features/voice/voice_phrases.dart';
import 'package:karmar/features/voice/voice_replies.dart';
import 'package:karmar/features/voice/voice_result.dart';

VoiceResult _r(
  String command, {
  int? target,
  bool twi = false,
  String t = 'x',
}) => VoiceResult(
  transcript: t,
  command: VoiceCommand(command, targetPosition: target),
  matchedBy: VoiceMatchedBy.local,
  spokenTwi: twi,
);

void main() {
  group('Twi is reachable through the English recogniser', () {
    // The whole point of the phonetic variants: Android transcribes Twi as
    // English, so these are the shapes that actually arrive.
    test('mishearings of "bue" still open', () {
      for (final heard in ['bway', 'boo way', 'bu way', 'boy no']) {
        expect(VoicePhrases.match(heard)?.command, 'OPEN', reason: heard);
      }
    });

    test('mishearings of "to mu" still close', () {
      for (final heard in ['to move', 'to moo', 'tomu', 'toe no moo']) {
        expect(VoicePhrases.match(heard)?.command, 'CLOSE', reason: heard);
      }
    });

    test('mishearings of "gyae" still stop', () {
      for (final heard in ['jai', 'jaye', 'jay no']) {
        expect(VoicePhrases.match(heard)?.command, 'STOP', reason: heard);
      }
    });

    test('common English words are NOT accepted as Twi', () {
      // These would fire on ordinary conversation with the mic always open.
      for (final safe in ['boy', 'far', 'jay', 'chai']) {
        expect(VoicePhrases.match(safe), isNull, reason: safe);
      }
    });
  });

  group('matchDetail reports the language it matched', () {
    test('English trigger is not flagged Twi', () {
      expect(VoicePhrases.matchDetail('open the curtain')!.twi, isFalse);
    });

    test('Twi trigger is flagged Twi', () {
      expect(VoicePhrases.matchDetail('bue')!.twi, isTrue);
      expect(VoicePhrases.matchDetail('gyae')!.twi, isTrue);
    });

    test('a phonetic mishearing counts as Twi too', () {
      expect(VoicePhrases.matchDetail('to move')!.twi, isTrue);
    });

    test('still resolves the same command as match()', () {
      for (final s in ['open', 'bue', 'close', 'to mu', 'half open']) {
        expect(VoicePhrases.matchDetail(s)?.command, VoicePhrases.match(s));
      }
    });
  });

  group('Spoken replies', () {
    test('English replies name the action', () {
      expect(VoiceReplies.english(_r('OPEN')).toLowerCase(), contains('open'));
      expect(VoiceReplies.english(_r('STOP')).toLowerCase(), contains('stop'));
      expect(
        VoiceReplies.english(_r('GOTO', target: 50)).toLowerCase(),
        contains('halfway'),
      );
    });

    test('Twi replies are returned for Twi input', () {
      expect(VoiceReplies.twi(_r('OPEN', twi: true)), 'Merebue no.');
      expect(VoiceReplies.twi(_r('CLOSE', twi: true)), 'Mereto mu.');
      expect(VoiceReplies.twi(_r('STOP', twi: true)), 'Magyae.');
    });

    test('wording is stable for the same transcript', () {
      // Repeating yourself must not produce a different answer each time.
      final a = VoiceReplies.english(_r('OPEN', t: 'karmar open'));
      final b = VoiceReplies.english(_r('OPEN', t: 'karmar open'));
      expect(a, b);
    });

    test('a miss says so, in both languages', () {
      final miss = VoiceResult.notUnderstood('mumble');
      expect(VoiceReplies.english(miss), isNotEmpty);
      expect(VoiceReplies.twi(miss), contains('Mente'));
    });

    test('does not claim to open an already-open curtain', () {
      final reply = VoiceReplies.english(
        _r('OPEN'),
        const ReplyContext(position: 100),
      );
      expect(reply.toLowerCase(), contains('already'));
    });

    test('does not claim to close an already-closed curtain', () {
      final reply = VoiceReplies.english(
        _r('CLOSE'),
        const ReplyContext(position: 0),
      );
      expect(reply.toLowerCase(), contains('already'));
    });

    test('a real move is still announced normally', () {
      final reply = VoiceReplies.english(
        _r('OPEN'),
        const ReplyContext(position: 0),
      );
      expect(reply.toLowerCase(), isNot(contains('already')));
    });

    test('mentions the heat only when closing a hot room', () {
      final hotClose = VoiceReplies.english(
        _r('CLOSE'),
        const ReplyContext(temperature: 33, position: 100),
      );
      expect(hotClose, contains('33'));

      final hotOpen = VoiceReplies.english(
        _r('OPEN'),
        const ReplyContext(temperature: 33, position: 0),
      );
      expect(hotOpen, isNot(contains('33')));

      final mildClose = VoiceReplies.english(
        _r('CLOSE'),
        const ReplyContext(temperature: 24, position: 100),
      );
      expect(mildClose, isNot(contains('24')));
    });

    test('works with no context at all', () {
      // Before any sensor reading has arrived.
      expect(VoiceReplies.english(_r('OPEN')), isNotEmpty);
    });
  });
}
