import 'package:flutter/material.dart';

import 'parse.dart';

/// Who last moved the curtain, derived from `control/source` (v2 spec 3.5).
enum CommandSource {
  you('Moved by you', Icons.person_rounded),
  voice('Moved by voice', Icons.mic_rounded),
  schedule('Moved by schedule', Icons.schedule_rounded),
  automatic('Moved automatically', Icons.auto_awesome_rounded),
  none('', Icons.help_outline_rounded);

  const CommandSource(this.label, this.icon);

  final String label;
  final IconData icon;

  bool get isKnown => this != CommandSource.none;

  /// Maps the raw `source` string to a human label. The firmware/app write
  /// "app", "voice", "schedule", "weather", "routine", "automation".
  static CommandSource fromString(String raw) {
    switch (raw.toLowerCase()) {
      case 'app':
        return CommandSource.you;
      case 'voice':
        return CommandSource.voice;
      case 'schedule':
        return CommandSource.schedule;
      case 'weather':
      case 'routine':
      case 'automation':
      case 'auto':
        return CommandSource.automatic;
      default:
        return CommandSource.none;
    }
  }
}

/// `smartcurtain/control` — what the app last asked the curtain to do. The app
/// writes this node; reading it back drives the override indicator.
class ControlState {
  const ControlState({
    required this.command,
    required this.targetPosition,
    required this.source,
    required this.timestamp,
  });

  final String command;
  final int targetPosition;
  final CommandSource source;
  final int timestamp;

  static const empty = ControlState(
    command: 'NONE',
    targetPosition: 0,
    source: CommandSource.none,
    timestamp: 0,
  );

  factory ControlState.fromMap(Map<String, Object?> map) => ControlState(
    command: asString(map['command'], 'NONE'),
    targetPosition: asInt(map['targetPosition']),
    source: CommandSource.fromString(asString(map['source'])),
    timestamp: asInt(map['timestamp']),
  );
}
