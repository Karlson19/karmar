// TEMPLATE — copy this file to `api_keys.dart` (same folder) and paste your
// real keys. `api_keys.dart` is gitignored and must never be committed.
//
//   cp lib/config/api_keys.example.dart lib/config/api_keys.dart
//
// Leave a key empty ('') to disable that service — the voice resolver simply
// skips it and falls through to the next step, so the app still runs.
class ApiKeys {
  /// GhanaNLP Khaya subscription key (the `Ocp-Apim-Subscription-Key`).
  /// Get it from https://translation.ghananlp.org (your account → subscriptions).
  static const String khaya = '';

  /// Google AI Studio (Gemini) API key. https://aistudio.google.com/apikey
  static const String gemini = '';
}
