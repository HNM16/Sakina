/// Where a chat opens, that nothing moves when more of it comes, and what counts
/// as read.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/sections/chats/conversation/message_row.dart';
import 'package:sakina/src/ui/sections/chats/conversation/new_chat.dart';
import 'package:sakina/src/ui/sections/chats/conversation/thread_states.dart';
import 'package:sakina/src/ui/sections/chats/conversation/to_newest.dart';
import 'package:sakina/src/ui/sections/chats/conversation_list.dart';

import 'support.dart';

/// The upper edge of what is under the header.
double _top(WidgetTester tester) => tester.getTopLeft(find.byType(ConversationList)).dy;
double _bottom(WidgetTester tester) => tester.getBottomLeft(find.byType(ConversationList)).dy;

/// The messages that can be seen, by their numbers.
List<int> _seen(WidgetTester tester) => [
      for (final element in find.byType(MessageRow).evaluate())
        if (tester.getRect(find.byWidget(element.widget)) case final at
            when at.bottom > _top(tester) + 1 && at.top < _bottom(tester) - 1)
          (element.widget as MessageRow).facts.message.seq!,
    ]..sort();

ChatSummary _unread(int unread, int last) => chatOf(
      unread: unread,
      lastSeq: last,
      readUpToSeq: last - unread,
    );

void main() {
  setUpAll(loadFonts);

  final line = find.text('Новые сообщения');

  group('a chat opens', () {
    testWidgets('at its newest message, which stands 8 over the end', (tester) async {
      final phone = await Phone.open(tester, messages: talk(60));
      expect(phone.position.pixels, 0);
      expect(_bottom(tester) - tester.getBottomLeft(rowOf(60)).dy, 8);
      expect(line, findsNothing);
      await phone.leave();
    });

    testWidgets('at the line of the new messages, 8 under the header', (tester) async {
      final phone = await Phone.open(tester, chat: _unread(30, 60), messages: talk(60));
      expect(line, findsOneWidget);
      expect(tester.getTopLeft(line).dy - _top(tester), 8);
      // It stands over the first that somebody else wrote.
      expect(tester.widget<MessageRow>(rowOf(31)).facts.unreadLine, isTrue);
      await phone.leave();
    });

    testWidgets('at that line also when a day begins there', (tester) async {
      final phone = await Phone.open(
        tester,
        chat: _unread(30, 60),
        messages: [
          for (final message in talk(60))
            if (message.seq! < 31)
              said('вчера', seq: message.seq, at: message.createdAt.subtract(const Duration(days: 1)))
            else
              message,
        ],
      );
      expect(tester.getTopLeft(line).dy - _top(tester), 8);
      await phone.leave();
    });

    testWidgets('at its end when all the new messages fit', (tester) async {
      final phone = await Phone.open(tester, chat: _unread(1, 21), messages: talk(21));
      expect(line, findsOneWidget);
      expect(_bottom(tester) - tester.getBottomLeft(rowOf(21)).dy, 8);
      await phone.leave();
    });

    testWidgets('at one message, in the middle and in the tone of what was found',
        (tester) async {
      final phone = await Phone.open(tester, messages: talk(200), seq: 90, settle: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final middle = (_top(tester) + _bottom(tester)) / 2;
      expect(tester.getCenter(rowOf(90)).dy, moreOrLessEquals(middle, epsilon: 12));
      expect(tester.widget<MessageRow>(rowOf(90)).facts.found, isTrue);
      await tester.pump(SakinaMotion.found);
      expect(tester.widget<MessageRow>(rowOf(90)).facts.found, isFalse);
      await phone.leave();
    });

    testWidgets('at the first of very many that are new, asking for those round it',
        (tester) async {
      final told = Told(chat: _unread(400, 500), messages: [])
        ..history = HistoryState.loading
        ..round = (at) => talk(100, from: at - 50);
      told.newer.add(talk(50, from: 151));
      final phone = await Phone.open(tester, told: told, settle: false);
      expect(told.opened, [101]);
      told.history = HistoryState.ready;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(line).dy - _top(tester), 8);
      expect(tester.widget<MessageRow>(rowOf(101)).facts.unreadLine, isTrue);
      await phone.leave();
    });

    testWidgets('a short one stands at the field', (tester) async {
      final phone = await Phone.open(tester, messages: talk(3));
      expect(_bottom(tester) - tester.getBottomLeft(rowOf(3)).dy, 8);
      expect(phone.position.maxScrollExtent, 0);
      await phone.leave();
    });

    testWidgets('with the shape of messages until they come, and not at once',
        (tester) async {
      final told = Told(chat: chatOf(lastSeq: 40), messages: talk(1, from: 40))
        ..history = HistoryState.loading
        ..older.add([]);
      final phone = await Phone.open(tester, told: told, settle: false);
      expect(find.byType(ThreadLoading), findsNothing);
      await tester.pump(SakinaMotion.quick);
      await tester.pump();
      expect(find.byType(ThreadLoading), findsOneWidget);
      told.older.clear();
      told.tell(messages: talk(40), history: HistoryState.ready);
      await tester.pumpAndSettle();
      expect(find.byType(ThreadLoading), findsNothing);
      expect(rowOf(40), findsOneWidget);
      await phone.leave();
    });

    testWidgets('and says it when nothing came, over what is here', (tester) async {
      final told = Told(chat: chatOf(lastSeq: 40), messages: talk(1, from: 40))
        ..history = HistoryState.failed
        ..older.add([]);
      final phone = await Phone.open(tester, told: told);
      expect(find.text('Сообщения не загрузились'), findsOneWidget);
      expect(rowOf(40), findsOneWidget);
      await tester.tap(find.text('Повторить'));
      expect(told.historyRetries, 1);
      await phone.leave();
    });

    testWidgets('a new one with who it is', (tester) async {
      final told = Told(chat: chatOf(kind: 'direct', answered: false))
        ..shared = [chatOf(title: 'Бригада')];
      final phone = await Phone.open(tester, told: told);
      expect(find.byType(NewChat), findsOneWidget);
      expect(find.text('Вы ещё не писали друг другу'), findsOneWidget);
      expect(find.text('@nozanin'), findsNWidgets(2));
      expect(find.text('Общая группа: «Бригада»'), findsOneWidget);
      // It is gone with the first message.
      told.tell(messages: [said('салом', from: 'me')]);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(NewChat), findsNothing);
      await phone.leave();
    });
  });

  group('nothing that is looked at moves', () {
    testWidgets('when older messages come', (tester) async {
      final told = Told(messages: talk(40, from: 61));
      told.older.addAll([talk(30), talk(30, from: 31)]);
      final phone = await Phone.open(tester, told: told);
      expect(told.askedForOlder, 0);
      var asked = 0;
      while (phone.position.pixels < phone.position.maxScrollExtent || told.older.isNotEmpty) {
        final gesture = await tester.startGesture(const Offset(180, 300));
        await gesture.moveBy(const Offset(0, 40));
        await gesture.moveBy(const Offset(0, 300));
        await tester.pump();
        // It has moved as the finger has. What that asked for comes now.
        final before = {
          for (final seq in _seen(tester)) seq: tester.getTopLeft(rowOf(seq)).dy,
        };
        await tester.pump();
        await tester.pump();
        expect({for (final seq in before.keys) seq: tester.getTopLeft(rowOf(seq)).dy}, before);
        await gesture.up();
        await tester.pumpAndSettle();
        if (++asked > 40) fail('it never came to the first message');
      }
      expect(told.askedForOlder, 2);
      expect(rowOf(1), findsOneWidget);
      await phone.leave();
    });

    testWidgets('when newer messages come after a window', (tester) async {
      final told = Told(messages: talk(60, from: 101));
      told.newer.addAll([talk(30, from: 161), talk(30, from: 191)]);
      final phone = await Phone.open(tester, told: told, seq: 130);
      for (var tries = 0; tries < 40 && told.newer.isNotEmpty; tries++) {
        final before = {
          for (final seq in _seen(tester)) seq: tester.getTopLeft(rowOf(seq)).dy,
        };
        final pages = told.askedForNewer;
        await tester.drag(find.byType(ConversationList), const Offset(0, -200));
        final moved = {
          for (final seq in before.keys)
            if (rowOf(seq).evaluate().isNotEmpty)
              tester.getTopLeft(rowOf(seq)).dy - before[seq]!,
        };
        await tester.pumpAndSettle();
        final now = {
          for (final seq in before.keys)
            if (rowOf(seq).evaluate().isNotEmpty)
              (tester.getTopLeft(rowOf(seq)).dy - before[seq]!).round(),
        };
        // Whatever came, all of it moved by what the finger moved.
        expect(moved, hasLength(1));
        expect(now, hasLength(1));
        expect(told.askedForNewer - pages, lessThanOrEqualTo(2));
      }
      expect(told.askedForNewer, 2);
      await phone.leave();
    });

    testWidgets('when somebody writes while one reads further up', (tester) async {
      final phone = await Phone.open(tester, messages: talk(60));
      await phone.scroll(600);
      final seen = {for (final seq in _seen(tester)) seq: tester.getTopLeft(rowOf(seq)).dy};
      phone.told.tell(messages: talk(61));
      await tester.pumpAndSettle();
      expect(
        {for (final seq in _seen(tester)) seq: tester.getTopLeft(rowOf(seq)).dy},
        seen,
      );
      await phone.leave();
    });

    testWidgets('and one who comes back finds the place', (tester) async {
      final phone = await Phone.open(tester, messages: talk(60));
      await phone.scroll(500);
      final seen = {for (final seq in _seen(tester)) seq: tester.getTopLeft(rowOf(seq)).dy};
      phone.navigator.push<void>(
        MaterialPageRoute(builder: (_) => const Scaffold(body: Text('поиск'))),
      );
      await tester.pumpAndSettle();
      expect(find.text('поиск'), findsOneWidget);
      // Somebody writes meanwhile.
      phone.told.tell(messages: talk(62));
      await tester.pumpAndSettle();
      phone.navigator.pop();
      await tester.pumpAndSettle();
      expect(
        {for (final seq in _seen(tester)) seq: tester.getTopLeft(rowOf(seq)).dy},
        seen,
      );
      await phone.leave();
    });
  });

  group('read is what was on the screen', () {
    testWidgets('of 30 that are new, those that can be seen', (tester) async {
      final phone = await Phone.open(
        tester,
        chat: _unread(30, 60),
        messages: talk(60),
        size: const Size(360, 480),
      );
      final last = _seen(tester).last;
      expect(last, inInclusiveRange(34, 40));
      // The lowest may be cut in half by the edge; it is not read then.
      expect(phone.told.read.last, inInclusiveRange(last - 1, last));
      final whole = tester.getRect(rowOf(phone.told.read.last));
      expect(whole.bottom, lessThanOrEqualTo(_bottom(tester)));

      // Further up nothing more is read.
      final read = phone.told.read.last;
      await phone.scroll(300);
      expect(phone.told.read.last, read);
      // Further down it is what comes into sight.
      await phone.scroll(-600);
      expect(phone.told.read.last, greaterThan(read));
      expect(phone.told.read.last, lessThan(60));
      await phone.leave();
    });

    testWidgets('and nothing while the page is not looked at', (tester) async {
      final phone = await Phone.open(tester, messages: talk(20));
      expect(phone.told.read.last, 20);
      final said = phone.told.read.length;

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      phone.told.tell(messages: talk(21));
      await tester.pump(const Duration(seconds: 1));
      expect(phone.told.read, hasLength(said));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(phone.told.read.last, 21);

      // The same under another page.
      phone.navigator.push<void>(
        MaterialPageRoute(builder: (_) => const Scaffold(body: Text('поиск'))),
      );
      await tester.pumpAndSettle();
      phone.told.tell(messages: talk(22));
      await tester.pumpAndSettle();
      expect(phone.told.read.last, 21);
      phone.navigator.pop();
      await tester.pumpAndSettle();
      expect(phone.told.read.last, 22);
      await phone.leave();
    });

    testWidgets('a deleted one after the last that is seen counts as well', (tester) async {
      final phone = await Phone.open(
        tester,
        messages: [...talk(10), said('', seq: 11, deleted: true)],
      );
      expect(phone.told.read.last, 11);
      await phone.leave();
    });
  });

  group('the way to the newest', () {
    final button = find.descendant(
      of: find.byType(ToNewest),
      matching: find.byType(Icon),
    );

    testWidgets('is there from 160 on, with what waits below', (tester) async {
      final phone = await Phone.open(tester, messages: talk(60));
      expect(button, findsNothing);
      phone.position.jumpTo(150);
      await tester.pumpAndSettle();
      expect(button, findsNothing);
      phone.position.jumpTo(170);
      await tester.pumpAndSettle();
      expect(button, findsOneWidget);

      phone.told.tell(chat: chatOf(unread: 7));
      await tester.pumpAndSettle();
      expect(find.text('7'), findsOneWidget);
      final at = tester.getRect(find.byType(ToNewest));
      expect(at.size, const Size(48, 48));
      expect(tester.view.physicalSize.width - at.right, 16);
      expect(_bottom(tester) - at.bottom, 4);

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(phone.position.pixels, 0);
      expect(button, findsNothing);
      await phone.leave();
    });

    testWidgets('is round and 44 on an iPhone', (tester) async {
      final phone = await Phone.open(
        tester,
        messages: talk(60),
        platform: TargetPlatform.iOS,
      );
      await phone.scroll(500);
      expect(tester.getSize(find.byType(ToNewest)), const Size(44, 44));
      await phone.leave();
    });

    testWidgets('is there at once where a chat opens further up', (tester) async {
      final phone = await Phone.open(
        tester,
        chat: _unread(30, 60),
        messages: talk(60),
        settle: false,
      );
      for (var frame = 0; frame < 4; frame++) {
        await tester.pump();
      }
      final grows = tester.widget<Transform>(
        find.descendant(of: find.byType(ToNewest), matching: find.byType(Transform)).first,
      );
      expect(grows.transform.getMaxScaleOnAxis(), 1);
      await phone.leave();
    });

    testWidgets('leaves an old window', (tester) async {
      final told = Told(messages: talk(60, from: 101))..newest = talk(100, from: 401);
      told.newer.add(talk(30, from: 161));
      final phone = await Phone.open(tester, told: told, seq: 110);
      expect(button, findsOneWidget);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(told.wentToNewest, 1);
      expect(rowOf(500), findsOneWidget);
      expect(_bottom(tester) - tester.getBottomLeft(rowOf(500)).dy, 8);
      await phone.leave();
    });
  });

  testWidgets('members are counted in the words the number takes', (tester) async {
    for (final (kind, count, key) in [
      ('group', 3, 'people.n.members'),
      ('group', 21, 'people.n.members'),
      ('channel', 5, 'people.n.subscribers'),
    ]) {
      final phone = await Phone.open(tester, chat: chatOf(kind: kind, memberCount: count));
      expect(find.text(words().n(key, count)), findsOneWidget, reason: '$kind $count');
      await phone.leave();
    }
  });

  testWidgets('a lost connection is said under the header', (tester) async {
    final phone = await Phone.open(tester, messages: talk(3));
    expect(find.textContaining(RegExp('^Нет интернета')), findsNothing);
    phone.told.tell(line: LineState.noInternet);
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp('^Нет интернета')), findsOneWidget);
    await phone.leave();
  });

  testWidgets('the header says who it is and leads there, and to the search', (tester) async {
    final phone = await Phone.open(tester, messages: talk(3));
    expect(find.text('3 участника'), findsOneWidget);
    await tester.tap(find.text('Оила'));
    await tester.tap(find.bySemanticsLabel('Поиск'));
    expect(phone.led.to, ['room c1', 'search c1']);

    final before = tester.getSize(find.byType(SakinaPage));
    final titled = tester.getTopLeft(find.text('Оила'));
    phone.told
      ..typing = ['u2']
      ..tell();
    await tester.pump();
    expect(find.textContaining('печатает…'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Оила')), titled);
    expect(tester.getSize(find.byType(SakinaPage)), before);
    await phone.leave();
    expect(phone.told.closed, 1);
    expect(phone.voices.left, ['c1']);
  });
}
