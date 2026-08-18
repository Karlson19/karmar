import 'parse.dart';

/// The curtain's motion state, from `position/state`.
enum CurtainState {
  open('Open'),
  closed('Closed'),
  partial('Partial'),
  moving('Moving');

  const CurtainState(this.label);
  final String label;

  bool get isMoving => this == CurtainState.moving;

  static CurtainState fromString(String raw) {
    switch (raw.toLowerCase()) {
      case 'open':
        return CurtainState.open;
      case 'closed':
        return CurtainState.closed;
      case 'moving':
        return CurtainState.moving;
      case 'partial':
      default:
        return CurtainState.partial;
    }
  }
}

/// `smartcurtain/position` — read only (written by the ESP32).
class CurtainPosition {
  const CurtainPosition({
    required this.current,
    required this.steps,
    required this.state,
  });

  /// 0 to 100, percent open. 0 = fully closed, 100 = fully open.
  final double current;

  /// Raw stepper count.
  final int steps;

  final CurtainState state;

  static const empty = CurtainPosition(
    current: 0,
    steps: 0,
    state: CurtainState.closed,
  );

  factory CurtainPosition.fromMap(Map<String, Object?> map) => CurtainPosition(
    current: asDouble(map['current']).clamp(0, 100).toDouble(),
    steps: asInt(map['steps']),
    state: CurtainState.fromString(asString(map['state'], 'partial')),
  );
}
