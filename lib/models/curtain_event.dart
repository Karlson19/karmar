import 'parse.dart';

/// A command the user issued, logged locally (v2 spec 3.2). Two jobs:
///  - drawn as a marker on the history charts (spec 3.4), and
///  - fed to the routine learner to spot habits (spec 3.2).
///
/// Stays on the device; it is never written to Firebase.
class CurtainEvent {
  const CurtainEvent({
    required this.timestamp,
    required this.command,
    this.targetPosition,
  });

  /// Unix ms.
  final int timestamp;

  /// OPEN | CLOSE | STOP | GOTO.
  final String command;
  final int? targetPosition;

  DateTime get time => DateTime.fromMillisecondsSinceEpoch(timestamp);

  /// 1 = Monday … 7 = Sunday, matching [DateTime.weekday].
  int get dayOfWeek => time.weekday;

  int get minutesSinceMidnight => time.hour * 60 + time.minute;

  Map<String, Object?> toMap() => {
    't': timestamp,
    'cmd': command,
    'target': targetPosition,
    // Stored explicitly as the spec names them, so the log is self-describing
    // if anyone inspects it.
    'dayOfWeek': dayOfWeek,
    'minutesSinceMidnight': minutesSinceMidnight,
  };

  factory CurtainEvent.fromMap(Map<String, Object?> map) => CurtainEvent(
    timestamp: asInt(map['t']),
    command: asString(map['cmd']),
    targetPosition: map['target'] == null ? null : asInt(map['target']),
  );
}
