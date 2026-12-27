// Where a conversation stands: at its newest message when it opens and when the
// keyboard comes, and where the reader left it otherwise.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/sections/chats/chat_screen.dart';
import 'package:sakina/src/ui/sections/chats/conversation_list.dart';
import 'package:sakina/src/ui/sections/chats/swipe_to_reply.dart';

import 'support.dart';

const _long = 'Салом, дӯстон. Имрӯз аз бозор меваю сабзавот овардам, нон гарм аст, '
    'чой тайёр. Ҳама ба хона биёед, бегоҳ якҷоя менишинем ва дар бораи тӯй '
    'гап мезанем. Агар дертар оед, хабар диҳед, то ки интизор шавам.';

/// [count] messages, of which the last [long] have many lines.
List<Message> many(int count, {int long = 0, int from = 1}) => [
      for (var i = from; i < from + count; i += 1)
        text(
          i > from + count - 1 - long ? 'паёми $i. $_long $_long' : 'паёми $i.',
          seq: i,
          from: i.isEven ? 'me' : 'u1',
          clientId: 'm$i',
          at: noon.add(Duration(minutes: i)),
        ),
    ];

Finder message(int n) =>
    find.textContaining(RegExp('паёми $n\\.'), findRichText: true);

Finder get composer => find.byType(TextField);

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> open(
  WidgetTester tester,
  FakeRepository repository, {
  Size size = const Size(393, 852),
  double textScale = 1,
  String language = 'ru',
}) async {
  phone(tester, size);
  await tester.pumpWidget(frame(
    ChatScreen(repository: repository, chatId: 'c1', media: FakeMedia()),
    textScale: textScale,
    language: language,
  ));
  await settle(tester);
}

/// The whole of message [n] stands between the bar and the field.
void expectInView(WidgetTester tester, int n) {
  expect(message(n), findsOneWidget);
  final at = tester.getRect(message(n));
  expect(at.bottom, lessThanOrEqualTo(tester.getRect(composer).top));
  expect(at.bottom, greaterThan(tester.getRect(find.byType(AppBar)).bottom));
}

void main() {
  setUpAll(loadFonts);

  group('a chat opens at its newest message', () {
    testWidgets('when the last messages are longer than the others',
        (tester) async {
      await open(tester, FakeRepository(messages: many(100, long: 30)));
      expectInView(tester, 100);
    });

    testWidgets('and builds only what can be seen', (tester) async {
      final repository = FakeRepository();
      await open(tester, repository);
      final built = await builds(() async {
        repository.messages = many(500);
        await settle(tester);
      });
      expectInView(tester, 500);
      expect(built[ChatBubble], lessThan(60));
      expect(find.byType(ChatBubble, skipOffstage: false).evaluate().length,
          lessThan(40));
    });

    testWidgets('a short one stands at the field', (tester) async {
      await open(tester, FakeRepository(messages: many(2)));
      expectInView(tester, 2);
      expect(
        tester.getRect(composer).top - tester.getRect(message(2)).bottom,
        lessThan(60),
      );
    });
  });

  group('the keyboard', () {
    for (final (size, height) in [
      (const Size(393, 852), 336.0),
      (const Size(360, 780), 300.0),
      (const Size(320, 640), 320.0),
    ]) {
      testWidgets(
          'comes up under the newest message at ${size.width.round()}x${size.height.round()}',
          (tester) async {
        await open(tester, FakeRepository(messages: many(60)), size: size);
        for (var up = 0.0; up <= height; up += height / 8) {
          keyboard(tester, up);
          await tester.pump(const Duration(milliseconds: 8));
          expectInView(tester, 60);
        }
        for (var up = height; up >= 0; up -= height / 8) {
          keyboard(tester, up);
          await tester.pump(const Duration(milliseconds: 8));
          expectInView(tester, 60);
        }
      });
    }

    testWidgets('builds and lays out no message on its way', (tester) async {
      await open(tester, FakeRepository(messages: many(60)));
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      await settle(tester);

      final laidOut = <String>[];
      final print = debugPrint;
      late Map<Type, int> built;
      debugPrintLayouts = true;
      debugPrint = (line, {wrapWidth}) => laidOut.add('$line');
      try {
        built = await builds(() async {
          for (var up = 8.0; up <= 336; up += 8) {
            keyboard(tester, up);
            await tester.pump(const Duration(milliseconds: 8));
          }
        });
      } finally {
        debugPrintLayouts = false;
        debugPrint = print;
      }
      expect(built[ChatScreen], isNull);
      expect(built[ChatBubble], isNull);
      expect(built[TextField], isNull);
      expect(built[AppBar], isNull);
      // A message that comes into the room above or leaves it is not the rest.
      expect(laidOut.where((line) => line.contains('RenderParagraph')).length,
          lessThan(60));
    });
  });

  group('somebody who reads further up', () {
    Future<double> readUp(WidgetTester tester, FakeRepository repository) async {
      await open(tester, repository);
      await tester.drag(find.byType(ChatBubble).first, const Offset(0, 900));
      await settle(tester);
      expect(message(80), findsNothing);
      return tester.getRect(find.byType(ChatBubble).at(3)).top;
    }

    /// Where the fourth message on the screen stands, by its own words.
    (Finder, double) mark(WidgetTester tester) {
      final bubble = tester.widget<ChatBubble>(find.byType(ChatBubble).at(3));
      final finder = find.byWidgetPredicate((w) =>
          w is ChatBubble && w.message.clientId == bubble.message.clientId);
      return (finder, tester.getRect(finder).top);
    }

    testWidgets('stays there when a message comes', (tester) async {
      final repository = FakeRepository(messages: many(80));
      await readUp(tester, repository);
      final (held, top) = mark(tester);

      for (final count in [81, 85, 86]) {
        repository.messages = many(count, long: 2);
        await tester.pump();
        expect(tester.getRect(held).top, moreOrLessEquals(top, epsilon: .5));
        await settle(tester);
        expect(tester.getRect(held).top, moreOrLessEquals(top, epsilon: .5));
      }
    });

    testWidgets('stays there when what waited gets its place', (tester) async {
      final mine = text('аз ман',
          from: 'me', clientId: 'w', state: MessageState.pending,
          at: noon.add(const Duration(hours: 9)));
      final repository = FakeRepository(messages: [...many(80), mine]);
      await readUp(tester, repository);
      final (held, top) = mark(tester);

      repository.messages = [...many(90), mine];
      await tester.pump();
      expect(tester.getRect(held).top, moreOrLessEquals(top, epsilon: .5));
    });

    testWidgets('stays there when an older page comes', (tester) async {
      final repository = FakeRepository(messages: many(40, from: 41));
      await open(tester, repository);
      await tester.fling(find.byType(ConversationList), const Offset(0, 4000), 4000);
      await tester.pumpAndSettle();
      expect(message(41), findsOneWidget);
      final (held, top) = mark(tester);

      repository.older = many(40);
      await repository.loadOlderMessages('c1');
      await tester.pump();
      expect(tester.getRect(held).top, moreOrLessEquals(top, epsilon: .5));

      await tester.drag(find.byType(ConversationList), const Offset(0, 300));
      await settle(tester);
      expect(message(40), findsOneWidget);
    });

    /// Every fifth message has many lines.
    List<Message> mixed(int count) => [
          for (final message in many(count))
            message.seq! % 5 == 0
                ? text('${message.payload['text']} $_long',
                    seq: message.seq,
                    from: message.senderId,
                    clientId: message.clientId,
                    at: message.createdAt)
                : message,
        ];

    Future<void> go(WidgetTester tester, double way) async {
      await tester.drag(find.byType(ConversationList), Offset(0, way));
      await settle(tester);
    }

    /// Takes away each of [numbers] that cannot be seen, one after another.
    Future<void> withoutEachOf(
      WidgetTester tester,
      FakeRepository repository,
      Iterable<int> numbers,
    ) async {
      for (final n in numbers) {
        if (message(n).evaluate().isNotEmpty) continue;
        final held = find.byType(ChatBubble).first;
        final id = tester.widget<ChatBubble>(held).message.clientId;
        final bottom = tester.getRect(held).bottom;
        repository.messages = [
          for (final m in repository.messagesFor('c1'))
            if (m.clientId != 'm$n') m,
        ];
        for (var i = 0; i < 2; i += 1) {
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            tester
                .getRect(find.byWidgetPredicate(
                    (w) => w is ChatBubble && w.message.clientId == id))
                .bottom,
            moreOrLessEquals(bottom, epsilon: .5),
            reason: 'without $n',
          );
        }
      }
    }

    testWidgets('stays there when a message out of sight is taken away',
        (tester) async {
      final repository = FakeRepository(messages: mixed(120));
      await open(tester, repository);
      // A little up, where more comes in, down into it, and then far up.
      await go(tester, 600);
      repository.messages = mixed(150);
      await settle(tester);
      for (final way in [-500.0, -500.0, 600.0, 600.0, 600.0, 600.0, 600.0]) {
        await go(tester, way);
      }
      await withoutEachOf(
          tester, repository, [for (var n = 96; n < 120; n += 1) n]);
    });

    testWidgets('also where a very long one is the last that is seen',
        (tester) async {
      List<Message> all(int count) => [
            for (final message in mixed(count))
              message.seq! < 75
                  ? message
                  : text(
                      'паёми ${message.seq}. '
                      '${List.filled(message.seq == 75 ? 6 : 1, _long).join(' ')}',
                      seq: message.seq,
                      clientId: message.clientId,
                      at: message.createdAt),
          ];
      final repository = FakeRepository(messages: all(60));
      await open(tester, repository);
      await go(tester, 400);
      repository.messages = all(100);
      await settle(tester);
      // Down into what came, until the long one begins at the foot.
      while (message(75).evaluate().isEmpty ||
          tester.getRect(message(75)).top > 700) {
        await go(tester, -60);
      }
      await withoutEachOf(
          tester, repository, [for (var n = 60; n > 45; n -= 1) n]);
    });

    testWidgets('is not at the end while long ones are still to come',
        (tester) async {
      final repository = FakeRepository(messages: many(80));
      await open(tester, repository);
      await tester.drag(find.byType(ConversationList), const Offset(0, 620));
      await settle(tester);
      repository.messages = many(83, long: 2);
      await settle(tester);
      // In one step, as on a phone that is late with a frame.
      await tester.drag(find.byType(ConversationList), const Offset(0, -650));
      await settle(tester);
      expect(message(83), findsNothing);
      final (held, top) = mark(tester);
      repository.messages = [...many(83, long: 2), text('паёми 84.', seq: 84)];
      await settle(tester);
      expect(tester.getRect(held).top, moreOrLessEquals(top, epsilon: .5));
    });

    testWidgets('is brought the older page on the way up', (tester) async {
      final repository = FakeRepository(messages: many(40, from: 41))
        ..older = many(40);
      await open(tester, repository);
      expect(repository.older, isNotNull);
      await tester.fling(find.byType(ConversationList), const Offset(0, 4000), 4000);
      await tester.pumpAndSettle();
      expect(repository.older, isNull);
    });

    testWidgets('and is taken along again from the end', (tester) async {
      final repository = FakeRepository(messages: many(80));
      await readUp(tester, repository);
      repository.messages = many(84);
      await settle(tester);
      for (var i = 0; i < 6; i += 1) {
        await tester.drag(find.byType(ChatBubble).first, const Offset(0, -700));
        await tester.pump();
      }
      await settle(tester);
      expectInView(tester, 84);
      repository.messages = many(85);
      await settle(tester);
      expectInView(tester, 85);
      repository.messages = many(86, long: 1);
      await tester.pump();
      expectInView(tester, 86);
    });

    testWidgets('goes to the end with what they write', (tester) async {
      final repository = FakeRepository(messages: many(80));
      await readUp(tester, repository);
      repository.onSend = (payload, clientId) => repository.messages = [
            ...many(80),
            text('${payload['text']}',
                from: 'me', clientId: clientId, state: MessageState.pending),
          ];
      await tester.enterText(composer, 'паёми 81.');
      await tester.tap(find.byTooltip(words('ru').t('kit.send')));
      await settle(tester);
      expect(
        tester.getRect(find.byWidgetPredicate((w) =>
            w is ChatBubble && w.message.state == MessageState.pending)).bottom,
        lessThanOrEqualTo(tester.getRect(composer).top),
      );
    });
  });

  group('the field', () {
    for (final (language, up, reply) in [
      ('ru', 320.0, true),
      ('tg', 336.0, false),
      ('tg', 336.0, true),
      ('en', 320.0, true),
    ]) {
      testWidgets(
          'holds a long message in large letters over the keyboard '
          '($language, $up${reply ? ', in answer' : ''})', (tester) async {
        await open(
          tester,
          FakeRepository(messages: many(12)),
          size: narrow,
          textScale: 1.5,
          language: language,
        );
        final edge = FakeViewPadding(top: up == 336 ? 20 : 24);
        tester.view.padding = edge;
        tester.view.viewPadding = edge;
        await settle(tester);
        if (reply) {
          await tester.timedDrag(message(12), const Offset(-120, 0),
              const Duration(milliseconds: 300));
          await settle(tester);
          expect(find.byType(ReplyPreview), findsOneWidget);
        }
        keyboard(tester, up);
        await tester.pump();
        await tester.enterText(composer, '$_long $_long');
        await settle(tester);

        expect(tester.takeException(), isNull);
        final bar = tester.getRect(find.byType(AppBar)).bottom;
        final field = tester.getRect(composer);
        expect(field.bottom, lessThanOrEqualTo(640 - up));
        expect(field.top, greaterThan(bar + 24),
            reason: 'something of the conversation stays in view');
        expect(find.byTooltip(words(language).t('kit.send')).hitTestable(),
            findsOneWidget);
      });
    }
  });
}
