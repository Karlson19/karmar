import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'gemini_service.dart';
import 'khaya_service.dart';
import 'speech_output.dart';
import 'voice_resolver.dart';

final khayaServiceProvider = Provider<KhayaService>((ref) {
  final service = KhayaService();
  ref.onDispose(service.dispose);
  return service;
});

final geminiServiceProvider = Provider<GeminiService>((ref) {
  final service = GeminiService();
  ref.onDispose(service.dispose);
  return service;
});

/// The full local → Khaya → Gemini resolver chain (v2 spec 3.1).
final voiceResolverProvider = Provider<VoiceResolver>((ref) {
  return VoiceResolver(
    khaya: ref.watch(khayaServiceProvider),
    gemini: ref.watch(geminiServiceProvider),
  );
});

/// The spoken reply voice — English on-device, Twi via Khaya.
///
/// Shares the one [KhayaService] so there is a single http client and a single
/// place the key is read.
final speechOutputProvider = Provider<SpeechOutput>((ref) {
  final out = SpeechOutput(khaya: ref.watch(khayaServiceProvider));
  ref.onDispose(out.dispose);
  return out;
});
