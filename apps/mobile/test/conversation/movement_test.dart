/// What a phone has to do while something moves: nothing is built and nothing
/// is laid out, and a change to one message is a change to one row. Counted on
/// a computer; how long a frame takes on a phone is not measured here.
library;

import 'dart:async';

import 'package:flutter/material.dart' show TargetPlatform, TextField;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/ui/sections/chats/conversation/message_row.dart';
import 'package:sakina/src/ui/sections/chats/conversation_list.dart';
import 'package:sakina/src/ui/sections/chats/send_button.dart';
import 'package:sakina/src/ui/sections/chats/write/composer.dart';

import 'support.dart';

const _frame = Duration(milliseconds: 8);

/// Which render objects are laid out while [body] runs.
Future<List<String>> _laidOut(Future<void> Function() body) async {
  final lines = <String>[];
  final print = debugPrint;
  debugPrintLayouts = true;
  debugPrint = (line, {wrapWidth}) => lines.add('$line');
  try {
    await body();
  } finally {
    debugPrintLayouts = false;
    debugPrint = print;
  }
  return lines;
}

int _words(List<String> laidOut) =>
    laidOut.where((line) => line.contains('RenderParagraph')).length;

void _keyboard(WidgetTester tester, double height) =>
    tester.view.viewInsets = FakeViewPadding(bottom: height);

double _end(WidgetTester tester) => tester.getBottomLeft(find.byType(ConversationList)).dy;

/// The list, however long, with one long message now and then.
List<Message> _mixed(int count) => [
      for (final message in talk(count))
        message.seq! % 5 == 0
            ? said(
                '№${message.seq} ${'Салом, дӯстон. Имрӯз аз бозор меваю сабзавот овардам. ' * 5}',
                seq: message.seq,
                from: message.senderId,
                at: message.createdAt,
              )
            : message,
    ];

void main() {
  setUpAll(loadFonts);

  testWidgets('of 5000 messages only those near the screen are built', (tester) async {
    final phone = await Phone.open(tester, messages: talk(5000));
    expect(rowOf(5000), findsOneWidget);
    expect(find.byType(MessageRow, skipOffstage: false).evaluate().length, lessThan(40));

    // A screen further only the rows that come in are built.
    phone.position.jumpTo(2000);
    await tester.pumpAndSettle();
    final built = await builds(() async {
      for (var step = 1; step <= 60; step++) {
        phone.position.jumpTo(2000 + step * 10.0);
        await tester.pump(_frame);
      }
    });
    expect(built[MessageRow], lessThan(20));
    expect(built[ConversationList], isNull);
    expect(built[Composer], isNull);
    await phone.leave();
  });

  testWidgets('a message that changes is one row that is built', (tester) async {
    final messages = talk(40);
    final phone = await Phone.open(tester, messages: messages);
    final built = await builds(() async {
      phone.told.tell(messages: [
        for (final message in messages)
          message.seq == 38 ? said('дигар', from: 'me', seq: 38, at: message.createdAt, editedAt: noon) : message,
      ]);
      await tester.pump();
    });
    expect(built[MessageRow], 1);

    // Somebody writes, somebody else reads: no row at all, then those whose
    // ticks change.
    final typing = await builds(() async {
      phone.told
        ..typing = ['u1']
        ..tell();
      await tester.pump();
    });
    expect(typing[MessageRow], isNull);
    final read = await builds(() async {
      phone.told.tell(chat: chatOf(othersReadUpToSeq: 34));
      await tester.pump();
    });
    expect(
      read[MessageRow],
      find.byType(MessageRow, skipOffstage: false).evaluate().where((row) {
        final message = (row.widget as MessageRow).facts.message;
        return message.senderId == 'me' && message.seq! <= 34;
      }).length,
    );
    await phone.leave();
  });

  testWidgets('nothing is built or laid out while a message is pulled', (tester) async {
    final phone = await Phone.open(tester, messages: talk(40));
    final gesture = await tester.startGesture(tester.getCenter(bubbleOf(39)));
    await gesture.moveBy(const Offset(-30, 0));
    await tester.pump(_frame);
    late Map<Type, int> built;
    final laidOut = await _laidOut(() async {
      built = await builds(() async {
        for (var step = 0; step < 6; step++) {
          await gesture.moveBy(const Offset(-3, 0));
          await tester.pump(_frame);
        }
      });
    });
    expect(built, isEmpty);
    expect(laidOut, isEmpty);
    await gesture.moveBy(const Offset(40, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.widget<Composer>(find.byType(Composer)).replyTo, isNull);
    await phone.leave();
  });

  testWidgets('one\'s own rises as one block, and nothing is laid out on its way',
      (tester) async {
    final messages = talk(40);
    final phone = await Phone.open(tester, messages: messages);
    final before = tester.getTopLeft(rowOf(40)).dy;
    phone.told.tell(messages: [...messages, said('рафтам', from: 'me', id: 'w')]);
    await tester.pump();
    // It begins where the end was: nothing has jumped.
    expect(tester.getTopLeft(rowOf(40)).dy, moreOrLessEquals(before, epsilon: .01));
    await tester.pump(_frame);

    late Map<Type, int> built;
    final gaps = <double>{};
    var last = double.infinity;
    final laidOut = await _laidOut(() async {
      built = await builds(() async {
        for (var step = 0; step < 6; step++) {
          await tester.pump(_frame);
          final old = tester.getBottomLeft(rowOf(40)).dy;
          gaps.add((tester.getTopLeft(rowOf('w')).dy - old).roundToDouble());
          expect(old, lessThan(last));
          last = old;
        }
      });
    });
    expect(gaps, hasLength(1));
    expect(built, isEmpty);
    // The list puts its rows somewhere else, as it does under a finger. Nothing
    // that is in it is measured.
    expect(
      laidOut.where((line) => !line.contains('RenderViewport') && !line.contains('RenderSliver')),
      isEmpty,
    );
    await tester.pump(SakinaMotion.rise);
    await tester.pump();
    expect(_end(tester) - tester.getBottomLeft(rowOf('w')).dy, 8);
    await phone.leave();
  });

  testWidgets('it is just there where movement is not wanted', (tester) async {
    final phone = await Phone.open(tester, messages: talk(40), still: true);
    phone.told.tell(messages: [...talk(40), said('рафтам', from: 'me', id: 'w')]);
    await tester.pump();
    await tester.pump();
    expect(_end(tester) - tester.getBottomLeft(rowOf('w')).dy, 8);
    await phone.leave();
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
        final phone = await Phone.open(tester, messages: _mixed(60), size: size);
        for (final way in [1, -1]) {
          for (var step = 0; step <= 8; step++) {
            final up = height / 8 * (way > 0 ? step : 8 - step);
            _keyboard(tester, up);
            await tester.pump(_frame);
            final last = tester.getRect(rowOf(60));
            expect(last.bottom, lessThanOrEqualTo(size.height - up));
            expect(last.bottom, greaterThan(size.height - up - 100));
          }
        }
        await phone.leave();
      });
    }

    for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets(
          'and what is written in many lines, in a chat with new messages: '
          '${platform.name}', (tester) async {
        final chat = chatOf(unread: 3, lastSeq: 21, readUpToSeq: 18);
        final phone = await Phone.open(
          tester,
          platform: platform,
          chat: chat,
          messages: _mixed(21),
        );
        double over() =>
            tester.getRect(find.byType(TextField)).top - tester.getRect(rowOf(21)).bottom;
        expect(find.text('Новые сообщения', skipOffstage: false), findsOneWidget);
        await phone.scroll(-2000);
        final rest = over();
        expect(rest, inInclusiveRange(8, 30));
        for (final up in [80.0, 200.0, 336.0]) {
          _keyboard(tester, up);
          await tester.pump(_frame);
          expect(over(), moreOrLessEquals(rest, epsilon: 1));
        }
        final field = tester.getSize(find.byType(TextField)).height;
        for (final words in ['як\nду\nсе\nчор', 'як\nду', '']) {
          await tester.enterText(find.byType(TextField), words);
          await tester.pumpAndSettle();
          expect(over(), moreOrLessEquals(rest, epsilon: 1), reason: words);
        }
        expect(tester.getSize(find.byType(TextField)).height, field);
        await phone.leave();
      });
    }

    testWidgets('leaves room for a long message in large letters, and for Send', (tester) async {
      for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
        const size = Size(320, 568);
        final phone = await Phone.open(
          tester,
          platform: platform,
          messages: _mixed(21),
          size: size,
          text: 1.5,
        );
        _keyboard(tester, 260);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'дароз ' * 60);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final field = tester.getRect(find.byType(TextField));
        final send = tester.getRect(find.byType(SendButton));
        expect(field.top, greaterThanOrEqualTo(56), reason: '$platform');
        expect(field.bottom, lessThanOrEqualTo(size.height - 260), reason: '$platform');
        expect(send.bottom, lessThanOrEqualTo(size.height - 260), reason: '$platform');
        expect(find.byType(SendButton).hitTestable(), findsOneWidget);
        _keyboard(tester, 0);
        await phone.leave();
      }
    });

    testWidgets('builds and lays out no message on its way', (tester) async {
      final phone = await Phone.open(tester, messages: talk(60));
      tester.view.viewPadding = const FakeViewPadding(bottom: 34);
      await tester.pumpAndSettle();
      late Map<Type, int> built;
      final laidOut = await _laidOut(() async {
        built = await builds(() async {
          for (var up = 8.0; up <= 336; up += 8) {
            _keyboard(tester, up);
            await tester.pump(_frame);
          }
        });
      });
      expect(built[MessageRow], isNull);
      expect(_words(laidOut), 0);
      await phone.leave();
    });
  });

  group('somebody who reads further up stays there', () {
    /// Where a message in the middle of the screen stands.
    (Finder, double) mark(WidgetTester tester) {
      final list = tester.getRect(find.byType(ConversationList));
      final rows = [
        for (final element in find.byType(MessageRow).evaluate())
          (element.widget as MessageRow).facts.message.clientId,
      ];
      for (final id in rows) {
        final at = tester.getRect(rowOf(id));
        if (at.contains(list.center) || at.top > list.top + 100 && at.bottom < list.bottom) {
          return (rowOf(id), at.bottom);
        }
      }
      throw StateError('nothing in the middle');
    }

    void expectHeld(WidgetTester tester, (Finder, double) mark, [String? reason]) => expect(
          tester.getRect(mark.$1).bottom,
          moreOrLessEquals(mark.$2, epsilon: .5),
          reason: reason,
        );

    testWidgets('when what waited gets its place', (tester) async {
      final mine = said('аз ман', from: 'me', id: 'w');
      final phone = await Phone.open(
        tester,
        messages: [..._mixed(80), mine],
        settle: false,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.drag(find.byType(ConversationList), const Offset(0, 900));
      await tester.pump(const Duration(seconds: 1));
      final held = mark(tester);
      phone.told.tell(messages: [..._mixed(90), mine]);
      await tester.pump();
      expectHeld(tester, held);
      await tester.pump(const Duration(seconds: 1));
      expectHeld(tester, held);
      await phone.leave();
    });

    testWidgets('when one that cannot be seen is taken away', (tester) async {
      final phone = await Phone.open(tester, messages: _mixed(120));
      await phone.scroll(600);
      phone.told.tell(messages: _mixed(150));
      await tester.pumpAndSettle();
      for (final way in [-500.0, -500.0, 600.0, 600.0, 600.0, 600.0, 600.0]) {
        await phone.scroll(way);
      }
      final held = mark(tester);
      var taken = 0;
      for (var seq = 90; seq <= 150; seq++) {
        if (rowOf(seq).evaluate().isNotEmpty) continue;
        phone.told.tell(messages: [
          for (final message in phone.told.messagesFor(chatId))
            if (message.seq != seq) message,
        ]);
        await tester.pump(_frame);
        expectHeld(tester, held, 'without $seq');
        await tester.pump(_frame);
        expectHeld(tester, held, 'without $seq');
        taken++;
      }
      expect(taken, greaterThan(30));
      await phone.leave();
    });

    testWidgets('and is taken along again from the end', (tester) async {
      final phone = await Phone.open(tester, messages: talk(80));
      await phone.scroll(900);
      phone.told.tell(messages: talk(84));
      await tester.pumpAndSettle();
      for (var time = 0; time < 6; time++) {
        await phone.scroll(-700);
      }
      expect(_end(tester) - tester.getBottomLeft(rowOf(84)).dy, 8);
      phone.told.tell(messages: _mixed(85));
      await tester.pumpAndSettle();
      expect(_end(tester) - tester.getBottomLeft(rowOf(85)).dy, 8);
      await phone.leave();
    });

    testWidgets('until they write themselves', (tester) async {
      final phone = await Phone.open(tester, messages: talk(80));
      await phone.scroll(900);
      expect(rowOf(80).hitTestable(), findsNothing);
      unawaited(phone.told.sendPayload(chatId, const {'type': 'text', 'text': 'рафтам'}));
      tester.widget<Composer>(find.byType(Composer)).onSent('w');
      phone.told.tell(messages: [...talk(80), said('рафтам', from: 'me', id: 'w')]);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(_end(tester) - tester.getBottomLeft(rowOf('w')).dy, 8);
      await phone.leave();
    });
  });
}
