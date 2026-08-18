import 'package:flutter_test/flutter_test.dart';
import 'package:karmar/features/voice/wake_word.dart';

void main() {
  group('Wake word detection', () {
    test('matches the exact name', () {
      expect(WakeWord.isPresent('karmar'), isTrue);
      expect(WakeWord.isPresent('KARMAR'), isTrue);
      expect(WakeWord.isPresent('Karmar!'), isTrue);
    });

    test('tolerates realistic mishearings', () {
      // What speech engines actually return for an unusual proper noun.
      for (final heard in ['karma', 'car mar', 'kamar', 'carmar', 'kammar']) {
        expect(
          WakeWord.isPresent(heard),
          isTrue,
          reason: '"$heard" should count as the wake word',
        );
      }
    });

    test('does not fire on ordinary speech', () {
      for (final phrase in [
        'open the curtain',
        'what time is it',
        'the car is outside',
        'i am calm',
        // Ordinary words that used to be accepted as mishearings and made the
        // curtain move during normal conversation.
        'i feel calmer now',
        'that is a comma',
      ]) {
        expect(
          WakeWord.isPresent(phrase),
          isFalse,
          reason: '"$phrase" must not trigger',
        );
      }
    });

    test('only fires when the name leads the sentence', () {
      // Addressed to KARMAR.
      expect(WakeWord.isPresent('karmar open the curtain'), isTrue);
      expect(WakeWord.isPresent('hey karmar open'), isTrue);
      // Merely mentioned in passing — must not act.
      expect(WakeWord.isPresent('that is instant karma right there'), isFalse);
      expect(
        WakeWord.isPresent('i was telling him about karma yesterday'),
        isFalse,
      );
    });
  });

  group('Command carried in the same breath', () {
    test('returns the words after the wake word', () {
      expect(
        WakeWord.commandAfterWake('karmar open the curtain'),
        'open the curtain',
      );
      expect(WakeWord.commandAfterWake('Karmar, bue!'), 'bue');
      expect(
        WakeWord.commandAfterWake('car mar close the curtain'),
        'close the curtain',
      );
    });

    test('returns empty when the wake word was said alone', () {
      expect(WakeWord.commandAfterWake('karmar'), '');
      expect(WakeWord.commandAfterWake('karma'), '');
    });

    test('returns null when the wake word is absent', () {
      expect(WakeWord.commandAfterWake('open the curtain'), isNull);
    });

    test('ignores anything spoken before the wake word', () {
      expect(WakeWord.commandAfterWake('hey karmar stop'), 'stop');
    });
  });
}
