import '../../../../core/services/sounds.dart';
import '../../../../core/ui/format.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec'
];

String _two(int n) => n.toString().padLeft(2, '0');

/// A time the services sent, in the person's own time zone.
DateTime? chatTime(Object? v) => when(v);

String chatClock(DateTime t) => Sounds.prefs.value.clock24
    ? '${_two(t.hour)}:${_two(t.minute)}'
    : '${t.hour % 12 == 0 ? 12 : t.hour % 12}:${_two(t.minute)} ${t.hour < 12 ? 'am' : 'pm'}';

bool sameCalendarDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// The label above a run of messages: Today, Yesterday, a weekday or a date.
String chatDayLabel(DateTime t) {
  final now = DateTime.now();
  if (sameCalendarDay(t, now)) return 'Today';
  if (sameCalendarDay(t, now.subtract(const Duration(days: 1)))) {
    return 'Yesterday';
  }
  if (now.difference(t).inDays < 7) return _days[t.weekday - 1];
  final year = t.year == now.year ? '' : ' ${t.year}';
  return '${t.day} ${_months[t.month - 1]}$year';
}

/// The short time on the right of a chat in the list.
String chatListStamp(Object? v) {
  final t = when(v);
  if (t == null) return '';
  final now = DateTime.now();
  if (sameCalendarDay(t, now)) return chatClock(t);
  if (sameCalendarDay(t, now.subtract(const Duration(days: 1)))) {
    return 'Yesterday';
  }
  if (now.difference(t).inDays < 7) return _days[t.weekday - 1];
  return '${_two(t.day)}/${_two(t.month)}/${_two(t.year % 100)}';
}

/// What to show under a name when the person is not online.
String chatSeen(Object? v) {
  final t = when(v);
  if (t == null) return '';
  final now = DateTime.now();
  if (sameCalendarDay(t, now)) return 'last seen today at ${chatClock(t)}';
  if (sameCalendarDay(t, now.subtract(const Duration(days: 1)))) {
    return 'last seen yesterday at ${chatClock(t)}';
  }
  return 'last seen ${chatDayLabel(t)}';
}
