import 'device_time.dart';

/// Formats a unix-ms timestamp as a short relative label, e.g. "4s ago".
/// Returns "never" for a zero/absent timestamp.
///
/// A device that reports uptime instead of wall-clock time (see
/// [isWallClockMs]) would otherwise read as decades old, so those values are
/// reported as "just now" rather than as nonsense.
String relativeTime(int unixMs, {DateTime? now}) {
  if (unixMs <= 0) return 'never';
  if (!isWallClockMs(unixMs)) return 'just now';
  final then = DateTime.fromMillisecondsSinceEpoch(unixMs);
  final current = now ?? DateTime.now();
  var diff = current.difference(then);
  if (diff.isNegative) diff = Duration.zero; // clock skew — treat as "now"

  final seconds = diff.inSeconds;
  if (seconds < 5) return 'just now';
  if (seconds < 60) return '${seconds}s ago';
  final minutes = diff.inMinutes;
  if (minutes < 60) return '${minutes}m ago';
  final hours = diff.inHours;
  if (hours < 24) return '${hours}h ago';
  final days = diff.inDays;
  if (days < 7) return '${days}d ago';
  final weeks = (days / 7).floor();
  if (weeks < 5) return '${weeks}w ago';
  final months = (days / 30).floor();
  if (months < 12) return '${months}mo ago';
  return '${(days / 365).floor()}y ago';
}
