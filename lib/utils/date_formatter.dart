import 'package:intl/intl.dart';

/// Consistent local date/time formatting helpers.
class DateFormatter {
  const DateFormatter._();

  static final DateFormat _dayHeader = DateFormat('EEE, d MMM yyyy');
  static final DateFormat _timeOnly = DateFormat('h:mm a');
  static final DateFormat _dateTime = DateFormat('EEE, d MMM · h:mm a');

  static String formatDayHeader(DateTime dt) => _dayHeader.format(dt.toLocal());

  static String formatTime(DateTime dt) => _timeOnly.format(dt.toLocal());

  static String formatDateTime(DateTime dt) => _dateTime.format(dt.toLocal());

  static String formatTimeRange(DateTime startAt, DateTime endAt) {
    final s = startAt.toLocal();
    final e = endAt.toLocal();
    final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
    if (sameDay) {
      return '${_dayHeader.format(s)} · ${_timeOnly.format(s)} – ${_timeOnly.format(e)}';
    }
    return '${_dateTime.format(s)} – ${_dateTime.format(e)}';
  }

  /// Stable sortable day key (`yyyy-MM-dd`) in local time.
  static String dayKey(DateTime dt) {
    final local = dt.toLocal();
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '${local.year}-$m-$d';
  }
}
