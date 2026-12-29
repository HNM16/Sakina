import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/profile/settings/data_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/parts.dart';
import 'package:sakina/src/when.dart';
import 'package:sakina/src/l10n.dart';

import '../bench.dart';
import 'support.dart';

const _mb = megabyte;

DateTime _day(int ago) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - ago);
}

String _name(DateTime day) => day.toIso8601String().substring(0, 10);

/// Counts [bytes] of photos, videos, voice, files and words as used today, on
/// a mobile network.
Future<void> _use(Bench bench, List<int> bytes) async {
  bench.network.heard('mobile');
  final use = bench.scope.use;
  use.count(LoadSort.photos, bytes[0]);
  use.count(LoadSort.videos, bytes[1]);
  use.count(LoadSort.voice, bytes[2]);
  use.count(LoadSort.files, bytes[3]);
  use.countWords(bytes[4]);
  await bench.done(use.write());
  bench.network.heard('wifi');
}

/// Starts a bundle ten days ago, so that the period is the same on every day of
/// the month.
Future<void> _bundle(Bench bench) async {
  await bench.done(bench.scope.settings.setBundleStart(_day(10)));
  await bench.wait(const Duration(milliseconds: 300));
}

Future<void> _earlier(Bench bench, int ago, Map<String, int> bytes) =>
    bench.done(bench.scope.repository.store.addUse(_name(_day(ago)), bytes));

/// The words of the bill, the number beside each.
List<String> _bill(WidgetTester tester, String language) => [
      for (final key in ['you.photos', 'kit.video', 'you.voice', 'you.files', 'you.data.text'])
        tester
            .widgetList<Text>(find.descendant(
              of: find.ancestor(of: find.text(words(language, key)), matching: find.byType(MergeSemantics)).first,
              matching: find.byType(Text),
            ))
            .last
            .data!,
    ];

int _megabytes(String size) => size.startsWith('меньше') ? 0 : int.parse(size.split('\u00a0').first);

String _sum(WidgetTester tester) => tester
    .widgetList<RichText>(find.byType(RichText))
    .map((text) => text.text.toPlainText())
    .firstWhere((text) => text.contains('МБ'));

Matrix4 _toRoot(SemanticsNode node) {
  final whole = Matrix4.identity();
  for (SemanticsNode? at = node; at != null; at = at.parent) {
    if (at.transform case final own?) {
      final before = whole.clone();
      whole
        ..setFrom(own)
        ..multiply(before);
    }
  }
  return whole;
}

void main() {
  testWidgets('a screen reader reads it from the top down', (tester) async {
    final hears = tester.ensureSemantics();
    final bench = await Bench.open(tester, size: const Size(360, 1600));
    await _bundle(bench);
    await bench.show(DataPage(scope: bench.scope));
    var last = double.negativeInfinity;
    final read = <String>[];
    for (final node in tester.semantics.simulatedAccessibilityTraversal()) {
      final label = node.label;
      if (label.isEmpty) continue;
      final box = MatrixUtils.transformRect(
          node.parent == null ? Matrix4.identity() : _toRoot(node), node.rect);
      read.add(label);
      if (label == words('ru', 'kit.back')) continue;
      expect(box.top, greaterThanOrEqualTo(last - 1), reason: read.join(' > '));
      last = box.top;
    }
    // The words under the rows come after them.
    int when(String key) => read.indexWhere((said) => said.contains(words('ru', key)));
    expect(when('you.bundle'), isNonNegative);
    expect(when('you.limit.foot'), greaterThan(when('you.bundle')), reason: read.join(' > '));
    hears.dispose();
    await bench.close();
  });

  test('the rows add up to the sum, whatever the bytes', () {
    var seed = 7;
    int next() => seed = (seed * 1103515245 + 12345) & 0x3fffffff;
    for (var i = 0; i < 2000; i++) {
      final bytes = [for (var j = 0; j < 5; j++) next() % (i.isEven ? 40 * _mb : _mb)];
      final parts = wholeMegabytes(bytes);
      final total = bytes.fold(0, (a, b) => a + b);
      expect(parts.fold(0, (a, b) => a + b), total ~/ _mb, reason: '$bytes');
      for (var j = 0; j < 5; j++) {
        expect((parts[j] - bytes[j] / _mb).abs(), lessThan(1), reason: '$bytes');
      }
    }
    expect(wholeMegabytes([0, 0, 0, 0, 0]), [0, 0, 0, 0, 0]);
  });

  test('the day the limit runs out is counted from the day the counting began', () {
    final base = DateTime(2026, 12, 1);
    final until = DateTime(2027, 1, 1);
    DateTime? out(int total, DateTime today, {DateTime? from}) => dayItRunsOut(
          total: total * _mb,
          limit: 200 * _mb,
          base: from ?? base,
          today: today,
          until: until,
        );
    // 100 МБ in ten days: 200 МБ at the end of the twentieth.
    expect(out(100, DateTime(2026, 12, 10)), DateTime(2026, 12, 20));
    expect(out(30, DateTime(2026, 12, 10)), isNull);
    // The app came to this phone on the 21st.
    expect(out(100, DateTime(2026, 12, 25), from: DateTime(2026, 12, 21)), DateTime(2026, 12, 30));
    expect(out(0, DateTime(2026, 12, 10)), isNull);
  });

  testWidgets('the sum and its bill say what was counted, and nothing else', (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    await _bundle(bench);
    await _use(bench, [11 * _mb + _mb ~/ 2, 8 * _mb + _mb ~/ 3, 9 * _mb + _mb ~/ 3, 6 * _mb, 300 * 1024]);
    await bench.done(bench.scope.settings.setMonthLimit(200 * _mb));
    await bench.show(DataPage(scope: bench.scope));

    final total = bench.scope.use.total;
    final rows = _bill(tester, 'ru');
    expect(_sum(tester), startsWith('${total ~/ _mb}\u00a0МБ из'));
    expect(rows.map(_megabytes).fold(0, (a, b) => a + b), total ~/ _mb, reason: '$rows');
    expect(rows.last, words('ru', 'you.data.text_size'));
    // What it would have cost is not known truly, so no row of the choice has a number.
    for (final row in tester.widgetList<SakinaRadioRow<AutoLoad>>(find.bySubtype<SakinaRadioRow<AutoLoad>>())) {
      expect(row.meta, isNull);
      expect(row.sub, isNull);
    }
    // One day of use is too little for a forecast.
    final l10n = const L10n(Locale('ru'));
    final until = dayWords(l10n, bench.scope.use.until);
    expect(find.text(words('ru', 'you.data.enough', {'date': until})), findsNothing);
    expect(find.textContaining('Если тратить'), findsNothing);
    await bench.close();
  });

  testWidgets('from three days of use it says whether the limit lasts', (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    await _bundle(bench);
    await bench.done(bench.scope.settings.setMonthLimit(200 * _mb));
    await _earlier(bench, 2, {'photos': 2 * _mb});
    await _earlier(bench, 1, {'voice': 2 * _mb});
    await _use(bench, [2 * _mb, 0, 0, 0, 0]);
    await bench.show(DataPage(scope: bench.scope));
    final l10n = const L10n(Locale('ru'));
    final until = dayWords(l10n, bench.scope.use.until);
    expect(find.text(words('ru', 'you.data.enough', {'date': until})), findsOneWidget);

    // A heavy stretch: what it has come to will not last.
    await _earlier(bench, 1, {'videos': 90 * _mb});
    await bench.show(DataPage(scope: bench.scope));
    final use = bench.scope.use;
    final out = dayItRunsOut(
      total: use.total,
      limit: 200 * _mb,
      base: _day(2),
      today: DateTime.now(),
      until: use.until,
    )!;
    expect(find.text(words('ru', 'you.data.runs_out', {'date': dayWords(l10n, out)})), findsOneWidget);
    await bench.close();
  });

  testWidgets('with a tenth left nothing loads by itself, unless one chooses again', (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    await _bundle(bench);
    await bench.done(bench.scope.settings.setMonthLimit(200 * _mb));
    await _use(bench, [181 * _mb, 0, 0, 0, 0]);
    await bench.show(DataPage(scope: bench.scope));
    final l10n = const L10n(Locale('ru'));
    final until = dayWords(l10n, bench.scope.use.until);
    // Nothing on the phone to take a size from: no number of photos.
    expect(find.text(words('ru', 'you.data.left_only', {'date': until, 'left': 19})), findsOneWidget);
    expect(find.text(words('ru', 'you.auto.foot_near', {'date': until})), findsOneWidget);
    expect(checkedOf(tester, words('ru', 'you.auto.none')), isTrue);
    expect(bench.scope.use.autoLoad, AutoLoad.nothing);
    expect(find.textContaining(RegExp(r'\b20\d\d\b')), findsNothing,
        reason: 'a year beside a day this near is only in the way');

    await tester.tap(find.text(words('ru', 'you.auto.photos')));
    await bench.wait(const Duration(milliseconds: 300));
    expect(checkedOf(tester, words('ru', 'you.auto.photos')), isTrue);
    expect(bench.scope.use.autoLoad, AutoLoad.voicesAndPhotos);
    expect(find.text(words('ru', 'you.auto.foot_near', {'date': until})), findsNothing);
    // The choice itself stays as it was, and comes back with the next period.
    expect(bench.scope.settings.autoLoad, AutoLoad.voices);
    await bench.close();
  });

  testWidgets('what is left is told in photos and voices of the size of those here', (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    await seedFiles(bench, {
      'a_image_1': (LoadSort.photos, 200 * 1024),
      'a_image_2': (LoadSort.photos, 400 * 1024),
      'a_file_1': (LoadSort.voice, 100 * 1024),
    });
    await _bundle(bench);
    await bench.done(bench.scope.settings.setMonthLimit(200 * _mb));
    await _use(bench, [181 * _mb, 0, 0, 0, 0]);
    await bench.show(DataPage(scope: bench.scope));
    final until = dayWords(const L10n(Locale('ru')), bench.scope.use.until);
    final left = 200 * _mb - bench.scope.use.total;
    int fit(int mean) => (left / mean / 10).floor() * 10;
    expect(
      find.text(words('ru', 'you.data.left', {
        'date': until,
        'left': 19,
        'photos': fit(300 * 1024),
        'voices': fit(100 * 1024),
      })),
      findsOneWidget,
    );
    await bench.close();
  });

  testWidgets('a used up limit and no limit are said as they are', (tester) async {
    final bench = await Bench.open(tester, language: 'tg', size: const Size(320, 640), text: 1.5);
    await _bundle(bench);
    await bench.done(bench.scope.settings.setMonthLimit(100 * _mb));
    await _use(bench, [101 * _mb, 0, 0, 0, 0]);
    await bench.show(DataPage(scope: bench.scope));
    final until = dayWords(const L10n(Locale('tg')), bench.scope.use.until);
    expect(find.text(words('tg', 'you.data.over', {'date': until})), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await bench.wait(const Duration(seconds: 1));
    expect(find.text(words('tg', 'you.auto.foot_over', {'date': until})), findsOneWidget);

    await bench.done(bench.scope.settings.setMonthLimit(null));
    await bench.wait(const Duration(seconds: 1));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 900));
    await bench.wait(const Duration(seconds: 1));
    expect(find.text(words('tg', 'you.data.no_limit')), findsOneWidget);
    expect(_sum(tester), isNot(contains(words('tg', 'you.of', {'limit': ''}).trim())));
    await bench.close();
  });

  testWidgets('the limit and the day of the bundle are chosen on a sheet', (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    await bench.show(DataPage(scope: bench.scope));
    final l10n = const L10n(Locale('ru'));

    await press(bench, words('ru', 'you.limit'));
    expect(find.text(words('ru', 'you.limit.sheet_foot')), findsOneWidget);
    await press(bench, '500\u00a0МБ');
    expect(bench.scope.settings.monthLimit, 500 * _mb);
    expect(find.text(words('ru', 'you.limit.sheet_foot')), findsNothing);

    await press(bench, words('ru', 'you.bundle'));
    await press(bench, 'Вчера');
    expect(bench.scope.settings.bundleStart, _day(1));
    expect(find.text(dayWords(l10n, _day(1))), findsOneWidget);

    // A list this long is as wide as the phone, and begins with today.
    await press(bench, words('ru', 'you.bundle'));
    expect(find.text(words('ru', 'you.bundle.unset')), findsNothing);
    expect(tester.widget<SakinaRadioRow<String>>(find.bySubtype<SakinaRadioRow<String>>().first).title,
        'Сегодня');
    await bench.close();
  });
}
