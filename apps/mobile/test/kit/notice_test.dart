import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/ui/glass.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/notice.dart';
import 'package:sakina/src/ui/page.dart';

import '../fakes.dart' as repairs;
import 'support.dart';

// What the app says by the way: at the foot of a page for a while, and under
// its header for as long as it is so.

void _nothing() {}

Widget _page({Widget? foot, Widget? floating, String title = 'Чаты'}) =>
    SakinaPage(
      title: SakinaTitle(title),
      slivers: const [SliverToBoxAdapter(child: SizedBox(height: 2000))],
      foot: foot,
      floating: floating,
    );

BuildContext _here(WidgetTester tester) =>
    tester.element(find.byType(CustomScrollView).last);

/// The plate the words stand on.
Rect _plate(WidgetTester tester, String words) => tester.getRect(
      find
          .ancestor(of: find.text(words), matching: find.byType(DecoratedBox))
          .first,
    );

Future<void> _in(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(SakinaMotion.snackIn);
}

class _Line extends repairs.FakeRepository {
  LineState now = LineState.fine;
  DateTime? since;

  @override
  LineState get line => now;
  @override
  DateTime? get updatedAt => since;

  void say(LineState line, [DateTime? at]) {
    now = line;
    since = at;
    notifyListeners();
  }
}

void main() {
  setUpAll(loadFonts);

  for (final platform in [android, iPhone]) {
    final aside = platform == iPhone ? 16.0 : 12.0;

    testWidgets('a notice stands 12 over the foot, ${platform.name}',
        (tester) async {
      phone(tester, 375, bottom: 24);
      await tester.pumpWidget(app(_page(), platform: platform));
      showSakinaSnack(_here(tester), 'Чат удалён');
      await _in(tester);
      final bare = _plate(tester, 'Чат удалён');
      expect(bare.bottom, 780 - 24 - 12);
      expect(bare.left, aside);
      expect(bare.right, 375 - aside);
      expect(bare.height, greaterThanOrEqualTo(48));
      await tester.pump(SakinaMotion.notice);
      await tester.pumpAndSettle();
      expect(find.text('Чат удалён'), findsNothing);

      await tester.pumpWidget(app(
        _page(foot: const SizedBox(height: 90)),
        platform: platform,
      ));
      showSakinaSnack(_here(tester), 'Чат удалён');
      await _in(tester);
      expect(_plate(tester, 'Чат удалён').bottom, 780 - 90 - 12);
      keyboard(tester, 300);
      await tester.pump();
      await tester.pump();
      expect(_plate(tester, 'Чат удалён').bottom, 780 - 300 - 90 - 12);
      await tester.pump(SakinaMotion.notice);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('there is one at a time', (tester) async {
    phone(tester, 375);
    await tester.pumpWidget(app(_page()));
    showSakinaSnack(_here(tester), 'Первое');
    await _in(tester);
    showSakinaSnack(_here(tester), 'Второе');
    await _in(tester);
    expect(find.text('Первое'), findsNothing);
    expect(find.text('Второе'), findsOneWidget);
    // The second has all of its time, whatever the first had left.
    await tester.pump(SakinaMotion.notice - const Duration(milliseconds: 500));
    expect(find.text('Второе'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Второе'), findsNothing);
  });

  testWidgets('what it offers is done once, and it goes', (tester) async {
    phone(tester, 320);
    await tester.pumpWidget(app(_page(), language: 'tg', text: 1.5));
    var undone = 0;
    showSakinaSnack(
      _here(tester),
      'Сӯҳбат нест шуд',
      action: 'Бекор кардан',
      onAction: () => undone += 1,
    );
    await _in(tester);
    final action = find.widgetWithText(SakinaPress, 'Бекор кардан');
    expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(find.text('Сӯҳбат нест шуд'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('it waits while a finger is on it', (tester) async {
    phone(tester, 375);
    await tester.pumpWidget(app(_page()));
    showSakinaSnack(_here(tester), 'Чат удалён');
    await _in(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Чат удалён')),
    );
    await tester.pump(SakinaMotion.notice * 2);
    expect(find.text('Чат удалён'), findsOneWidget);
    await finger.up();
    await tester.pump(SakinaMotion.notice);
    await tester.pumpAndSettle();
    expect(find.text('Чат удалён'), findsNothing);
  });

  testWidgets('it is there twice as long for somebody who hears the screen',
      (tester) async {
    phone(tester, 375);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final meaning = tester.ensureSemantics();
    await tester.pumpWidget(app(_page()));
    showSakinaSnack(_here(tester), 'Чат удалён');
    await _in(tester);
    expect(
      tester.getSemantics(find.text('Чат удалён')),
      isSemantics(label: 'Чат удалён', isLiveRegion: true),
    );
    await tester.pump(SakinaMotion.notice);
    await tester.pumpAndSettle();
    await tester.pump(SakinaMotion.notice ~/ 2);
    await tester.pumpAndSettle();
    expect(find.text('Чат удалён'), findsOneWidget);
    await tester.pump(SakinaMotion.notice ~/ 2);
    await tester.pumpAndSettle();
    expect(find.text('Чат удалён'), findsNothing);
    meaning.dispose();
  });

  for (final platform in [android, iPhone]) {
    testWidgets(
        'what a page says as it closes is said over the one below, '
        '${platform.name}', (tester) async {
      phone(tester, 375);
      await tester.pumpWidget(app(
        _page(foot: const SizedBox(key: ValueKey('foot'), height: 80)),
        platform: platform,
      ));
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(SakinaPageRoute<void>(builder: (_) => _page(title: 'Оча')))
          .ignore();
      await tester.pumpAndSettle();
      final leaving = _here(tester);
      Navigator.pop(leaving);
      showSakinaSnack(leaving, 'Чат удалён');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Чат удалён'), findsNothing,
          reason: 'it waits for the page it will stand on');
      await tester.pump(const Duration(seconds: 1));
      await _in(tester);
      expect(find.text('Оча'), findsNothing);
      expect(find.text('Чат удалён'), findsOneWidget);
      // Over what that page has at its foot, not in front of it.
      expect(
        _plate(tester, 'Чат удалён').bottom,
        lessThanOrEqualTo(
            tester.getTopLeft(find.byKey(const ValueKey('foot'))).dy),
      );
      await tester.pump(SakinaMotion.notice);
      await tester.pumpAndSettle();
    });
  }

  testWidgets('the round button goes up from under it and comes back',
      (tester) async {
    phone(tester, 375);
    await tester.pumpWidget(app(_page(
      floating: const SakinaFab(
        icon: Icons.add,
        label: 'Новый чат',
        onPressed: _nothing,
      ),
    )));
    final button = find.byType(SakinaFab);
    final before = tester.getRect(button);
    expect(before.size, const Size(56, 56));
    expect(before.right, 375 - 16);
    expect(before.bottom, 780 - 16);
    showSakinaSnack(_here(tester), 'Чат удалён');
    await _in(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(
      tester.getRect(button).bottom,
      lessThanOrEqualTo(_plate(tester, 'Чат удалён').top),
    );
    await tester.pump(SakinaMotion.notice);
    await tester.pumpAndSettle();
    expect(tester.getRect(button), before);
  });

  testWidgets('no round button on an iPhone', (tester) async {
    phone(tester, 375);
    await tester.pumpWidget(app(
      _page(
        floating: const SakinaFab(
          icon: Icons.add,
          label: 'Новый чат',
          onPressed: _nothing,
        ),
      ),
      platform: iPhone,
    ));
    expect(find.byIcon(Icons.add), findsNothing);
  });

  group('the line about the connection', () {
    test('says since when, and the day when that is not today', () {
      final now = DateTime(2026, 12, 27, 13, 5);
      String say(DateTime? since, {bool internet = false, String in_ = 'ru'}) =>
          ConnectionBanner.sentence(
            words(in_),
            internet: internet,
            since: since,
            now: now,
          ).replaceAll('\u00a0', ' ');

      expect(say(null), 'Нет интернета');
      expect(say(null, internet: true), 'Наш сервер не отвечает');
      final today = DateTime(2026, 12, 27, 12, 58);
      expect(say(today), 'Нет интернета. Обновлено в 12:58');
      expect(
        say(today, internet: true),
        'Наш сервер не отвечает. Обновлено в 12:58',
      );
      final yesterday = DateTime(2026, 12, 26, 9, 5);
      expect(say(yesterday), 'Нет интернета. Обновлено: вчера, 09:05');
      expect(
        say(yesterday, in_: 'tg'),
        'Интернет нест. Навсозии охирин: дирӯз, 09:05',
      );
      expect(
          say(yesterday, in_: 'en'), 'No internet. Updated: yesterday, 09:05');
    });

    testWidgets('never breaks the hour in two, at 320 and in large letters',
        (tester) async {
      final since = DateTime.now().copyWith(hour: 12, minute: 58);
      for (final platform in [android, iPhone]) {
        for (final language in ['ru', 'tg', 'en']) {
          for (final line in [LineState.noInternet, LineState.noServer]) {
            for (final text in [1.0, 1.5]) {
              phone(tester, 320);
              await tester.pumpWidget(app(
                SakinaPage(
                  title: const SakinaTitle('Чаты'),
                  banner: ConnectionBanner(repository: _Line()..say(line, since)),
                  slivers: const [],
                ),
                platform: platform,
                language: language,
                text: text,
              ));
              final said = renders<RenderParagraph>(tester)
                  .singleWhere((words) => words.text.toPlainText().contains('12:58'));
              final all = said.text.toPlainText();
              final at = all.indexOf('12:58');
              expect(
                said.getBoxesForSelection(
                    TextSelection(baseOffset: at, extentOffset: at + 5)),
                hasLength(1),
                reason: '$all, ${platform.name}, $text',
              );
            }
          }
        }
      }
    });

    testWidgets('is as high as drawn, with one line and with two', (tester) async {
      phone(tester, 375);
      const one = 'Нет интернета';
      const two = 'Нет интернета. Показаны сообщения, которые уже есть на этом телефоне';
      // On an iPhone the capsule in it is 40 and 60, 4 under what is above it and
      // 8 over what is below.
      for (final (platform, words, high) in [
        (TargetPlatform.android, one, 40.0),
        (TargetPlatform.android, two, 56.0),
        (TargetPlatform.iOS, one, 52.0),
        (TargetPlatform.iOS, two, 72.0),
      ]) {
        {
          await tester.pumpWidget(app(
            SakinaPage(
              title: const SakinaTitle('Чаты'),
              banner: SakinaBanner(text: words),
              slivers: const [SliverToBoxAdapter(child: Text('первый'))],
            ),
            platform: platform,
          ));
          expect(tester.getSize(find.byType(SakinaBanner)).height, high,
              reason: '${platform.name}, $words');
          if (platform != TargetPlatform.iOS) continue;
          expect(
            tester
                .getSize(find.descendant(
                    of: find.byType(SakinaBanner), matching: find.byType(SakinaGlass)))
                .height,
            high - 12,
          );
        }
      }
    });

    testWidgets('is there only while something is wrong', (tester) async {
      phone(tester, 375);
      final repository = _Line();
      await tester.pumpWidget(app(
        SakinaPage(
          title: const SakinaTitle('Чаты'),
          banner: ConnectionBanner(repository: repository),
          slivers: const [SliverToBoxAdapter(child: Text('первый'))],
        ),
      ));
      final top = tester.getTopLeft(find.text('первый')).dy;
      expect(find.byType(SakinaBanner), findsNothing);
      repository.say(LineState.noServer);
      await tester.pump();
      expect(find.text('Наш сервер не отвечает'), findsOneWidget);
      expect(tester.getSize(find.byType(SakinaBanner)).height, 40);
      expect(tester.getSize(find.byType(SakinaBanner)).width, 375);
      // Nothing of the page lies under it.
      expect(tester.getTopLeft(find.text('первый')).dy, top + 40);
      repository.say(LineState.fine);
      await tester.pump();
      expect(find.byType(SakinaBanner), findsNothing);
      expect(tester.getTopLeft(find.text('первый')).dy, top);
    });
  });
}
