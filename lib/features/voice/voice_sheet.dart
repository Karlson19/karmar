import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/providers.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import 'speech_service.dart';
import 'voice_providers.dart';
import 'voice_result.dart';
import 'widgets/siri_orb.dart';

/// Opens the voice listening sheet (v2 spec 3.1.4). Returns when it closes.
Future<void> showVoiceSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const VoiceSheet(),
  );
}

enum _Phase { initializing, listening, thinking, success, failed, denied }

class VoiceSheet extends ConsumerStatefulWidget {
  const VoiceSheet({super.key});

  @override
  ConsumerState<VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends ConsumerState<VoiceSheet> {
  final _speech = SpeechService();

  _Phase _phase = _Phase.initializing;
  String _transcript = '';
  VoiceResult? _result;
  double _level = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _phase = _Phase.initializing;
      _transcript = '';
      _result = null;
    });
    final ok = await _speech.initialize();
    if (!mounted) return;
    if (!ok) {
      setState(() => _phase = _Phase.denied);
      return;
    }
    setState(() => _phase = _Phase.listening);
    await _speech.listen(
      onPartial: (t) {
        if (mounted) setState(() => _transcript = t);
      },
      onFinal: _onFinalTranscript,
      onSoundLevel: (level) {
        // speech_to_text reports roughly -2..10; normalise to 0..1.
        if (mounted) setState(() => _level = (level / 10).clamp(0, 1));
      },
    );
  }

  Future<void> _onFinalTranscript(String transcript) async {
    if (!mounted) return;
    setState(() {
      _transcript = transcript;
      _phase = _Phase.thinking;
    });

    final resolver = ref.read(voiceResolverProvider);
    final result = await resolver.resolve(transcript);
    if (!mounted) return;

    if (result.understood) {
      // Write the command, tagged as a voice-sourced move (v2 §1 / 3.5).
      final repo = ref.read(curtainRepositoryProvider);
      await repo.sendCommand(
        result.command.command,
        targetPosition: result.command.targetPosition,
        source: 'voice',
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _phase = _Phase.success;
      });
      // Linger on the confirmation, then close.
      await Future.delayed(const Duration(milliseconds: 1700));
      if (mounted) Navigator.of(context).maybePop();
    } else {
      setState(() {
        _result = result;
        _phase = _Phase.failed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.semantic.muted.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            _buildBody(context),
            const SizedBox(height: 24),
            _buildActions(context),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final text = Theme.of(context).textTheme;
    switch (_phase) {
      case _Phase.denied:
        return _Message(
          icon: Icons.mic_off_rounded,
          title: 'Microphone needed',
          body:
              'KARMAR listens for your command through the microphone. Turn it '
              'on for KARMAR in your phone settings, then try again.',
        );
      case _Phase.success:
        final r = _result!;
        return Column(
          children: [
            const _ResultBadge(icon: Icons.check_rounded),
            const SizedBox(height: 20),
            Text(r.command.humanAction, style: text.headlineSmall),
            const SizedBox(height: 8),
            _HeardLine(transcript: r.transcript),
            const SizedBox(height: 6),
            Text('via ${r.matchedBy.label}', style: text.bodySmall),
            if (r.note != null) ...[
              const SizedBox(height: 4),
              Text(r.note!, style: text.bodySmall, textAlign: TextAlign.center),
            ],
          ],
        );
      case _Phase.failed:
        return Column(
          children: [
            const _ResultBadge(icon: Icons.hearing_disabled_rounded),
            const SizedBox(height: 20),
            Text("Didn't catch that", style: text.headlineSmall),
            const SizedBox(height: 8),
            _HeardLine(transcript: _transcript),
            const SizedBox(height: 6),
            Text(
              'Try again — say "open", "close", "stop", or "bue".',
              style: text.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case _Phase.initializing:
      case _Phase.listening:
      case _Phase.thinking:
        final listening = _phase == _Phase.listening;
        return Column(
          children: [
            SiriOrb(level: _level, active: listening),
            const SizedBox(height: 20),
            Text(
              _phase == _Phase.thinking
                  ? 'Working it out…'
                  : listening
                  ? 'Listening…'
                  : 'Getting ready…',
              style: text.headlineSmall,
            ),
            const SizedBox(height: 12),
            // Always show the transcript as it is recognised (spec 3.1.4).
            SizedBox(
              height: 48,
              child: Center(
                child: Text(
                  _transcript.isEmpty ? 'Say a command' : _transcript,
                  style: text.titleMedium?.copyWith(
                    color: _transcript.isEmpty ? context.semantic.muted : null,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildActions(BuildContext context) {
    switch (_phase) {
      case _Phase.failed:
      case _Phase.denied:
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Close'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _start,
                child: const Text('Try again'),
              ),
            ),
          ],
        );
      case _Phase.success:
        return const SizedBox(height: 4);
      case _Phase.initializing:
      case _Phase.listening:
      case _Phase.thinking:
        return SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child: const Text('Cancel'),
          ),
        );
    }
  }
}

class _HeardLine extends StatelessWidget {
  const _HeardLine({required this.transcript});
  final String transcript;

  @override
  Widget build(BuildContext context) {
    return Text(
      transcript.isEmpty ? 'Heard nothing' : 'Heard: "$transcript"',
      style: Theme.of(context).textTheme.bodyMedium,
      textAlign: TextAlign.center,
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Icon(icon, size: 44, color: context.semantic.muted),
        const SizedBox(height: 16),
        Text(title, style: text.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(body, style: text.bodyMedium, textAlign: TextAlign.center),
      ],
    );
  }
}

/// A calm amber disc with a result glyph, shown once listening has resolved.
class _ResultBadge extends StatelessWidget {
  const _ResultBadge({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 84,
      height: 84,
      decoration: BoxDecoration(
        color: AppColors.sun.withValues(alpha: 0.18),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 38, color: AppColors.sun),
    );
  }
}
