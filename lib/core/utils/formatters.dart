import 'package:intl/intl.dart';

/// Date and duration formatting.
///
/// Escrow is a waiting game — "3 days left to confirm", "opened 4 hours ago" —
/// so these strings appear constantly and must all read the same way.
abstract final class Fmt {
  static final _time = DateFormat('h:mm a');
  static final _dayMonth = DateFormat('d MMM');
  static final _dayMonthYear = DateFormat('d MMM yyyy');
  static final _full = DateFormat('d MMM yyyy, h:mm a');

  /// `Just now`, `4 hours ago`, `Yesterday`, `12 Mar`.
  ///
  /// Switches to an absolute date after a week: "23 days ago" makes the reader
  /// do arithmetic, and nobody thinks of last month in days.
  static String relative(DateTime at) {
    final now = DateTime.now();
    final diff = now.difference(at);

    if (diff.isNegative) return upcoming(at);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';
    if (at.year == now.year) return _dayMonth.format(at);
    return _dayMonthYear.format(at);
  }

  /// For deadlines: `in 2 days`, `in 4 hours`, `Today`.
  static String upcoming(DateTime at) {
    final left = at.difference(DateTime.now());
    if (left.isNegative) return 'Overdue';
    if (left.inMinutes < 60) return 'in ${left.inMinutes}m';
    if (left.inHours < 24) return 'in ${left.inHours}h';
    if (left.inDays == 1) return 'Tomorrow';
    if (left.inDays < 14) return 'in ${left.inDays} days';
    return _dayMonth.format(at);
  }

  /// A countdown that never lies by rounding down to zero while time remains.
  /// `2d 4h`, `4h 12m`, `Less than a minute`.
  static String countdown(Duration left) {
    if (left <= Duration.zero) return 'Time is up';
    if (left.inDays > 0) {
      return '${left.inDays}d ${left.inHours.remainder(24)}h';
    }
    if (left.inHours > 0) {
      return '${left.inHours}h ${left.inMinutes.remainder(60)}m';
    }
    if (left.inMinutes > 0) return '${left.inMinutes}m';
    return 'Less than a minute';
  }

  /// `12 Mar 2026, 4:30 PM`. For receipts and audit records, where an absolute
  /// timestamp is the whole point.
  static String absolute(DateTime at) => _full.format(at);

  static String time(DateTime at) => _time.format(at);

  /// Groups a message list by day. Returns `Today`, `Yesterday`, or `12 Mar`.
  static String dayLabel(DateTime at) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final that = DateTime(at.year, at.month, at.day);
    final diff = today.difference(that).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (at.year == now.year) return _dayMonth.format(at);
    return _dayMonthYear.format(at);
  }

  /// True when the two timestamps fall on the same calendar day.
  static bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
