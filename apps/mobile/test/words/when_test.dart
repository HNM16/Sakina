import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/when.dart';

// How a time, a size and a length are written, in three languages: at midnight,
// at the edge of a week and at New Year.

const ru = L10n(Locale('ru'));
const tg = L10n(Locale('tg'));
const en = L10n(Locale('en'));

void main() {
  // A Sunday.
  final now = DateTime(2026, 12, 27, 13, 5);
  String list(DateTime at, {L10n? l10n, DateTime? from}) =>
      listTime(l10n ?? ru, at, now: from ?? now);
  String day(DateTime at, {L10n? l10n, DateTime? from}) =>
      dayLine(l10n ?? ru, at, now: from ?? now);

  test('today is the clock, from the first minute of the day', () {
    expect(list(DateTime(2026, 12, 27, 13, 4)), '13:04');
    expect(list(DateTime(2026, 12, 27)), '00:00');
    expect(list(DateTime(2026, 12, 27, 8, 5), l10n: en), '08:05');
    expect(day(DateTime(2026, 12, 27)), 'Сегодня');
    expect(day(DateTime(2026, 12, 27), l10n: tg), 'Имрӯз');
    expect(day(DateTime(2026, 12, 27), l10n: en), 'Today');
  });

  test('one minute before midnight is yesterday, and says so', () {
    expect(list(DateTime(2026, 12, 26, 23, 59)), 'вчера');
    expect(list(DateTime(2026, 12, 26, 23, 59), l10n: tg), 'дирӯз');
    expect(list(DateTime(2026, 12, 26, 23, 59), l10n: en), 'yesterday');
    expect(day(DateTime(2026, 12, 26, 23, 59)), 'Вчера');
    expect(day(DateTime(2026, 12, 26), l10n: tg), 'Дирӯз');
    expect(day(DateTime(2026, 12, 26), l10n: en), 'Yesterday');
    // Two minutes ago, on the other side of midnight.
    expect(
      list(DateTime(2026, 12, 26, 23, 59), from: DateTime(2026, 12, 27, 0, 1)),
      'вчера',
    );
  });

  test('the name of a day stands for one day and never for two', () {
    expect(list(DateTime(2026, 12, 25)), 'пт');
    expect(list(DateTime(2026, 12, 21, 23)), 'пн');
    expect(list(DateTime(2026, 12, 21), l10n: tg), 'дш');
    expect(list(DateTime(2026, 12, 21), l10n: en), 'Mon');
    expect(day(DateTime(2026, 12, 21)), 'Понедельник');
    // The Sunday before this one.
    expect(list(DateTime(2026, 12, 20, 23, 59)), '20.12');
    expect(day(DateTime(2026, 12, 20, 23, 59)), '20\u00a0декабря');
    // On a Monday the days of the week before still have their names.
    final monday = DateTime(2026, 12, 28, 0, 1);
    expect(list(DateTime(2026, 12, 27), from: monday), 'вчера');
    expect(list(DateTime(2026, 12, 22), from: monday), 'вт');
    expect(list(DateTime(2026, 12, 21), from: monday), '21.12');
  });

  test('a day of another year has the year, and yesterday has not', () {
    final first = DateTime(2027, 1, 1, 0, 1);
    expect(list(DateTime(2026, 12, 31, 23, 59), from: first), 'вчера');
    expect(list(DateTime(2026, 12, 30), from: first), 'ср');
    expect(list(DateTime(2026, 12, 25), from: first), '25.12.2026');
    expect(
        day(DateTime(2026, 12, 25), from: first), '25\u00a0декабря\u00a02026');
    expect(
      day(DateTime(2026, 12, 25), l10n: tg, from: first),
      '25\u00a0декабр\u00a02026',
    );
    expect(day(DateTime(2027, 1, 1), from: first), 'Сегодня');
  });

  test('a day with an hour more or less is one day', () {
    // Counted in days of the calendar: 23 and 25 hours are both one day.
    expect(
      list(DateTime(2026, 3, 28, 0, 30), from: DateTime(2026, 3, 29, 23, 30)),
      'вчера',
    );
    expect(
      list(DateTime(2026, 10, 24, 23, 30), from: DateTime(2026, 10, 25, 0, 10)),
      'вчера',
    );
  });

  test('what the server says in its own time is told in the time here', () {
    final here = DateTime(2026, 12, 27, 8, 5);
    expect(list(here.toUtc()), '08:05');
    expect(dayAndClock(ru, here.toUtc(), now: now), 'Сегодня, 08:05');
    expect(
      dayAndClock(ru, DateTime(2026, 12, 26, 19, 20), now: now),
      'Вчера, 19:20',
    );
  });

  test('a length is minutes and seconds, and hours when there are any', () {
    expect(lengthWords(0), '0:00');
    expect(lengthWords(-5), '0:00');
    expect(lengthWords(999), '0:00');
    expect(lengthWords(7900), '0:07');
    expect(lengthWords(59999), '0:59');
    expect(lengthWords(60000), '1:00');
    expect(lengthWords(725000), '12:05');
    expect(lengthWords(3723000), '1:02:03');
  });

  test('a size is never nothing where there is something', () {
    expect(sizeWords(ru, 0), '0\u00a0Б');
    expect(sizeWords(ru, 1), '1\u00a0КБ');
    expect(sizeWords(ru, 640 * 1024), '640\u00a0КБ');
    expect(sizeWords(ru, (3.1 * 1024 * 1024).round()), '3,1\u00a0МБ');
    expect(sizeWords(en, (3.1 * 1024 * 1024).round()), '3.1\u00a0MB');
  });

  test('a day in a sentence has its year when that is not this one', () {
    final year = DateTime.now().year;
    expect(dateWords(ru, DateTime(year, 12, 12)), '12\u00a0декабря');
    expect(dateWords(ru, DateTime(year - 1, 12, 12)),
        '12\u00a0декабря\u00a0${year - 1}');
  });
}
