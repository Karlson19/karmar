/// Which resolver produced a voice result (v2 spec 3.1). Surfaced in the UI so
/// the examiner can see exactly how the app understood the words.
enum VoiceMatchedBy {
  local('phrase table'),
  khaya('Khaya AI'),
  llm('Gemini'),
  none('');

  const VoiceMatchedBy(this.label);
  final String label;
}

/// A curtain command distilled from speech: one of the firmware verbs plus an
/// optional target for GOTO. Never invents new command strings (v2 spec §1).
class VoiceCommand {
  const VoiceCommand(this.command, {this.targetPosition});

  /// OPEN | CLOSE | STOP | GOTO | NONE.
  final String command;

  /// 0..100, only meaningful when [command] is GOTO.
  final int? targetPosition;

  static const none = VoiceCommand('NONE');

  bool get isActionable => command != 'NONE';

  /// Present-tense description of what will happen, for the confirmation line.
  String get humanAction {
    switch (command) {
      case 'OPEN':
        return 'Opening';
      case 'CLOSE':
        return 'Closing';
      case 'STOP':
        return 'Stopping';
      case 'GOTO':
        return 'Setting to ${targetPosition ?? 0}%';
      default:
        return 'Not understood';
    }
  }

  @override
  bool operator ==(Object other) =>
      other is VoiceCommand &&
      other.command == command &&
      other.targetPosition == targetPosition;

  @override
  int get hashCode => Object.hash(command, targetPosition);
}

/// The full outcome of one voice interaction. [transcript] is always populated
/// (the words heard are always shown, v2 spec 3.1.4).
class VoiceResult {
  const VoiceResult({
    required this.transcript,
    required this.command,
    required this.matchedBy,
    this.note,
    this.spokenTwi = false,
  });

  final String transcript;
  final VoiceCommand command;
  final VoiceMatchedBy matchedBy;

  /// Optional extra context — an LLM's reason, or the Khaya translation used.
  final String? note;

  /// True when the user addressed the app in Twi, so the spoken reply should
  /// come back in Twi rather than English. Set either by a Twi row winning in
  /// the local table, or by Khaya having been the resolver that understood it
  /// (translating Twi→English is only reached for Twi input in the first
  /// place).
  final bool spokenTwi;

  bool get understood => command.isActionable;

  factory VoiceResult.notUnderstood(String transcript) => VoiceResult(
    transcript: transcript,
    command: VoiceCommand.none,
    matchedBy: VoiceMatchedBy.none,
  );
}
