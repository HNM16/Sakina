import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/menu.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/row.dart';

import 'support.dart';

// A menu on an iPhone grows beside what was pressed; on Android it is a sheet,
// or a small one under its button.

void _nothing() {}

/// A page with a button at its right corner, and messages of both sides.
class _Page extends StatelessWidget {
  const _Page({required this.done, this.items});

  final ValueChanged<String> done;
  final List<SakinaMenuItem>? items;

  List<SakinaMenuItem> get _items =>
      items ??
      [
        SakinaMenuItem(
          icon: SakinaIcons.reply,
          label: 'Ответить',
          onTap: () => done('reply'),
        ),
        SakinaMenuItem(
          icon: SakinaIcons.copy,
          label: 'Копировать',
          onTap: () => done('copy'),
        ),
        SakinaMenuItem(
          icon: SakinaIcons.delete,
          label: 'Удалить',
          onTap: () => done('delete'),
          danger: true,
        ),
      ];

  Widget _message(bool mine, String words) => Builder(
        builder: (context) {
          Widget bubble({VoidCallback? onLongPress}) => SakinaBubble(
                mine: mine,
                onLongPress: onLongPress,
                child: Text(words),
              );
          return bubble(
            onLongPress: () => showSakinaMenu(
              context,
              title: 'Сообщение',
              items: _items,
              lifted: (_) => bubble(),
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) => SakinaPage(
        title: const SakinaTitle('Оча'),
        actions: [
          Builder(
            builder: (context) => SakinaIconButton(
              icon: SakinaIcons.more,
              label: 'Ещё',
              onPressed: () => showSakinaMenu(
                context,
                title: 'Чат',
                small: true,
                items: _items,
              ),
            ),
          ),
        ],
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(8),
            sliver: SliverList.list(children: [
              _message(false, 'Нонатро хӯрдӣ?'),
              const SizedBox(height: 300),
              _message(true, 'Ҳа, хӯрдам'),
              const SizedBox(height: 260),
              _message(true, 'Дар поён'),
            ]),
          ),
        ],
      );
}

/// Where the piece with the things to do is drawn.
Rect _menu(WidgetTester tester) => tester.getRect(
      find
          .ancestor(
            of: find.text('Ответить'),
            matching: find.byType(SingleChildScrollView),
          )
          .first,
    );

Rect _bubble(WidgetTester tester, String words, {int at = 0}) =>
    tester.getRect(find
        .ancestor(
          of: find.text(words, skipOffstage: false).at(at),
          matching: find.byType(SakinaPress),
        )
        .first);

void main() {
  setUpAll(loadFonts);

  group('on an iPhone', () {
    Future<List<String>> open(WidgetTester tester) async {
      phone(tester, 375, height: 812, top: 47, bottom: 34);
      final done = <String>[];
      await tester.pumpWidget(app(_Page(done: done.add), platform: iPhone));
      await tester.pump();
      return done;
    }

    testWidgets('it is 250 wide, on the side of the message, 8 under it',
        (tester) async {
      await open(tester);
      for (final (words, mine) in [
        ('Нонатро хӯрдӣ?', false),
        ('Ҳа, хӯрдам', true),
      ]) {
        final message = _bubble(tester, words);
        await tester.longPress(find.text(words));
        await tester.pump();
        await tester.pump(SakinaMotion.menuIn);
        final menu = _menu(tester);
        expect(menu.width, 250);
        expect(menu.top, message.bottom + 8);
        expect(
          mine ? menu.right : menu.left,
          mine ? message.right : message.left,
        );
        // Three rows of 44, 8 before the last, 6 round them.
        expect(menu.height, 44 * 3 + 8 + 6 * 2);
        await tester.tapAt(const Offset(4, 700));
        await tester.pumpAndSettle();
        expect(find.text('Ответить'), findsNothing);
      }
    });

    testWidgets('the message is lifted over the dark and is there once',
        (tester) async {
      await open(tester);
      final before = _bubble(tester, 'Ҳа, хӯрдам');
      await tester.longPress(find.text('Ҳа, хӯрдам'));
      await tester.pump();
      await tester.pump(SakinaMotion.menuIn);
      await tester.pump();
      // The one in the page keeps its place and is not drawn.
      final seen = renders<RenderParagraph>(tester)
          .where((words) => words.text.toPlainText() == 'Ҳа, хӯрдам')
          .toList();
      expect(seen, hasLength(2));
      expect(_bubble(tester, 'Ҳа, хӯрдам', at: 1), before);
      await tester.tap(find.text('Копировать'));
      await tester.pumpAndSettle();
      expect(_bubble(tester, 'Ҳа, хӯрдам'), before);
    });

    testWidgets('near the end of the screen both go up', (tester) async {
      await open(tester);
      final before = _bubble(tester, 'Дар поён');
      await tester.longPress(find.text('Дар поён'));
      await tester.pump();
      await tester.pump(SakinaMotion.menuIn);
      final menu = _menu(tester);
      expect(menu.bottom, lessThanOrEqualTo(812 - 20));
      final lifted = _bubble(tester, 'Дар поён', at: 1);
      expect(lifted.bottom + 8, menu.top);
      expect(lifted.top, lessThan(before.top));
      await tester.tapAt(const Offset(4, 100));
      await tester.pumpAndSettle();
    });

    testWidgets('a screen reader finds it where it stands', (tester) async {
      final meaning = tester.ensureSemantics();
      await open(tester);
      await tester.longPress(find.text('Ҳа, хӯрдам'));
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.text('Ответить'));
      expect(onScreen(node).height, 44);
      expect(onScreen(node).left, _menu(tester).left + 6);
      await tester.tapAt(const Offset(4, 700));
      await tester.pumpAndSettle();
      meaning.dispose();
    });

    testWidgets('what is chosen is done once, after it began to go',
        (tester) async {
      final done = await open(tester);
      await tester.tap(find.byType(SakinaIconButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Удалить'));
      await tester.pumpAndSettle();
      expect(done, ['delete']);
      expect(find.text('Удалить'), findsNothing);
    });

    testWidgets('with less movement it is there at once and does not grow',
        (tester) async {
      lessMovement(tester);
      await open(tester);
      await tester.longPress(find.text('Ҳа, хӯрдам'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      final first = _menu(tester);
      await tester.pumpAndSettle();
      expect(_menu(tester), first);
    });
  });

  group('on Android', () {
    testWidgets('a small one is under its button, 220 to 280 wide',
        (tester) async {
      for (final (text, language) in [(1.0, 'ru'), (1.5, 'tg')]) {
        phone(tester, 375);
        final done = <String>[];
        await tester.pumpWidget(app(
          _Page(done: done.add),
          text: text,
          language: language,
        ));
        final button = tester.getRect(find.byType(SakinaIconButton));
        await tester.tap(find.byType(SakinaIconButton));
        await tester.pumpAndSettle();
        final menu = _menu(tester);
        expect(menu.width, inInclusiveRange(220, 280));
        expect(menu.top, button.bottom);
        expect(menu.right, lessThanOrEqualTo(375 - 8));
        final row = find.widgetWithText(SakinaPress, 'Копировать');
        expect(tester.getSize(row).height, greaterThanOrEqualTo(48));
        await tester.tap(find.text('Копировать'));
        await tester.pumpAndSettle();
        expect(done, ['copy']);
      }
    });

    testWidgets('the one of a message is a sheet with its title',
        (tester) async {
      phone(tester, 375);
      final done = <String>[];
      await tester.pumpWidget(app(_Page(done: done.add)));
      await tester.longPress(find.text('Ҳа, хӯрдам'));
      await tester.pumpAndSettle();
      expect(find.text('Сообщение'), findsOneWidget);
      final rows = find.byType(SakinaRow);
      expect(rows, findsNWidgets(3));
      expect(
        tester.getTopLeft(rows.at(2)).dy - tester.getBottomLeft(rows.at(1)).dy,
        8,
      );
      await tester.tap(find.text('Ответить'));
      await tester.pumpAndSettle();
      expect(done, ['reply']);
    });
  });

  testWidgets('more things than there is room for are scrolled',
      (tester) async {
    for (final platform in [android, iPhone]) {
      phone(tester, 375, height: 500);
      await tester.pumpWidget(app(
        _Page(done: (_) {}, items: [
          for (var i = 0; i < 20; i++)
            SakinaMenuItem(
              icon: SakinaIcons.copy,
              label: i == 0 ? 'Ответить' : 'Сатр $i',
              onTap: _nothing,
            ),
        ]),
        platform: platform,
      ));
      await tester.tap(find.byType(SakinaIconButton));
      await tester.pumpAndSettle();
      expect(_menu(tester).bottom, lessThanOrEqualTo(500));
      await tester.dragUntilVisible(
        find.text('Сатр 19'),
        find.text('Сатр 3'),
        const Offset(0, -60),
      );
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
  });
}
