// LIVE test — hits the real Gemini and Khaya APIs using the keys in
// lib/config/api_keys.dart. Excluded from the normal suite because it needs
// network and real keys. Run deliberately with:
//
//   flutter test test/live/gemini_live_test.dart
//
// Use it to confirm the whole voice path works before a demo.
@Tags(['live'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:karmar/features/voice/gemini_service.dart';
import 'package:karmar/features/voice/khaya_service.dart';
import 'package:karmar/features/voice/voice_resolver.dart';
import 'package:karmar/features/voice/voice_result.dart';

void main() {
  test(
    'GeminiService resolves free-form intent against the live API',
    () async {
      final gemini = GeminiService();
      expect(gemini.isConfigured, isTrue, reason: 'Gemini key must be set');

      final result = await gemini.resolve("it's too bright in here");
      expect(result, isNotNull, reason: 'live call failed or timed out');
      expect(result!.command.command, 'CLOSE');
      // ignore: avoid_print
      print('Gemini -> ${result.command.command} (${result.reason})');

      gemini.dispose();
    },
  );

  test('GeminiService understands "let some light in"', () async {
    final gemini = GeminiService();
    final result = await gemini.resolve('let some light in');
    expect(result, isNotNull);
    expect(result!.command.command, 'OPEN');
    // ignore: avoid_print
    print('Gemini -> ${result.command.command} (${result.reason})');
    gemini.dispose();
  });

  test('full resolver chain: local table still short-circuits', () async {
    final resolver = VoiceResolver(
      khaya: KhayaService(),
      gemini: GeminiService(),
    );
    final r = await resolver.resolve('bue');
    expect(r.command.command, 'OPEN');
    expect(r.matchedBy, VoiceMatchedBy.local);
  });

  test('full resolver chain: unlisted phrase reaches the LLM', () async {
    final resolver = VoiceResolver(
      khaya: KhayaService(),
      gemini: GeminiService(),
    );
    final r = await resolver.resolve('the sun is roasting me');
    // ignore: avoid_print
    print('chain -> ${r.command.command} via ${r.matchedBy.label} (${r.note})');
    expect(r.understood, isTrue);
    expect(r.command.command, 'CLOSE');
  });

  test('KhayaService translates Twi to English', () async {
    final khaya = KhayaService();
    expect(khaya.isConfigured, isTrue, reason: 'Khaya key must be set');
    final english = await khaya.twiToEnglish('me da wo ase');
    // ignore: avoid_print
    print('Khaya -> $english');
    // Not asserting exact wording — just that the call came back with text.
    expect(english, isNotNull, reason: 'Khaya returned nothing');
    khaya.dispose();
  });
}
