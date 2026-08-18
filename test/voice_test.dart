import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:karmar/features/voice/gemini_service.dart';
import 'package:karmar/features/voice/khaya_service.dart';
import 'package:karmar/features/voice/voice_phrases.dart';
import 'package:karmar/features/voice/voice_resolver.dart';
import 'package:karmar/features/voice/voice_result.dart';

void main() {
  group('Local phrase table (spec 3.1.1)', () {
    VoiceCommand? m(String s) => VoicePhrases.match(s);

    test('English commands', () {
      expect(m('open')!.command, 'OPEN');
      expect(m('please open the curtain')!.command, 'OPEN');
      expect(m('close the curtain now')!.command, 'CLOSE');
      expect(m('stop')!.command, 'STOP');
    });

    test('Twi commands, including without special characters', () {
      expect(m('bue')!.command, 'OPEN');
      expect(m('ɛbue')!.command, 'OPEN'); // ɛ
      expect(m('ebue')!.command, 'OPEN'); // typed as e
      expect(m('to mu')!.command, 'CLOSE');
      expect(m('gyae')!.command, 'STOP');
      expect(m('kakra')!.targetPosition, 25);
    });

    test('GOTO percentages', () {
      expect(m('half')!.targetPosition, 50);
      expect(m('fa')!.targetPosition, 50);
      expect(m('quarter')!.targetPosition, 25);
      expect(m('three quarters')!.targetPosition, 75);
    });

    test('most specific match wins: "half open" is 50%, not OPEN', () {
      final r = m('half open')!;
      expect(r.command, 'GOTO');
      expect(r.targetPosition, 50);
    });

    test('short Twi tokens do not match inside longer words', () {
      // "fa" must not match inside "fast".
      expect(m('drive fast'), isNull);
    });

    test('unmatched phrase returns null (falls through)', () {
      expect(m('what time is it'), isNull);
      expect(m(''), isNull);
    });

    test('normalize folds case, punctuation and Twi vowels', () {
      expect(VoicePhrases.normalize('Bue, no!'), 'bue no');
      expect(VoicePhrases.normalize('ɛBUE'), 'ebue');
      expect(VoicePhrases.normalize('to   mu.'), 'to mu');
    });
  });

  group('Gemini reply parsing (spec 3.1.3)', () {
    ({VoiceCommand command, String? reason})? p(String s) =>
        GeminiService.parseReply(s);

    test('parses clean JSON', () {
      final r = p('{"command":"CLOSE","targetPosition":0,"reason":"too hot"}')!;
      expect(r.command.command, 'CLOSE');
      expect(r.reason, 'too hot');
    });

    test('strips markdown fences', () {
      final r = p('```json\n{"command":"OPEN","targetPosition":100}\n```')!;
      expect(r.command.command, 'OPEN');
    });

    test('GOTO carries a clamped target', () {
      final r = p('{"command":"GOTO","targetPosition":250}')!;
      expect(r.command.command, 'GOTO');
      expect(r.command.targetPosition, 100);
    });

    test('malformed reply becomes NONE, never throws', () {
      expect(p('not json at all')!.command, VoiceCommand.none);
      expect(p('{"command":"DANCE"}')!.command, VoiceCommand.none);
      expect(GeminiService.parseReply(null), isNull);
    });
  });

  group('Resolver chain order (spec 3.1)', () {
    // A resolver whose services never get called for a local match.
    VoiceResolver resolverWith(http.Client khayaClient, http.Client gemClient) {
      return VoiceResolver(
        khaya: KhayaService(client: khayaClient, apiKey: 'k'),
        gemini: GeminiService(client: gemClient, apiKey: 'g'),
      );
    }

    test('local match short-circuits before any network call', () async {
      var networkHits = 0;
      final client = MockClient((_) async {
        networkHits++;
        return http.Response('', 500);
      });
      final resolver = resolverWith(client, client);

      final r = await resolver.resolve('open the curtain');
      expect(r.command.command, 'OPEN');
      expect(r.matchedBy, VoiceMatchedBy.local);
      expect(networkHits, 0, reason: 'local match must not hit the network');
    });

    test('falls to Khaya translation when local misses', () async {
      final khaya = MockClient((req) async {
        // Khaya returns an English translation that the table understands.
        return http.Response(jsonEncode('close the curtain'), 200);
      });
      final gemini = MockClient((_) async => http.Response('', 500));
      final resolver = resolverWith(khaya, gemini);

      final r = await resolver.resolve('yɛ no ntɛm'); // not in the local table
      expect(r.command.command, 'CLOSE');
      expect(r.matchedBy, VoiceMatchedBy.khaya);
    });

    test('falls to Gemini when local and Khaya both miss', () async {
      final khaya = MockClient((_) async => http.Response('', 500));
      final gemini = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '{"command":"CLOSE","reason":"it is too bright"}'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      });
      final resolver = resolverWith(khaya, gemini);

      final r = await resolver.resolve("it's too bright in here");
      expect(r.command.command, 'CLOSE');
      expect(r.matchedBy, VoiceMatchedBy.llm);
      expect(r.note, 'it is too bright');
    });

    test('all three miss -> not understood, transcript preserved', () async {
      final client = MockClient((_) async => http.Response('', 500));
      final resolver = resolverWith(client, client);

      final r = await resolver.resolve('tell me a joke');
      expect(r.understood, isFalse);
      expect(r.transcript, 'tell me a joke');
      expect(r.matchedBy, VoiceMatchedBy.none);
    });
  });
}
