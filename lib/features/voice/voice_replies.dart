import 'voice_result.dart';

/// Optional room context, so a reply can say something true rather than
/// something generic. Every field is nullable: the app must still be able to
/// answer before a single sensor reading has arrived.
class ReplyContext {
  const ReplyContext({this.temperature, this.position, this.now});

  final double? temperature;

  /// Percent open *before* the command, used to notice a no-op.
  final int? position;

  final DateTime? now;

  static const empty = ReplyContext();
}

/// What KARMAR says back, in English and in Twi (v2 — spoken replies).
///
/// Kept as pure functions of [VoiceResult] + [ReplyContext] so the wording can
/// be unit-tested without a microphone, a speaker or a device. Nothing here
/// touches a plugin.
///
/// ## On the Twi
/// These are deliberately short, common constructions. They were written by
/// someone who does not speak Twi natively, so **have a Twi speaker check the
/// phrasing before the demo** — the grammar is the part most likely to be
/// slightly off, not the vocabulary.
abstract final class VoiceReplies {
  /// Variation is seeded by the transcript rather than a random source, so the
  /// same words always produce the same reply. That keeps the tests
  /// deterministic and stops the app sounding erratic when someone repeats a
  /// command because they weren't heard the first time.
  static int _pick(String seed, int n) {
    var h = 0;
    for (final unit in seed.codeUnits) {
      h = (h * 31 + unit) & 0x7fffffff;
    }
    return h % n;
  }

  static String english(
    VoiceResult result, [
    ReplyContext ctx = ReplyContext.empty,
  ]) {
    if (!result.understood) {
      const misses = [
        "Sorry, I didn't catch that.",
        "I didn't get that one.",
        'Say that again for me?',
      ];
      return misses[_pick(result.transcript, misses.length)];
    }

    final noop = _isNoOp(result, ctx);
    if (noop != null) return noop;

    switch (result.command.command) {
      case 'OPEN':
        const lines = [
          'Opening up.',
          'Opening the curtain.',
          'On it — opening.',
        ];
        return _withWarmth(lines[_pick(result.transcript, lines.length)], ctx);
      case 'CLOSE':
        const lines = [
          'Closing up.',
          'Closing the curtain.',
          'Shutting it now.',
        ];
        return _withWarmth(lines[_pick(result.transcript, lines.length)], ctx);
      case 'STOP':
        return 'Stopped.';
      case 'GOTO':
        final pct = result.command.targetPosition ?? 0;
        if (pct == 50) return 'Halfway it is.';
        if (pct == 0) return 'Closing up.';
        if (pct == 100) return 'Opening up.';
        return 'Setting it to $pct percent.';
      default:
        return 'Done.';
    }
  }

  /// The Twi reply. Mirrors [english] but stays plainer — a spoken sentence in
  /// a second language is harder to follow, so there is no small talk here.
  static String twi(VoiceResult result) {
    if (!result.understood) return 'Mente aseɛ. Ka bio.';

    switch (result.command.command) {
      case 'OPEN':
        return 'Merebue no.';
      case 'CLOSE':
        return 'Mereto mu.';
      case 'STOP':
        return 'Magyae.';
      case 'GOTO':
        final pct = result.command.targetPosition ?? 0;
        if (pct == 50) return 'Mede rekɔ fa.';
        if (pct == 0) return 'Mereto mu.';
        if (pct == 100) return 'Merebue no.';
        return 'Mede rekɔ $pct.';
      default:
        return 'Mayɛ.';
    }
  }

  /// Notices when the curtain is already where it was just asked to go. Saying
  /// "opening" to an already-open curtain is the kind of small dishonesty that
  /// makes an assistant feel dumb.
  static String? _isNoOp(VoiceResult result, ReplyContext ctx) {
    final at = ctx.position;
    if (at == null) return null;

    final target = switch (result.command.command) {
      'OPEN' => 100,
      'CLOSE' => 0,
      'GOTO' => result.command.targetPosition,
      _ => null,
    };
    if (target == null) return null;
    if ((at - target).abs() > 2) return null;

    return switch (target) {
      100 => "It's already open.",
      0 => "It's already closed.",
      _ => "It's already there.",
    };
  }

  /// Adds a reason when the room justifies one. Only fires on a genuinely hot
  /// room and only when closing, so it stays a remark rather than a tic.
  static String _withWarmth(String base, ReplyContext ctx) {
    final t = ctx.temperature;
    if (t == null || t < 30) return base;
    if (!base.toLowerCase().contains('clos') &&
        !base.toLowerCase().contains('shut')) {
      return base;
    }
    return '$base It\'s ${t.round()} degrees in here.';
  }
}
