import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../config/api_keys.dart';

/// Wraps the GhanaNLP Khaya AI API (v2 spec 3.1.2).
///
/// Khaya exposes both Twi ASR and Twi↔English translation. We use the
/// **Translation v1** endpoint (the documented, audio-free path): the device's
/// speech-to-text yields a transcript, and when the local phrase table misses,
/// we translate that Twi transcript to English and re-match. The single public
/// method [twiToEnglish] is the interface — to switch to ASR later, keep the
/// method and change the implementation (as the spec instructs).
///
/// Hard requirements (spec): 3-second timeout, and any failure returns null so
/// the resolver falls through — never a thrown error, never a raw message.
class KhayaService {
  KhayaService({http.Client? client, this.apiKey = ApiKeys.khaya})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String apiKey;

  /// Azure APIM gateway. If your portal shows a different base on the
  /// "Translation API v1" page, change it here only.
  static const String baseUrl = 'https://translation-api.ghananlp.org';
  static const String translatePath = '/v1/translate';

  /// v1 uses two-letter codes ("tw-en"); v2 uses ISO 639-3 ("twi-eng").
  static const String twiToEnglishLang = 'tw-en';

  bool get isConfigured => apiKey.isNotEmpty;

  Future<String?> twiToEnglish(String twi) async {
    if (!isConfigured || twi.trim().isEmpty) return null;
    try {
      final resp = await _client
          .post(
            Uri.parse('$baseUrl$translatePath'),
            headers: {
              'Content-Type': 'application/json',
              'Ocp-Apim-Subscription-Key': apiKey,
            },
            body: jsonEncode({'in': twi, 'lang': twiToEnglishLang}),
          )
          .timeout(const Duration(seconds: 3));

      if (resp.statusCode != 200) return null;
      return _extractTranslation(resp.body);
    } catch (_) {
      // Timeout, offline, bad response — fall through to the next resolver.
      return null;
    }
  }

  /// Speaks [twi] using Khaya's text-to-speech, returning the audio bytes.
  ///
  /// Android's on-device TTS has no Twi voice, so this is the only way to
  /// answer in Twi at all. Returns null on any failure — a missing key, a
  /// timeout, a changed endpoint — and the caller then falls back to the
  /// English voice. A spoken reply is a nicety; it must never be able to
  /// break a command that already worked.
  ///
  /// Given 5 seconds rather than the translator's 3: this is on the reply
  /// path, where the command has already been sent and the curtain is
  /// already moving, so a slightly longer wait costs the user nothing.
  ///
  /// **If Khaya's portal shows a different TTS path, change [ttsPath] only.**
  Future<Uint8List?> twiSpeech(String twi) async {
    if (!isConfigured || twi.trim().isEmpty) return null;
    try {
      final resp = await _client
          .post(
            Uri.parse('$baseUrl$ttsPath'),
            headers: {
              'Content-Type': 'application/json',
              'Ocp-Apim-Subscription-Key': apiKey,
            },
            body: jsonEncode({'text': twi, 'language': ttsLang}),
          )
          .timeout(const Duration(seconds: 5));

      if (resp.statusCode != 200) return null;
      if (resp.bodyBytes.isEmpty) return null;
      return resp.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  static const String ttsPath = '/tts/v1/tts';
  static const String ttsLang = 'tw';

  /// The API may return a bare JSON string or an object; handle both.
  static String? _extractTranslation(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is String) return decoded.trim().isEmpty ? null : decoded;
      if (decoded is Map) {
        for (final key in ['translation', 'output', 'out', 'text', 'result']) {
          final v = decoded[key];
          if (v is String && v.trim().isNotEmpty) return v;
        }
      }
    } catch (_) {
      // Some deployments return the raw translated text, not JSON.
      if (body.trim().isNotEmpty) return body.trim();
    }
    return null;
  }

  void dispose() => _client.close();
}
