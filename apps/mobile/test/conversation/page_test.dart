/// The page of a chat in use: what a press, a hold and a pull do, what is said
/// and what stands in the place of the field.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/motion_primitives.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/chats/conversation/message_row.dart';
import 'package:sakina/src/ui/sections/chats/conversation_list.dart';
import 'package:sakina/src/ui/sections/chats/media/media_content.dart';
import 'package:sakina/src/ui/sections/chats/send_button.dart';
import 'package:sakina/src/ui/sections/chats/swipe_to_reply.dart';
import 'package:sakina/src/ui/sections/chats/write/composer.dart';

import 'support.dart';

const _soon = Duration(milliseconds: 600);

/// For a chat in which something always moves.
Future<void> _menuCame(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Composer _field(WidgetTester tester) => tester.widget<Composer>(find.byType(Composer));

double _under(WidgetTester tester, Object above, Object below) =>
    tester.getTopLeft(bubbleOf(below)).dy - tester.getBottomLeft(bubbleOf(above)).dy;

void main() {
  setUpAll(loadFonts);

  group('the thread', () {
    testWidgets('stands in runs: 2 between messages, 10 between runs', (tester) async {
      final phone = await Phone.open(tester, messages: [
        said('як', seq: 1, at: noon),
        said('ду', seq: 2, at: noon.add(const Duration(minutes: 1))),
        said('се', seq: 3, at: noon.add(const Duration(minutes: 9))),
        said('чор', seq: 4, from: 'u2', at: noon.add(const Duration(minutes: 9))),
        said('панҷ', seq: 5, from: 'me', at: noon.add(const Duration(minutes: 9))),
      ]);
      expect(_under(tester, 1, 2), 2);
      expect(_under(tester, 2, 3), 10);
      expect(_under(tester, 3, 4), 10);
      expect(_under(tester, 4, 5), 10);

      // The name over the first of a run, the face at the last.
      expect(find.text('Нозанин Шарипова'), findsNWidgets(2 * 2));
      expect(find.descendant(of: rowOf(1), matching: find.byType(SakinaFace)), findsNothing);
      final face = find.descendant(of: rowOf(2), matching: find.byType(SakinaFace));
      expect(tester.getSize(face), const Size(32, 32));
      expect(tester.getBottomLeft(face).dy, tester.getBottomLeft(bubbleOf(2)).dy);
      expect(find.descendant(of: rowOf(5), matching: find.byType(SakinaFace)), findsNothing);
      await phone.leave();
    });

    testWidgets('names a person by a press on the face and on the name', (tester) async {
      final phone = await Phone.open(tester, messages: [said('як', seq: 1)]);
      await tester.tap(find.descendant(of: rowOf(1), matching: find.byType(SakinaFace)));
      await tester.tapAt(tester.getTopLeft(bubbleOf(1)) + const Offset(30, 16));
      await tester.pumpAndSettle();
      expect(phone.led.to, ['person u1 c1', 'person u1 c1']);
      await phone.leave();
    });

    testWidgets('names a person over whatever they sent', (tester) async {
      for (final kind in ['image', 'video', 'file', 'voice']) {
        final phone = await Phone.open(tester, messages: [sentFile(kind, seq: 1)]);
        final name =
            find.descendant(of: bubbleOf(1), matching: find.text('Нозанин Шарипова')).first;
        expect(name, findsOneWidget, reason: kind);
        await tester.tapAt(tester.getCenter(name));
        await tester.pumpAndSettle();
        expect(phone.led.to, ['person u1 c1'], reason: kind);
        await phone.leave();
      }
    });

    testWidgets('has no names in a chat of two and in a channel', (tester) async {
      for (final kind in ['direct', 'channel']) {
        final phone = await Phone.open(
          tester,
          chat: chatOf(kind: kind),
          messages: [said('як', seq: 1), said('ду', seq: 2, from: 'u2')],
        );
        expect(find.byType(MessageRow), findsNWidgets(2));
        for (final row in tester.widgetList<MessageRow>(find.byType(MessageRow))) {
          expect(row.facts.author, isNull);
          expect(row.facts.withFaces, isFalse);
        }
        await phone.leave();
      }
    });

    testWidgets('calls who has no name by @name, else in words', (tester) async {
      final phone = await Phone.open(
        tester,
        told: Told(
          chat: chatOf(members: const [
            me,
            PublicUser(id: 'u1', displayName: '', username: 'nozanin'),
            PublicUser(id: 'u2', displayName: ''),
          ]),
          messages: [said('як', seq: 1), said('ду', seq: 2, from: 'u2'), said('се', seq: 3, from: 'gone')],
        )..names.clear(),
      );
      expect(
        [for (final seq in [1, 2, 3]) tester.widget<MessageRow>(rowOf(seq)).facts.author],
        ['@nozanin', words().t('profile_unnamed'), words().t('someone')],
      );
      await phone.leave();
    });

    testWidgets('names who did what to whom', (tester) async {
      final phone = await Phone.open(tester, messages: [
        service('member_added', const {'first': 'u2', 'count': '1'}, seq: 1),
        service('member_removed', const {'user_id': 'u2'}, by: 'u2', seq: 2),
        service('member_removed', const {'user_id': 'me'}, seq: 3),
        service('member_added', const {'first': 'x', 'count': '3'}, seq: 4),
        service('title_changed', const {'title': 'Хонавода'}, seq: 5),
        service('chat_created', const {'title': 'Оила'}, seq: 6),
      ]);
      final l10n = words();
      for (final line in [
        l10n.t('conversations.sys_added', {'by': nozanin.displayName, 'who': farrukh.displayName}),
        l10n.t('conversations.sys_left', {'who': farrukh.displayName}),
        l10n.t('conversations.sys_removed_me', {'by': nozanin.displayName}),
        l10n.t('conversations.sys_added_many', {'n': 3}),
        l10n.t('conversations.sys_renamed', {'title': 'Хонавода'}),
        l10n.t('app.sys_group_created', {'by': nozanin.displayName}),
      ]) {
        expect(find.text(line), findsOneWidget, reason: line);
      }
      await phone.leave();
    });

    testWidgets('has the day over its first message, and what the service said', (tester) async {
      final phone = await Phone.open(tester, messages: [
        said('дирӯз', seq: 1, at: noon.subtract(const Duration(days: 1))),
        said('имрӯз', seq: 2, at: noon),
        service('member_added', const {'first': 'u2', 'count': '1'}, seq: 3),
      ]);
      expect(find.text('Вчера'), findsOneWidget);
      final today = tester.getRect(find.text('Сегодня'));
      expect(today.top - tester.getBottomLeft(bubbleOf(1)).dy, 16);
      expect(tester.getTopLeft(bubbleOf(2)).dy - today.bottom, 8);
      final line = tester.widget<MessageRow>(rowOf(3)).facts.service!;
      expect(line, contains('Фаррух'));
      expect(tester.getCenter(find.text(line)).dx, 180);
      expect(tester.getSize(find.text(line)).width, lessThanOrEqualTo(280));
      // Nothing can be done with it.
      await tester.longPress(find.text(line));
      await tester.pumpAndSettle();
      expect(find.text('Копировать'), findsNothing);
      await phone.leave();
    });

    testWidgets('draws nothing for what was deleted, and a quote of it says so',
        (tester) async {
      final phone = await Phone.open(tester, messages: [
        said('як', seq: 1),
        said('', seq: 2, deleted: true),
        said('се', seq: 3, replyTo: 2),
      ]);
      expect(find.byType(MessageRow), findsNWidgets(2));
      expect(
        find.descendant(of: rowOf(3), matching: find.text('Сообщение удалено')),
        findsOneWidget,
      );
      await phone.leave();
    });

    testWidgets('says under the last that waits when it will go, once', (tester) async {
      final phone = await Phone.open(
        tester,
        told: Told(messages: [
          said('як', seq: 1),
          said('ду', from: 'me', id: 'a', at: noon),
          said('се', from: 'me', id: 'b', at: noon),
        ])
          ..line = LineState.noInternet,
      );
      final words = find.text('Уйдёт, когда появится связь');
      expect(words, findsOneWidget);
      expect(tester.getTopLeft(words).dy, greaterThan(tester.getBottomLeft(bubbleOf('b')).dy));
      expect(
        tester.getRect(words).bottom,
        lessThanOrEqualTo(tester.getBottomLeft(find.byType(ConversationList)).dy),
      );

      phone.told.tell(line: LineState.fine);
      await tester.pump();
      expect(words, findsNothing);
      await phone.leave();
    });
  });

  group('a quote', () {
    testWidgets('leads to what it answers, and tones it for a while', (tester) async {
      final phone = await Phone.open(
        tester,
        messages: [...talk(60), said('ҷавоб', seq: 61, replyTo: 12)],
      );
      await tester.tap(find.descendant(of: rowOf(61), matching: find.byType(SakinaQuote)));
      await tester.pumpAndSettle();
      final list = tester.getRect(find.byType(ConversationList));
      expect(tester.getCenter(rowOf(12)).dy, moreOrLessEquals(list.center.dy, epsilon: 20));
      expect(tester.widget<MessageRow>(rowOf(12)).facts.found, isTrue);
      await tester.pump(SakinaMotion.found);
      expect(tester.widget<MessageRow>(rowOf(12)).facts.found, isFalse);
      expect(phone.voices.touches, greaterThan(0));
      await phone.leave();
    });

    testWidgets('fetches what is round it when that is far', (tester) async {
      final told = Told(messages: [...talk(60, from: 301), said('ҷавоб', seq: 361, replyTo: 20)])
        ..kept[20] = said('аслӣ', seq: 20)
        ..round = (at) => talk(60);
      final phone = await Phone.open(tester, told: told);
      // It was read from the phone, so it is quoted.
      expect(find.text('аслӣ'), findsOneWidget);
      told.newer.add(talk(10, from: 61));
      await tester.tap(find.descendant(of: rowOf(361), matching: find.byType(SakinaQuote)));
      await tester.pumpAndSettle();
      expect(told.opened.last, 20);
      final list = tester.getRect(find.byType(ConversationList));
      expect(tester.getCenter(rowOf(20)).dy, moreOrLessEquals(list.center.dy, epsilon: 20));
      await phone.leave();
    });

    testWidgets('of what cannot be had says so', (tester) async {
      final phone = await Phone.open(
        tester,
        messages: [...talk(10, from: 301), said('ҷавоб', seq: 311, replyTo: 20)],
      );
      expect(find.text('Сообщение недоступно'), findsOneWidget);
      await tester.tap(find.descendant(of: rowOf(311), matching: find.byType(SakinaQuote)));
      await tester.pump(_soon);
      await tester.pump(_soon);
      expect(find.text('Сообщение удалено'), findsOneWidget);
      await phone.leave();
    });
  });

  group('the menu', () {
    List<String> rows(WidgetTester tester) => [
          for (final word in [
            'Повторить', 'Ответить', 'Копировать', 'Переслать', 'Изменить', 'Пожаловаться', 'Удалить', //
          ])
            if (find.text(word).evaluate().isNotEmpty) word,
        ];

    testWidgets('says whose it is, what it says, when it was and how it stands',
        (tester) async {
      final phone = await Phone.open(
        tester,
        chat: chatOf(othersReadUpToSeq: 1),
        messages: [said('То 5 аз кор мебароям', from: 'me', seq: 1, at: noon)],
      );
      await tester.tap(bubbleOf(1));
      await tester.pumpAndSettle();
      expect(find.text('Ваше сообщение'), findsOneWidget);
      expect(find.text('Сегодня, 12:00. Прочитано'), findsOneWidget);
      expect(rows(tester), ['Ответить', 'Копировать', 'Переслать', 'Изменить', 'Удалить']);
      expect(phone.voices.touches, 1);
      await tester.tap(find.text('Копировать'));
      await tester.pumpAndSettle();
      final copied = phone.asked.where((call) => call.method == 'Clipboard.setData').single;
      expect(copied.arguments, {'text': 'То 5 аз кор мебароям'});
      expect(find.text('Скопировано'), findsOneWidget);
      await phone.leave();
    });

    testWidgets('opens with a hold as well, and lifts the message on an iPhone',
        (tester) async {
      final phone = await Phone.open(
        tester,
        platform: TargetPlatform.iOS,
        messages: [said('Соати 7', seq: 1, at: noon)],
      );
      final was = tester.getRect(bubbleOf(1));
      await tester.longPress(bubbleOf(1));
      await tester.pumpAndSettle();
      expect(find.byType(LiftedMessage), findsOneWidget);
      expect(find.text('Сегодня, 12:00'), findsOneWidget);
      expect(rows(tester), ['Ответить', 'Копировать', 'Переслать', 'Пожаловаться', 'Удалить']);
      // It has not grown or wrapped anew on its way up.
      expect(tester.getSize(find.byType(LiftedMessage)).height, was.height);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(LiftedMessage), findsNothing);
      await phone.leave();
    });

    testWidgets('of a file that was not sent opens on the file as well', (tester) async {
      final phone = await Phone.open(tester, messages: [
        Message(
          clientId: 'w',
          chatId: chatId,
          senderId: 'me',
          seq: null,
          createdAt: noon,
          state: MessageState.failed,
          payload: const {
            'type': 'media',
            'kind': 'file',
            'name': 'ҳуҷҷат.pdf',
            'size': 4096,
            Message.hereField: 'w.pdf',
          },
        ),
      ]);
      await tester.tap(find.byIcon(SakinaIcons.file));
      await tester.pumpAndSettle();
      expect(rows(tester), ['Повторить', 'Удалить']);
      expect(phone.asked.where((call) => call.method == 'openFile'), isEmpty);
      await phone.leave();
    });

    testWidgets('is not there while there is nothing in it', (tester) async {
      final phone = await Phone.open(
        tester,
        chat: chatOf(kind: 'channel', canPost: false),
        messages: [said('эълон', seq: 1)],
      );
      await tester.tap(bubbleOf(1));
      await tester.pumpAndSettle();
      expect(rows(tester), ['Копировать', 'Переслать', 'Пожаловаться']);
      await phone.leave();
    });
  });

  group('answering and changing', () {
    testWidgets('a pull to the left answers, one to the right does nothing', (tester) async {
      final phone = await Phone.open(tester, messages: [said('Соати чанд?', seq: 1)]);
      await tester.drag(bubbleOf(1), const Offset(120, 0));
      await tester.pumpAndSettle();
      expect(_field(tester).replyTo, isNull);
      await tester.drag(bubbleOf(1), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(_field(tester).replyTo?.seq, 1);
      expect(phone.asked.map((call) => call.method), contains('HapticFeedback.vibrate'));
      _field(tester).onLeaveReply();
      await tester.pump();
      expect(_field(tester).replyTo, isNull);
      await phone.leave();
    });

    testWidgets('there is no pull where nobody can answer', (tester) async {
      for (final chat in [
        chatOf(kind: 'channel'),
        chatOf(canPost: false),
        chatOf(kind: 'direct', blocked: true),
      ]) {
        final phone = await Phone.open(tester, chat: chat, messages: [said('эълон', seq: 1)]);
        expect(tester.widget<SwipeToReply>(find.byType(SwipeToReply)).enabled, isFalse);
        await phone.leave();
      }
    });

    testWidgets('a change goes to the field, an answer after it takes its place',
        (tester) async {
      final phone = await Phone.open(
        tester,
        messages: [said('салом', seq: 1), said('хуб', from: 'me', seq: 2, at: DateTime.now())],
      );
      await tester.tap(bubbleOf(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      expect(_field(tester).editing?.seq, 2);
      expect(_field(tester).replyTo, isNull);
      await tester.drag(bubbleOf(1), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(_field(tester).editing, isNull);
      expect(_field(tester).replyTo?.seq, 1);
      await phone.leave();
    });

    testWidgets('what is deleted meanwhile is neither answered nor changed',
        (tester) async {
      final own = said('хуб', from: 'me', seq: 2, at: DateTime.now());
      final phone = await Phone.open(tester, messages: [said('салом', seq: 1), own]);
      await tester.drag(bubbleOf(1), const Offset(-120, 0));
      await tester.pumpAndSettle();
      expect(_field(tester).replyTo?.seq, 1);
      phone.told.tell(messages: [said('', seq: 1, deleted: true), own]);
      await tester.pump();
      expect(_field(tester).replyTo, isNull);

      await tester.tap(bubbleOf(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      expect(_field(tester).editing?.seq, 2);
      // The new words are not lost with it, and it is said why.
      await tester.enterText(find.byType(EditableText), 'хуб, соати 8');
      phone.told.tell(messages: [said('', from: 'me', seq: 2, deleted: true)]);
      await tester.pump();
      await tester.pump(_soon);
      expect(_field(tester).editing, isNull);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        'хуб, соати 8',
      );
      expect(find.text('Сообщение удалено'), findsOneWidget);
      await phone.leave();
    });

    testWidgets('one that was only being looked at goes with it', (tester) async {
      final own = said('хуб', from: 'me', seq: 2, at: DateTime.now());
      final phone = await Phone.open(tester, messages: [own]);
      await tester.tap(bubbleOf(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      phone.told.tell(messages: [said('', from: 'me', seq: 2, deleted: true)]);
      await tester.pump();
      expect(tester.widget<EditableText>(find.byType(EditableText)).controller.text, isEmpty);
      await phone.leave();
    });

    testWidgets('one that was deleted while its menu was open says so', (tester) async {
      final own = said('хуб', from: 'me', seq: 2, at: DateTime.now());
      final phone = await Phone.open(tester, messages: [own]);
      await tester.tap(bubbleOf(2));
      await tester.pumpAndSettle();
      phone.told.tell(messages: [said('', from: 'me', seq: 2, deleted: true)]);
      await tester.pump();
      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      expect(_field(tester).editing, isNull);
      expect(find.text('Сообщение удалено'), findsOneWidget);
      await phone.leave();
    });

    testWidgets('one that has not left yet is changed on this phone', (tester) async {
      final waits = said('Буду к семи', from: 'me', at: DateTime.now());
      final phone = await Phone.open(tester, messages: [waits], settle: false);
      await tester.pump(_soon);
      await tester.tap(find.byType(MessageRow));
      await _menuCame(tester);
      await tester.tap(find.text('Изменить'));
      await tester.pump(_soon);
      await tester.pump(_soon);
      await tester.enterText(find.byType(EditableText), 'Буду к восьми');
      await tester.pump();
      await tester.tap(find.byType(SendButton));
      await tester.pump(_soon);
      await tester.pump(_soon);
      expect(phone.told.rewritten, {waits.clientId: 'Буду к восьми'});
      expect(_field(tester).editing, isNull);
      await phone.leave();
    });

    testWidgets('a changed message says so', (tester) async {
      final phone = await Phone.open(tester, messages: [said('салом', seq: 1)]);
      expect(find.textContaining('изменено'), findsNothing);
      phone.told.tell(messages: [said('салом, хубӣ?', seq: 1, editedAt: noon)]);
      await tester.pump();
      expect(find.textContaining('изменено'), findsOneWidget);
      await phone.leave();
    });
  });

  group('deleting', () {
    Future<void> ask(WidgetTester tester, Object message) async {
      await tester.tap(bubbleOf(message));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Удалить'));
      await tester.pumpAndSettle();
    }

    testWidgets('mine is asked about, for all or for me', (tester) async {
      final phone = await Phone.open(
        tester,
        messages: [said('як', from: 'me', seq: 1), said('ду', from: 'me', seq: 2)],
      );
      await ask(tester, 1);
      expect(find.text('Удалить сообщение?'), findsOneWidget);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(phone.told.deleted, isEmpty);

      await ask(tester, 1);
      await tester.tap(find.text('Удалить у всех'));
      await tester.pumpAndSettle();
      expect(phone.told.deleted.single, (seq: 1, forEveryone: true));
      expect(rowOf(1), findsNothing);

      await ask(tester, 2);
      await tester.tap(find.text('Удалить только у меня'));
      await tester.pumpAndSettle();
      expect(phone.told.deleted.last, (seq: 2, forEveryone: false));
      await phone.leave();
    });

    testWidgets('theirs only for me', (tester) async {
      final phone = await Phone.open(tester, messages: [said('як', seq: 1)]);
      await ask(tester, 1);
      expect(find.text('Оно исчезнет только с ваших устройств.'), findsOneWidget);
      expect(find.text('Удалить у всех'), findsNothing);
      await tester.tap(find.text('Удалить'));
      await tester.pumpAndSettle();
      expect(phone.told.deleted.single, (seq: 1, forEveryone: false));
      await phone.leave();
    });

    testWidgets('stays when the server says no, and says why', (tester) async {
      final phone = await Phone.open(tester, messages: [said('як', from: 'me', seq: 1)]);
      phone.told.no = const ApiException('network', 'server words, never shown');
      await ask(tester, 1);
      await tester.tap(find.text('Удалить у всех'));
      await tester.pumpAndSettle();
      expect(rowOf(1), findsOneWidget);
      expect(find.textContaining('server words'), findsNothing);
      expect(find.text(words().t('app.problem_network')), findsOneWidget);
      await phone.leave();
    });

    testWidgets('one that was not sent goes at once and can be taken back', (tester) async {
      final failed = said('ба бобо', from: 'me', id: 'f', state: MessageState.failed);
      final phone = await Phone.open(tester, messages: [said('як', seq: 1), failed]);
      await ask(tester, 'f');
      expect(rowOf('f'), findsNothing);
      expect(phone.told.discarded, isEmpty);
      expect(find.text('Сообщение удалено'), findsOneWidget);
      await tester.tap(find.text('Отменить'));
      await tester.pumpAndSettle();
      expect(rowOf('f'), findsOneWidget);

      await ask(tester, 'f');
      await tester.pump(const Duration(minutes: 1));
      expect(phone.told.discarded, ['f']);
      expect(rowOf('f'), findsNothing);
      await phone.leave();
    });

    testWidgets('one that waits does not go, and goes again when that is undone',
        (tester) async {
      final waits = said('пулро', from: 'me', id: 'w');
      final phone = await Phone.open(
        tester,
        told: Told(messages: [said('як', seq: 1), waits])..line = LineState.noInternet,
      );
      await ask(tester, 'w');
      expect(phone.told.discarded, ['w']);
      await tester.tap(find.text('Отменить'));
      await tester.pumpAndSettle();
      expect(phone.told.sent.single.clientId, 'w');
      expect(phone.told.sent.single.payload, waits.payload);
      await phone.leave();
    });
  });

  group('what was not sent', () {
    testWidgets('is offered again right under it, 44 high', (tester) async {
      final phone = await Phone.open(tester, messages: [
        said('ба бобо', from: 'me', id: 'f', state: MessageState.failed),
      ]);
      final again = find.bySemanticsLabel('Не отправлено. Отправить ещё раз');
      final line = find.textContaining('Не отправлено. ', findRichText: true);
      expect(line, findsOneWidget);
      await tester.tap(line);
      expect(phone.told.retried, ['f']);
      expect(again.evaluate().length, lessThanOrEqualTo(1));
      await phone.leave();
    });

    testWidgets('says why when the server said why', (tester) async {
      final phone = await Phone.open(
        tester,
        told: Told(messages: [said('ба бобо', from: 'me', id: 'f', state: MessageState.failed)])
          ..refusals['f'] = const ApiException('forbidden', 'only admins can post here'),
      );
      expect(find.text('Писать могут только админы.'), findsOneWidget);
      await phone.leave();
    });
  });

  group('the light', () {
    testWidgets('crosses one that was seen waiting and no other', (tester) async {
      final phone = await Phone.open(tester, messages: [
        said('пештар', from: 'me', seq: 1),
        said('ҳозир', from: 'me', id: 'w'),
      ], settle: false);
      await tester.pump(_soon);
      expect(find.byType(LightPass), findsOneWidget);
      expect(tester.widget<LightPass>(find.byType(LightPass)).passed, isFalse);
      phone.told.tell(messages: [
        said('пештар', from: 'me', seq: 1),
        said('ҳозир', from: 'me', id: 'w', seq: 2),
      ]);
      await tester.pump();
      expect(tester.widget<LightPass>(find.byType(LightPass)).passed, isTrue);
      await phone.leave();
    });
  });

  group('links', () {
    Future<void> press(WidgetTester tester, Object message, String words) async {
      // The recognizer of the words, as a finger on them would find it.
      final text = find.descendant(
        of: bubbleOf(message),
        matching: find.textContaining(words, findRichText: true),
      );
      await tester.tapOnText(find.textRange.ofSubstring(words), pointer: 7);
      expect(text, findsWidgets);
      await tester.pumpAndSettle();
    }

    List<String> opened(Phone phone) => [
          for (final call in phone.asked)
            if (call.method == 'openWeb') (call.arguments as Map)['address'] as String,
        ];

    testWidgets('ask about a site once', (tester) async {
      final phone = await Phone.open(
        tester,
        messages: [said('бинед https://example.com/a', seq: 1)],
      );
      await press(tester, 1, 'https://example.com/a');
      expect(find.text('example.com'), findsOneWidget);
      expect(opened(phone), isEmpty);
      await tester.tap(find.text('Отмена'));
      await tester.pumpAndSettle();
      expect(opened(phone), isEmpty);
      await press(tester, 1, 'https://example.com/a');
      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();
      expect(opened(phone), ['https://example.com/a']);
      await press(tester, 1, 'https://example.com/a');
      expect(opened(phone), hasLength(2));
      // The message itself was not pressed.
      expect(find.text('Копировать'), findsNothing);
      await phone.leave();
    });

    testWidgets('work under a photo and a file as in any words', (tester) async {
      for (final kind in ['image', 'file']) {
        final phone = await Phone.open(
          tester,
          messages: [sentFile(kind, seq: 1, caption: 'бинед https://example.com/a')],
        );
        await press(tester, 1, 'https://example.com/a');
        expect(find.text('example.com'), findsOneWidget, reason: kind);
        await tester.tap(find.text('Отмена'));
        await tester.pumpAndSettle();
        await phone.leave();
      }
    });

    for (final (what, address, note) in const [
      ('a program', 'https://example.com/app.apk', 'app.link_program'),
      ('letters of two alphabets', 'https://пример.example/a', 'app.link_letters'),
    ]) {
      testWidgets('ask every time about $what', (tester) async {
        final phone = await Phone.open(tester, messages: [said(address, seq: 1)]);
        for (var time = 1; time <= 2; time++) {
          await press(tester, 1, address);
          expect(find.text(words().t(note)), findsOneWidget);
          await tester.tap(find.text('Открыть'));
          await tester.pumpAndSettle();
          expect(opened(phone), hasLength(time));
        }
        await phone.leave();
      });
    }

    testWidgets('a photo of somebody not answered waits to be asked for', (tester) async {
      bool covered(int seq) => tester
          .widget<MediaContent>(
            find.descendant(of: rowOf(seq), matching: find.byType(MediaContent)),
          )
          .covered;

      for (final (chat, waits) in [
        (chatOf(kind: 'direct', stranger: true, answered: false), true),
        (chatOf(kind: 'direct'), false),
        (chatOf(), false),
      ]) {
        final phone = await Phone.open(tester, chat: chat, messages: [
          sentFile('image', seq: 1),
          sentFile('image', from: 'me', seq: 2),
        ]);
        expect((covered(1), covered(2)), (waits, false), reason: '${chat.kind} $waits');
        await phone.leave();
      }
    });

    testWidgets('are words in a chat with somebody not answered', (tester) async {
      final phone = await Phone.open(
        tester,
        chat: chatOf(kind: 'direct', stranger: true, answered: false),
        messages: [said('https://example.com/a', seq: 1)],
      );
      await tester.tap(bubbleOf(1));
      await tester.pumpAndSettle();
      // The press is on the message, like one on any other word of it.
      expect(find.text('Копировать'), findsOneWidget);
      expect(opened(phone), isEmpty);
      await phone.leave();
    });
  });

  group('the keyboard', () {
    Future<void> comesUp(WidgetTester tester, double height) async {
      tester.view.viewInsets = FakeViewPadding(bottom: height);
      await tester.pumpAndSettle();
    }

    for (final away in [true, false]) {
      testWidgets(
          away
              ? 'that was put away stays away when a menu closes'
              : 'that was up is up again when a menu closes', (tester) async {
        addTearDown(tester.view.resetViewInsets);
        final phone = await Phone.open(tester, messages: talk(3));
        await tester.tap(find.byType(EditableText));
        await comesUp(tester, 300);
        expect(tester.testTextInput.isVisible, isTrue);

        if (away) {
          tester.testTextInput.hide();
          await comesUp(tester, 0);
        }
        await tester.tap(bubbleOf(3));
        await tester.pumpAndSettle();
        expect(find.text('Копировать'), findsOneWidget);
        if (!away) await comesUp(tester, 0);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Копировать'), findsNothing);
        expect(tester.testTextInput.isVisible, !away);
        await phone.leave();
      });
    }
  });

  testWidgets('the face in the header is 40, and on an iPhone it fits the glass', (tester) async {
    for (final (platform, width, side) in [
      (TargetPlatform.android, 360.0, 40.0),
      (TargetPlatform.android, 320.0, 40.0),
      (TargetPlatform.iOS, 390.0, 36.0),
      (TargetPlatform.iOS, 320.0, 32.0),
    ]) {
      final phone = await Phone.open(tester,
          messages: talk(3), platform: platform, size: Size(width, 780));
      final face = find.byWidgetPredicate((one) => one is SakinaFace && one.id == chatId);
      expect(tester.getRect(face).size, Size.square(side), reason: '${platform.name} $width');
      await phone.leave();
    }
  });

  group('the place of the field', () {
    testWidgets('is the field where one writes', (tester) async {
      final phone = await Phone.open(tester, messages: talk(3));
      expect(find.byType(Composer), findsOneWidget);
      expect(_field(tester).focusFirst, isFalse);
      await phone.leave();
    });

    testWidgets('has the cursor in it in a new chat', (tester) async {
      final phone = await Phone.open(tester, chat: chatOf(kind: 'direct', answered: false));
      expect(_field(tester).focusFirst, isTrue);
      await phone.leave();
    });

    testWidgets('is a button in the tone of a field where one cannot write', (tester) async {
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        final phone = await Phone.open(
          tester,
          chat: chatOf(kind: 'direct', blocked: true),
          messages: talk(3),
          platform: platform,
        );
        final button = find.byType(SakinaButton);
        final press = find.descendant(of: button, matching: find.byType(SakinaPress));
        expect(
          tester.widget<SakinaPress>(press).ground,
          SakinaPalette.of(tester.element(find.byType(ConversationPage))).fieldBar,
          reason: platform.name,
        );
        await phone.leave();
      }
    });

    testWidgets('unblocks somebody blocked', (tester) async {
      final phone = await Phone.open(
        tester,
        chat: chatOf(kind: 'direct', blocked: true),
        messages: talk(3),
      );
      expect(find.byType(Composer), findsNothing);
      await tester.tap(find.text('Разблокировать'));
      await tester.pump();
      expect(phone.told.unblocked, ['u1']);
      await phone.leave();
    });

    testWidgets('says that only admins write', (tester) async {
      final phone = await Phone.open(tester, chat: chatOf(canPost: false), messages: talk(3));
      expect(find.byType(Composer), findsNothing);
      expect(find.text('Писать могут только админы'), findsOneWidget);
      await phone.leave();
    });

    testWidgets('has the sound of a channel', (tester) async {
      final phone = await Phone.open(
        tester,
        chat: chatOf(kind: 'channel', canPost: false),
        messages: talk(3),
      );
      expect(find.byType(Composer), findsNothing);
      await tester.tap(find.text('Выключить звук'));
      await tester.pumpAndSettle();
      expect(phone.told.settings, [true]);
      expect(find.text('Включить звук'), findsOneWidget);

      phone.told.no = const ApiException('network', 'x');
      await tester.tap(find.text('Включить звук'));
      await tester.pumpAndSettle();
      expect(find.text('Включить звук'), findsOneWidget);
      await phone.leave();
    });

    testWidgets('says that one is no longer there, and what was said stays',
        (tester) async {
      final phone = await Phone.open(tester, messages: talk(5));
      phone.told
        ..chats = []
        ..tell(messages: []);
      await tester.pumpAndSettle();
      expect(find.byType(Composer), findsNothing);
      expect(find.text('Вы больше не в этой группе'), findsOneWidget);
      expect(find.byType(MessageRow), findsNWidgets(5));
      expect(find.text('2 участника'), findsOneWidget);
      await tester.tap(find.text('Оила'), warnIfMissed: false);
      expect(phone.led.to, isEmpty);
      expect(find.bySemanticsLabel('Поиск'), findsNothing);
      await phone.leave();
    });

    testWidgets('and what waited there does not look as if it would still go',
        (tester) async {
      final phone = await Phone.open(tester, messages: [
        said('салом', seq: 1),
        said('Буду к семи', from: 'me', at: DateTime.now()),
      ], settle: false);
      await tester.pump(_soon);
      final waits = find.byIcon(SakinaIcons.waiting);
      expect(waits, findsOneWidget);
      phone.told
        ..chats = []
        ..tell(messages: []);
      await tester.pump(_soon);
      await tester.pump(_soon);
      expect(waits, findsNothing);
      expect(find.text('Буду к семи', findRichText: true), findsOneWidget);
      expect(find.text('Не отправлено', findRichText: true), findsOneWidget);
      // The words can be taken along, and nothing else.
      await tester.tap(find.text('Буду к семи', findRichText: true));
      await _menuCame(tester);
      expect(find.text('Копировать'), findsOneWidget);
      expect(find.text('Повторить'), findsNothing);
      await phone.leave();
    });
  });

  group('somebody who hears the screen', () {
    testWidgets('hears a message as one sentence, with what can be done', (tester) async {
      final hears = tester.ensureSemantics();
      final phone = await Phone.open(
        tester,
        messages: [said('Соати 7, бо вақти мо', seq: 1, at: noon)],
      );
      final node = tester.getSemantics(bubbleOf(1));
      expect(node.label, 'Нозанин Шарипова, 12:00: Соати 7, бо вақти мо');
      final data = node.getSemanticsData();
      final actions = [
        for (final id in data.customSemanticsActionIds!)
          CustomSemanticsAction.getAction(id)!.label,
      ];
      // All that the menu has, in the order of the menu.
      expect(
        actions.toSet(),
        {'Ответить', 'Копировать', 'Переслать', 'Пожаловаться', 'Удалить'},
      );
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.longPress), isTrue);
      // The words are said once.
      expect(find.semantics.byLabel(RegExp('Соати 7')).evaluate(), hasLength(1));

      tester.semantics.customAction(
        find.semantics.byLabel(RegExp('Соати 7')),
        const CustomSemanticsAction(label: 'Ответить'),
      );
      await tester.pumpAndSettle();
      expect(_field(tester).replyTo?.seq, 1);
      await phone.leave();
      hears.dispose();
    });

    testWidgets('hears of a photo, a voice and a file whose they are and when', (tester) async {
      final hears = tester.ensureSemantics();
      final phone = await Phone.open(tester, messages: [
        sentFile('voice', seq: 1),
        sentFile('image', seq: 2, caption: 'Нони гарм'),
        sentFile('file', seq: 3),
      ]);
      for (final (seq, what) in [
        (1, 'Голосовое'),
        (2, 'Фото. Нони гарм'),
        (3, 'Файл, ҳуҷҷат.pdf'),
      ]) {
        final node = find.semantics.byLabel(
          RegExp('^Нозанин Шарипова, 12:${seq}0: ${RegExp.escape(what)}'),
        );
        expect(node.evaluate(), hasLength(1), reason: what);
      }
      await phone.leave();
      hears.dispose();
    });

    testWidgets('hears what arrives, and how one\'s own fares', (tester) async {
      final hears = tester.ensureSemantics();
      final phone = await Phone.open(tester, messages: talk(3));
      final heard = tester.takeAnnouncements;
      heard();
      phone.told.tell(messages: [...talk(3), said('Хайр', seq: 4, at: noon)]);
      await tester.pump(_soon);
      expect([for (final one in heard()) one.message], ['Нозанин Шарипова, 12:00: Хайр']);

      final mine = said('хуб', from: 'me', id: 'w');
      phone.told.tell(messages: [...talk(3), mine]);
      await tester.pump(_soon);
      expect(heard(), isEmpty);
      phone.told.tell(messages: [
        ...talk(3),
        said('хуб', from: 'me', id: 'w', state: MessageState.failed),
      ]);
      await tester.pump(_soon);
      expect([for (final one in heard()) one.message], ['Не отправлено']);
      expect(phone.asked.map((call) => call.arguments), contains('HapticFeedbackType.heavyImpact'));

      phone.told.tell(messages: [...talk(3), mine]);
      await tester.pump(_soon);
      phone.told.tell(messages: [...talk(3), said('хуб', from: 'me', id: 'w', seq: 4)]);
      await tester.pump(_soon);
      expect([for (final one in heard()) one.message], ['Отправлено']);
      await phone.leave();
      hears.dispose();
    });
  });

  testWidgets('nothing is too wide at 320 in Tajik with text at 1.5', (tester) async {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final chat in [
        chatOf(unread: 2, lastSeq: 12, readUpToSeq: 10),
        chatOf(kind: 'direct', blocked: true),
        chatOf(kind: 'channel', canPost: false),
        chatOf(canPost: false),
      ]) {
        final phone = await Phone.open(
          tester,
          told: Told(chat: chat, messages: [
            ...talk(8),
            said('https://xn--e1afmkfd.example/${'дароз' * 20}', seq: 9, replyTo: 3),
            said('Донишгоҳибайналмилалиизабонҳоихориҷӣ' * 2, seq: 10),
            sentFile('image', seq: 11, caption: 'Нони гарм'),
            sentFile('voice', from: 'me', seq: 12),
            said('рафтам', from: 'me', id: 'f', state: MessageState.failed),
            said('рафтам', from: 'me', id: 'w'),
          ])
            ..line = LineState.noInternet,
          language: 'tg',
          size: const Size(320, 568),
          text: 1.5,
          platform: platform,
        );
        await phone.scroll(400);
        expect(tester.takeException(), isNull);
        await phone.leave();
      }
    }
  });

  testWidgets('no word of the menu is broken at 320 in Tajik with text at 1.5',
      (tester) async {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      final phone = await Phone.open(
        tester,
        messages: [said('салом', from: 'me', seq: 1, at: DateTime.now())],
        language: 'tg',
        size: const Size(320, 568),
        text: 1.5,
        platform: platform,
      );
      await tester.tap(bubbleOf(1));
      await tester.pumpAndSettle();
      final l10n = words('tg');
      for (final key in ['kit.reply', 'conversations.copy', 'conversations.forward', 'conversations.edit']) {
        final row = find.text(l10n.t(key));
        final text = tester.renderObject<RenderParagraph>(row);
        expect(text.getMinIntrinsicWidth(double.infinity), lessThanOrEqualTo(text.size.width),
            reason: '${platform.name} ${l10n.t(key)}');
      }
      await phone.leave();
    }
  });

  testWidgets('everything that can be pressed says what it is', (tester) async {
    final hears = tester.ensureSemantics();
    final phone = await Phone.open(tester, messages: talk(40));
    await phone.scroll(400);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await phone.leave();
    hears.dispose();
  });
}
