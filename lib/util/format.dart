/// Time and distance helpers. The engine stores times as "seconds after midnight".

/// 21900 -> "6:05 AM" (values past midnight wrap around).
String formatTime(int seconds) {
  final s = ((seconds % 86400) + 86400) % 86400;
  final h24 = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final suffix = h24 >= 12 ? 'PM' : 'AM';
  final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
  return '$h12:${m.toString().padLeft(2, '0')} $suffix';
}

/// 95 -> "1 h 35 min", 40 -> "40 min"
String formatDuration(num totalMinutes) {
  final m = totalMinutes < 0 ? 0 : totalMinutes.round();
  if (m < 60) return '$m min';
  final h = m ~/ 60;
  final rest = m % 60;
  return rest == 0 ? '$h h' : '$h h $rest min';
}

/// Text for the big number on a departure row. Returns null when the bus is
/// far away and the clock time alone is enough.
String? formatCountdown(int minutesAway, bool tomorrow) {
  if (tomorrow) return 'Tomorrow';
  if (minutesAway <= 0) return 'Now';
  if (minutesAway < 60) return '$minutesAway min';
  return null;
}

String formatDistance(int meters) {
  if (meters < 1000) return '$meters m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}
