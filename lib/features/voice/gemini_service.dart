import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../config/api_keys.dart';
import 'voice_result.dart';

/// The LLM fallback (v2 spec 3.1.3): for phrasings the phrase table can't cover,
/// like "it's too bright in here" or "let some light in". Uses Google Gemini.
///
/// The model is forced to reply with strict JSON only. The reply is parsed
/// defensively — markdown fences stripped, wrapped in try/catch — and anything
/// unparseable becomes NONE. A command is NEVER written to Firebase from an
/// unparsed or malformed response. 4-second timeout; failures return null.
class GeminiService {
  GeminiService({http.Client? client, this.apiKey = ApiKeys.gemini})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String apiKey;

  /// Auto-updating Flash alias. Deliberately an alias, not a pinned version:
  /// specific versions get retired (gemini-2.0-flash began returning 404), and
  /// a demo shouldn't break because a model was sunset. Verified end-to-end
  /// against this endpoint — returns strict JSON in well under the timeout.
  static const String model = 'gemini-flash-latest';

  static const String _systemPrompt =
      'You control a smart window curtain. 0 means fully closed, 100 means '
      'fully open. Translate the user\'s intent into exactly one action. '
      'Reply with ONLY a JSON object, no prose, no markdown:\n'
      '{"command": "OPEN"|"CLOSE"|"STOP"|"GOTO"|"NONE", '
      '"targetPosition": <0-100 integer>, "reason": "<short>"}\n'
      'Guidance: too bright / too hot / sun in my eyes => CLOSE. '
      'too dark / let light in / gloomy => OPEN. '
      'a specific amount (e.g. "half") => GOTO with targetPosition. '
      'anything not about the curtain => NONE.';

  bool get isConfigured => apiKey.isNotEmpty;

  Uri get _endpoint => Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/models/$model'
    ':generateContent?key=$apiKey',
  );

  /// Returns the resolved command and the model's short reason, or null on any
  /// failure so the resolver falls through to "not understood".
  Future<({VoiceCommand command, String? reason})?> resolve(
    String transcript,
  ) async {
    if (!isConfigured || transcript.trim().isEmpty) return null;
    try {
      final resp = await _client
          .post(
            _endpoint,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'system_instruction': {
                'parts': [
                  {'text': _systemPrompt},
                ],
              },
              'contents': [
                {
                  'parts': [
                    {'text': transcript},
                  ],
                },
              ],
              'generationConfig': {
                'temperature': 0,
                'responseMimeType': 'application/json',
              },
            }),
          )
          .timeout(const Duration(seconds: 4));

      if (resp.statusCode != 200) return null;
      final text = _extractText(resp.body);
      return parseReply(text);
    } catch (_) {
      return null;
    }
  }

  /// Pulls `candidates[0].content.parts[0].text` out of a Gemini response.
  static String? _extractText(String body) {
    try {
      final decoded = jsonDecode(body) as Map<String, Object?>;
      final candidates = decoded['candidates'] as List<Object?>?;
      if (candidates == null || candidates.isEmpty) return null;
      final content = (candidates.first as Map)['content'] as Map?;
      final parts = content?['parts'] as List?;
      final text = (parts?.first as Map?)?['text'];
      return text is String ? text : null;
    } catch (_) {
      return null;
    }
  }

  /// Parses the model's strict-JSON reply into a command + reason. Public and
  /// static so it can be unit-tested directly. Unparseable => NONE, never null,
  /// so a malformed reply is a safe no-op rather than a wrong action.
  static ({VoiceCommand command, String? reason})? parseReply(String? raw) {
    if (raw == null) return null;
    var s = raw.trim();
    // Strip markdown fences if the model wrapped the JSON.
    s = s.replaceAll(RegExp(r'^```(?:json)?', multiLine: true), '');
    s = s.replaceAll('```', '').trim();
    // Keep only the outermost JSON object if there's stray text around it.
    final start = s.indexOf('{');
    final end = s.lastIndexOf('}');
    if (start != -1 && end > start) s = s.substring(start, end + 1);

    try {
      final j = jsonDecode(s) as Map<String, Object?>;
      final cmd = (j['command'] as String? ?? 'NONE').toUpperCase();
      const valid = {'OPEN', 'CLOSE', 'STOP', 'GOTO', 'NONE'};
      if (!valid.contains(cmd)) {
        return (command: VoiceCommand.none, reason: null);
      }
      final reason = j['reason'] is String ? j['reason'] as String : null;
      if (cmd == 'GOTO') {
        final raw = j['targetPosition'];
        final target = raw is num ? raw.round().clamp(0, 100) : 50;
        return (
          command: VoiceCommand('GOTO', targetPosition: target),
          reason: reason,
        );
      }
      return (command: VoiceCommand(cmd), reason: reason);
    } catch (_) {
      return (command: VoiceCommand.none, reason: null);
    }
  }

  void dispose() => _client.close();
}
