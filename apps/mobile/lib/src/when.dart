/// How a time, a size and a length are written.
///
/// The clock has 24 hours in all three languages. A day is the reader's own,
/// from midnight to midnight where the phone is.
library;

import 'dart:math' as math;

import 'l10n.dart';

/// The time beside a chat, a found message or a notice: the clock today, then
/// «вчера», then the short name of the day as long as that names only one day,
/// then day and month, and for another year the year as well.
String listTime(L10n l10n, DateTime at, {DateTime? now}) {
  final day = at.toLocal();
  final today = (now ?? DateTime.now()).toLocal();
  return switch (_daysAgo(day, today)) {
    0 => clock(l10n, day),
    1 => l10n.t('kit.yesterday'),
    > 1 && < _week => l10n.t('kit.${_days[day.weekday - 1]}'),
    _ => [
        _two(day.day),
        _two(day.month),
        if (day.year != today.year) '${day.year}',
      ].join('.'),
  };
}

/// The line over the messages of one day: «Сегодня», «Вчера», «Понедельник»,
/// «12 декабря», «12 декабря 2025».
String dayLine(L10n l10n, DateTime at, {DateTime? now}) {
  final day = at.toLocal();
  final today = (now ?? DateTime.now()).toLocal();
  return switch (_daysAgo(day, today)) {
    0 => l10n.t('kit.today'),
    1 => _capital(l10n.t('kit.yesterday')),
    > 1 && < _week => l10n.t('conversations.day_${_days[day.weekday - 1]}'),
    _ => _date(l10n, day, today),
  };
}

/// '08:05'.
String clock(L10n l10n, DateTime at) {
  final time = at.toLocal();
  return '${_two(time.hour)}:${_two(time.minute)}';
}

/// The day and the clock, where one message is spoken of: «Вчера, 19:20».
String dayAndClock(L10n l10n, DateTime at, {DateTime? now}) =>
    '${dayLine(l10n, at, now: now)}, ${clock(l10n, at)}';

/// A size as it is written: '3,1 МБ', '640 КБ'. What is there is never written
/// as nothing: the smallest is 1 КБ.
String sizeWords(L10n l10n, int bytes) =>
    bytes <= 0 ? l10n.size(0) : l10n.size(math.max(bytes, 1024));

/// How long a voice message or a video is: '0:07', '12:05', '1:02:03'. The part
/// of a second that has not passed is not counted.
String lengthWords(int milliseconds) {
  final seconds = math.max(0, milliseconds) ~/ 1000;
  final hours = seconds ~/ 3600;
  final minutes = seconds ~/ 60 % 60;
  return [
    if (hours > 0) '$hours',
    hours > 0 ? _two(minutes) : '$minutes',
    _two(seconds % 60),
  ].join(':');
}

/// A day in a sentence or in a row: «12 декабря», for another year with it.
String dateWords(L10n l10n, DateTime day) =>
    _date(l10n, day.toLocal(), DateTime.now());

/// A day so near that its year would only be in the way: «до 1 января».
String dayWords(L10n l10n, DateTime day) =>
    l10n.t('you.date_${day.month}', {'n': day.day});

/// From here on the name of a day would mean two of them.
const _week = 7;
const _days = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

/// How many midnights lie between the two. Counted in days of the calendar, not
/// in hours: a day in which the clocks change does not have 24 of them.
int _daysAgo(DateTime at, DateTime now) =>
    DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(at.year, at.month, at.day))
        .inDays;

String _date(L10n l10n, DateTime day, DateTime today) {
  final date = l10n.t('you.date_${day.month}', {'n': day.day});
  return day.year == today.year ? date : '$date\u00a0${day.year}';
}

String _two(int value) => value.toString().padLeft(2, '0');

String _capital(String word) =>
    word.isEmpty ? word : word[0].toUpperCase() + word.substring(1);
