import '../../core/progress.dart';

/// One short line for the day, or null before the first tick. It stays the
/// same all day, so there is never more than one.
String? dailyMessage(Progress progress) {
  final today = progress.today;
  if (progress.doneOn(today) == 0) return null;
  if (progress.activeDays(progress.firstDay!, today - 1) == 0) {
    return 'That’s a start. Well done.';
  }
  // A rest day isn't a missed one.
  final back = progress.doneOn(today - 1) == 0 && !progress.isRest(today - 1);
  final lines = back ? _backLines : _lines;
  return lines[today.number % lines.length];
}

/// After a day without any habit done.
const _backLines = [
  'Good to have you back.',
  'You came back. That’s the hard part.',
  'A day off doesn’t undo what you’ve built.',
  'Picking it up again is a skill too.',
  'Today is a fine day to carry on.',
];

const _lines = [
  'Small things add up.',
  'You kept your word to yourself.',
  'Showing up is most of it.',
  'That took effort. It counts.',
  'Another square filled in.',
  'Steady beats perfect.',
  'You’ll be glad you did this.',
  'One more day of doing what you said.',
  'It gets easier from here.',
  'Quiet progress is still progress.',
  'You made time for this today.',
  'Future you says thanks.',
  'Little by little, it becomes who you are.',
  'You’re building something here.',
  'Done is better than perfect.',
  'That’s one thing off your mind.',
  'You chose this, and you did it.',
  'Keep it simple. Keep it going.',
  'Today went into the grid.',
  'A good day starts with one tick.',
  'Doing it on a slow day counts too.',
];
