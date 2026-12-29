// Putting chats aside and the rest of what is done to them: by a swipe, from
// the menu of a row and by choosing several. Over the trial server.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/chats/list/archive_page.dart';
import 'package:sakina/src/ui/sections/chats/list/chat_row.dart';
import 'package:sakina/src/ui/sections/chats/list/swipe_row.dart';

import 'package:sakina/src/ui/icons.dart';
import '../bench.dart';
import '../fakes.dart' show builds, words;
import 'support.dart';

final ru = words('ru');

Finder button(String key) => find.byWidgetPredicate(
      (widget) => widget is SakinaIconButton && widget.label == ru.t(key),
    );

/// Words that can be pressed or seen: not those that lie under the rows until
/// a swipe shows them.
Finder said(String key, [Map<String, Object>? vars]) =>
    find.text(ru.t(key, vars ?? const {}), findRichText: true).hitTestable();

double offsetOf(WidgetTester tester, String key) => tester
    .state<SwipeRowState>(
        find.ancestor(of: row(key), matching: find.byType(SwipeRow)))
    .offset;

bool anyNeedsLayout(WidgetTester tester) {
  var needs = false;
  void visit(RenderObject object) {
    if (object.debugNeedsLayout) needs = true;
    object.visitChildren(visit);
  }

  visit(tester.binding.renderViews.first);
  return needs;
}

Future<void> undo(Bench bench) async {
  await bench.tester.tap(said('kit.undo'));
  await bench.wait(const Duration(seconds: 1));
}

/// Opens the menu of a row and presses one of its lines.
Future<void> choose(Bench bench, String chat, String key) async {
  await bench.tester.longPress(row(chat));
  await bench.wait(const Duration(seconds: 1));
  await bench.tester.tap(said(key));
  await bench.wait(const Duration(seconds: 1));
}

void main() {
  group('a swipe', () {
    testWidgets('past a third puts the chat aside, and it can be taken back',
        (tester) async {
      final bench = await Bench.open(tester);
      expect(aside(bench, 'brigada'), isFalse);

      await tester.drag(row('brigada'), const Offset(-200, 0));
      await bench.wait(const Duration(seconds: 1));
      expect(aside(bench, 'brigada'), isTrue);
      expect(row('brigada'), findsNothing);
      expect(said('conversations.archived'), findsOneWidget);
      // Swiping never opens the chat.
      expect(find.byType(ConversationPage), findsNothing);

      await undo(bench);
      expect(aside(bench, 'brigada'), isFalse);
      expect(row('brigada'), findsOneWidget);
      await bench.close();
    });

    testWidgets('shows what lies behind up to the edge of a wide screen',
        (tester) async {
      final bench = await Bench.open(tester, size: const Size(834, 1112));
      final finger = await tester.startGesture(tester.getCenter(row('brigada')));
      await finger.moveBy(const Offset(-30, 0));
      await finger.moveBy(const Offset(-60, 0));
      await tester.pump();
      final swiped = find.ancestor(of: row('brigada'), matching: find.byType(SwipeRow));
      // The row itself stands in the column of the page.
      expect(tester.getSize(swiped).width, lessThan(834));
      final sign = find.descendant(of: swiped, matching: find.byIcon(SakinaIcons.archive));
      expect(tester.getRect(sign).center.dx, greaterThan(834 - SwipeRow.behind));
      final wide = <Rect>[];
      expect(
        tester.renderObject(find.descendant(
            of: swiped, matching: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_Behind'))),
        paints
          ..everything((method, arguments) {
            if (method == #drawRect) wide.add(arguments.first as Rect);
            return true;
          }),
      );
      expect(wide.first.width, 834);
      await finger.up();
      await bench.wait(const Duration(seconds: 1));
      await bench.close();
    });

    testWidgets('that is short comes home, and one the phone takes away does '
        'nothing', (tester) async {
      final bench = await Bench.open(tester);

      await tester.drag(row('brigada'), const Offset(-100, 0));
      await bench.wait(const Duration(seconds: 1));
      expect(offsetOf(tester, 'brigada'), 0);
      expect(aside(bench, 'brigada'), isFalse);

      final finger = await tester.startGesture(tester.getCenter(row('brigada')));
      await finger.moveBy(const Offset(-30, 0));
      await finger.moveBy(const Offset(-200, 0));
      await tester.pump();
      expect(offsetOf(tester, 'brigada'), lessThan(-125));
      await finger.cancel();
      await bench.wait(const Duration(seconds: 1));
      expect(offsetOf(tester, 'brigada'), 0);
      expect(aside(bench, 'brigada'), isFalse);
      expect(find.byType(ConversationPage), findsNothing);
      await bench.close();
    });

    testWidgets('only paints: nothing is built or laid out on its way',
        (tester) async {
      final bench = await Bench.open(tester);
      final finger = await tester.startGesture(tester.getCenter(row('brigada')));
      await finger.moveBy(const Offset(-30, 0));
      await tester.pump();

      final built = await builds(() async {
        for (var i = 0; i < 6; i += 1) {
          await finger.moveBy(const Offset(-30, 0));
          expect(anyNeedsLayout(tester), isFalse, reason: 'move $i');
          await tester.pump(const Duration(milliseconds: 16));
        }
      });
      expect(offsetOf(tester, 'brigada'), lessThan(-125));
      expect(built[ListChatRow], isNull);
      expect(built[ChatRowBody], isNull);
      expect(built[SwipeRow], isNull);

      await finger.cancel();
      await bench.wait(const Duration(seconds: 1));
      await bench.close();
    });
  });

  group('the menu of a row', () {
    testWidgets('has its lines in their order', (tester) async {
      final bench = await Bench.open(tester);
      await tester.longPress(row('brigada'));
      await bench.wait(const Duration(seconds: 1));

      final tops = [
        for (final key in [
          'conversations.pin',
          'conversations.mute',
          'conversations.mark_read',
          'conversations.to_archive',
          'conversations.pick_more',
          'conversations.leave_group',
        ])
          tester.getTopLeft(said(key)).dy,
      ];
      expect(tops, [...tops]..sort());
      await bench.close();
    });

    testWidgets('puts aside as the swipe does, and can be undone',
        (tester) async {
      final bench = await Bench.open(tester);
      await choose(bench, 'brigada', 'conversations.to_archive');
      expect(aside(bench, 'brigada'), isTrue);
      expect(said('conversations.archived'), findsOneWidget);
      await undo(bench);
      expect(aside(bench, 'brigada'), isFalse);
      await bench.close();
    });

    testWidgets('pins, mutes and marks read', (tester) async {
      final bench = await Bench.open(tester);
      bool muted() => bench.scope.repository.chats
          .firstWhere((chat) => chat.id == chatId('brigada'))
          .muted;
      await choose(bench, 'brigada', 'conversations.pin');
      expect(
        tester.getTopLeft(row('brigada')).dy,
        lessThan(tester.getTopLeft(row('ocha')).dy),
      );
      await choose(bench, 'brigada', 'conversations.mute');
      expect(muted(), isTrue);
      await choose(bench, 'brigada', 'conversations.mark_read');
      expect(tester.widget<ListChatRow>(row('brigada')).data.unread, 0);
      await bench.close();
    });
  });

  group('choosing several', () {
    testWidgets('puts both aside at once, and both come back', (tester) async {
      final bench = await Bench.open(tester);
      await choose(bench, 'brigada', 'conversations.pick_more');
      expect(said('conversations.picked', {'n': 1}), findsOneWidget);
      expect(
        find.byType(SakinaFab).hitTestable(),
        findsNothing,
        reason: 'the round button is off while chats are chosen',
      );
      await tester.tap(row('ocha'));
      await bench.wait(const Duration(milliseconds: 500));
      expect(said('conversations.picked', {'n': 2}), findsOneWidget);
      expect(find.byType(ConversationPage), findsNothing);

      // No swipe while chats are chosen.
      await tester.drag(row('zarina'), const Offset(-200, 0));
      await bench.wait(const Duration(seconds: 1));
      expect(aside(bench, 'zarina'), isFalse);

      await tester.tap(button('conversations.to_archive'));
      await bench.wait(const Duration(seconds: 1));
      expect(aside(bench, 'brigada'), isTrue);
      expect(aside(bench, 'ocha'), isTrue);
      expect(said('kit.tab.chats'), findsWidgets);
      await undo(bench);
      expect(aside(bench, 'brigada'), isFalse);
      expect(aside(bench, 'ocha'), isFalse);
      await bench.close();
    });

    testWidgets('marks read what was chosen', (tester) async {
      final bench = await Bench.open(tester);
      await choose(bench, 'brigada', 'conversations.pick_more');
      expect(
        button('conversations.mute'),
        findsNothing,
        reason: 'the sound of one chat is in its own menu',
      );
      await tester.tap(button('conversations.mark_read'));
      await bench.wait(const Duration(seconds: 1));
      expect(tester.widget<ListChatRow>(row('brigada')).data.unread, 0);
      await bench.close();
    });

    testWidgets('leaves the arrow of the archive out', (tester) async {
      final bench = await Bench.open(tester, platform: TargetPlatform.iOS);
      await change(bench, 'sinf', archived: true);
      await bench.wait(const Duration(seconds: 1));
      final arrow = find.descendant(
        of: find.ancestor(
          of: said('conversations.archive'),
          matching: find.byType(SakinaPress),
        ),
        matching: find.byIcon(SakinaIcons.onward),
      );
      expect(arrow, findsOneWidget);
      await choose(bench, 'brigada', 'conversations.pick_more');
      expect(arrow, findsNothing);
      await bench.close();
    });

    testWidgets('ends with Back, and the chats stay as they were',
        (tester) async {
      final bench = await Bench.open(tester);
      await choose(bench, 'brigada', 'conversations.pick_more');
      await tester.binding.handlePopRoute();
      await bench.wait(const Duration(seconds: 1));
      expect(said('conversations.picked', {'n': 1}), findsNothing);
      expect(aside(bench, 'brigada'), isFalse);
      expect(find.byType(SakinaFab).hitTestable(), findsOneWidget);
      await bench.close();
    });
  });

  group('the archive', () {
    testWidgets('has the chats put aside, and a swipe brings one back',
        (tester) async {
      final bench = await Bench.open(tester);
      await change(bench, 'sinf', archived: true);
      await change(bench, 'shahlo', archived: true);

      await tester.tap(said('conversations.archive'));
      await bench.wait(const Duration(seconds: 1));
      expect(find.byType(ArchivePage), findsOneWidget);
      expect(row('sinf'), findsOneWidget);
      expect(said('conversations.archive_foot'), findsOneWidget);

      // Its menu has no pin and no choosing.
      await tester.longPress(row('sinf'));
      await bench.wait(const Duration(seconds: 1));
      expect(said('conversations.from_archive'), findsOneWidget);
      expect(said('conversations.pin'), findsNothing);
      expect(said('conversations.pick_more'), findsNothing);
      await tester.binding.handlePopRoute();
      await bench.wait(const Duration(seconds: 1));

      await tester.drag(row('sinf'), const Offset(-200, 0));
      await bench.wait(const Duration(seconds: 1));
      expect(aside(bench, 'sinf'), isFalse);
      expect(said('conversations.unarchived'), findsOneWidget);

      await choose(bench, 'shahlo', 'conversations.from_archive');
      expect(said('conversations.archive_empty_title'), findsOneWidget);
      expect(said('conversations.archive_empty_body'), findsOneWidget);
      await tester.tap(said('conversations.to_chats'));
      await bench.wait(const Duration(seconds: 1));
      expect(find.byType(ArchivePage), findsNothing);
      await bench.close();
    });
  });

  testWidgets('without a network the list says so and stays in use',
      (tester) async {
    final bench = await Bench.open(tester);
    await bench.offline(true);
    expect(find.textContaining('Нет интернета', findRichText: true),
        findsOneWidget);
    await tester.tap(row('brigada'));
    await bench.wait(const Duration(seconds: 1));
    expect(
      tester.widget<ConversationPage>(find.byType(ConversationPage)).chatId,
      chatId('brigada'),
    );
    await bench.close();
  });
}
