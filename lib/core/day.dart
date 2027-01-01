/// A calendar day with no time attached.
///
/// Stored as a whole number of days, so moving between days is plain
/// arithmetic and daylight-saving changes can't skip or repeat one.
extension type const Day(int number) {
  factory Day.of(int year, int month, int day) =>
      Day(DateTime.utc(year, month, day).millisecondsSinceEpoch ~/ _dayMs);

  /// The day on the person's own calendar at [time].
  factory Day.from(DateTime time) => Day.of(time.year, time.month, time.day);

  static const _dayMs = 86400000;

  static Day? tryParse(String text) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
    if (m == null) return null;
    return Day.of(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }

  DateTime get date =>
      DateTime.fromMillisecondsSinceEpoch(number * _dayMs, isUtc: true);
  int get year => date.year;
  int get month => date.month;
  int get dayOfMonth => date.day;

  /// 1 for Monday through 7 for Sunday.
  int get weekday => (number + 3) % 7 + 1;

  Day operator +(int days) => Day(number + days);
  Day operator -(int days) => Day(number - days);
  bool operator <(Day other) => number < other.number;
  bool operator <=(Day other) => number <= other.number;
  bool operator >(Day other) => number > other.number;

  Day startOfWeek({required bool sunday}) =>
      this - (sunday ? weekday % 7 : weekday - 1);

  /// The form used in saved data, such as 2026-12-25.
  String get key =>
      '$year-${month.toString().padLeft(2, '0')}-${dayOfMonth.toString().padLeft(2, '0')}';

  String get weekdayShort => weekdayNames[weekday - 1].substring(0, 3);

  /// Such as "25 December".
  String get short => '$dayOfMonth ${monthNames[month - 1]}';

  /// Such as "Friday 25 December".
  String get long => '${weekdayNames[weekday - 1]} $short';
}

const weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday', //
];
const monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', //
  'September', 'October', 'November', 'December',
];
