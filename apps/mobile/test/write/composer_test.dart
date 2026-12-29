// The field: what Send and the keyboard do, what is kept when the chat is left,
// answering, changing, the two limits, and a phone without a network.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/glass.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/sections/chats/write/composer.dart';

import '../bench.dart';
import 'support.dart';

final _field = find.descendant(of: find.byType(Composer), matching: find.byType(TextField));
final _send = find.descendant(of: find.byType(Composer), matching: find.byIcon(SakinaIcons.send));

String _text(WidgetTester tester) => tester.widget<TextField>(_field).controller!.text;

Finder _words(String words) => find.descendant(of: find.byType(Composer), matching: find.text(words));

/// Whether Send takes a press.
bool _sends(WidgetTester tester) => tester
    .getSemantics(find.ancestor(of: _send, matching: find.byType(Semantics)).first)
    .flagsCollection
    .isEnabled
    .toBoolOrNull() ?? false;

/// The newest message of [chat] that is one's own.
Message _last(Bench bench, String chat) => bench.scope.repository
    .messagesFor(chat)
    .lastWhere((message) => message.senderId == bench.scope.repository.selfId);

void main() {
  testWidgets('Send comes with the first letter that is not a space, and sends', (tester) async {
    final bench = await Bench.open(tester);
    final state = await talk(bench, 'Оча');
    final chat = chatNamed(bench, 'Оча');

    expect(_send, findsNothing);
    await tester.enterText(_field, '  \n ');
    await tester.pump();
    expect(_send, findsNothing);

    await tester.enterText(_field, ' С');
    await tester.pump();
    expect(_send, findsOneWidget);

    await tester.enterText(_field, 'Салом, Оча ');
    await tester.pump();
    await tester.tap(_send);
    await bench.wait(const Duration(seconds: 1));
    expect(_text(tester), isEmpty);
    expect(_send, findsNothing);
    expect(state.sent, hasLength(1));
    expect(_last(bench, chat).clientId, state.sent.single);
    expect(_last(bench, chat).text, 'Салом, Оча');
    await bench.close();
  });

  testWidgets('a hardware Enter sends, Shift and Enter does not', (tester) async {
    final bench = await Bench.open(tester);
    final state = await talk(bench, 'Оча');
    await tester.enterText(_field, 'Салом');
    await tester.pump();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await bench.wait(const Duration(milliseconds: 500));
    expect(state.sent, isEmpty);
    expect(_text(tester), startsWith('Салом'));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await bench.wait(const Duration(seconds: 1));
    expect(state.sent, hasLength(1));
    expect(_text(tester), isEmpty);
    await bench.close();
  });

  testWidgets('a draft and the message it answers come back when the chat is opened again',
      (tester) async {
    final bench = await Bench.open(tester);
    final state = await talk(bench, 'Оча');
    final chat = chatNamed(bench, 'Оча');
    final asked = bench.scope.repository
        .messagesFor(chat)
        .lastWhere((message) => message.text == 'Хайр писарам. Бобот пурсид, кай меоӣ');

    state.reply(asked);
    await bench.wait(const Duration(milliseconds: 300));
    expect(tester.widget<TextField>(_field).focusNode!.hasFocus, isTrue,
        reason: 'the cursor is in the field');
    await tester.enterText(_field, 'Рӯзи шанбе');
    await bench.wait(const Duration(seconds: 1));

    final draft = bench.scope.repository.draftOf(chat)!;
    expect(draft.text, 'Рӯзи шанбе');
    expect(draft.replyToSeq, asked.seq);

    await talk(bench, 'Оча');
    expect(_text(tester), 'Рӯзи шанбе');
    expect(_words(asked.text), findsOneWidget, reason: 'the answered message is over the field');

    // The answer goes with what was answered, and nothing of it is left.
    await tester.tap(_send);
    await bench.wait(const Duration(seconds: 1));
    expect(_last(bench, chat).replyToSeq, asked.seq);
    expect(_words(asked.text), findsNothing);
    expect(bench.scope.repository.draftOf(chat), isNull);
    await bench.close();
  });

  testWidgets('a draft kept before the chat was read finds its message once it is',
      (tester) async {
    final bench = await Bench.open(tester);
    final chat = chatNamed(bench, 'Оила');
    final repository = bench.scope.repository;
    await bench.done(repository.saveDraft(chat, 'Ман меоям', replyToSeq: 2));
    expect(repository.messageAt(chat, 2), isNull, reason: 'the chat has not been opened');

    await talk(bench, 'Оила');
    await bench.wait(const Duration(seconds: 2));
    expect(_text(tester), 'Ман меоям');
    expect(_words(repository.messageAt(chat, 2)!.text), findsOneWidget);
    expect(repository.draftOf(chat)!.replyToSeq, 2);
    await bench.close();
  });

  testWidgets('the cross leaves the answer and keeps the words', (tester) async {
    final bench = await Bench.open(tester);
    final state = await talk(bench, 'Оча');
    final chat = chatNamed(bench, 'Оча');
    final asked = bench.scope.repository.messagesFor(chat).last;
    state.reply(asked);
    await bench.wait(const Duration(milliseconds: 300));
    await tester.enterText(_field, 'Ҳа');
    await tester.pump();

    await tester.tap(find.byTooltip('Закрыть'));
    await bench.wait(const Duration(milliseconds: 500));
    expect(state.replyTo, isNull);
    expect(find.byTooltip('Закрыть'), findsNothing);
    expect(_text(tester), 'Ҳа');
    expect(bench.scope.repository.draftOf(chat)!.replyToSeq, isNull);
    await bench.close();
  });

  testWidgets('an iPhone has three pieces of glass in the row, and one under an answer',
      (tester) async {
    final bench = await Bench.open(tester, platform: TargetPlatform.iOS);
    final state = await talk(bench, 'Оча');
    final glass = find.descendant(of: find.byType(Composer), matching: find.byType(SakinaGlass));
    expect(glass, findsNWidgets(3));
    for (var i = 0; i < 3; i++) {
      expect(tester.getSize(glass.at(i)).height, 44);
    }
    state.reply(bench.scope.repository.messagesFor(chatNamed(bench, 'Оча')).last);
    await bench.wait(const Duration(milliseconds: 500));
    expect(glass, findsOneWidget);
    await bench.close();
  });

  testWidgets('changing puts the draft aside, sends only a change, and gives the draft back',
      (tester) async {
    final bench = await Bench.open(tester);
    final state = await talk(bench, 'Оча');
    final chat = chatNamed(bench, 'Оча');
    final repository = bench.scope.repository;
    await tester.enterText(_field, 'Ҳозир');
    await tester.pump();
    await tester.tap(_send);
    await bench.wait(const Duration(seconds: 2));
    final mine = _last(bench, chat);
    expect(mine.seq, isNotNull);

    await tester.enterText(_field, 'нав');
    await bench.wait(const Duration(milliseconds: 300));
    state.change(mine);
    await bench.wait(const Duration(milliseconds: 300));
    expect(_words('Изменить сообщение'), findsOneWidget);
    expect(_text(tester), 'Ҳозир');
    expect(find.descendant(of: find.byType(Composer), matching: find.byIcon(SakinaIcons.attach)),
        findsOneWidget);
    expect(_sends(tester), isFalse, reason: 'nothing is changed');

    await tester.enterText(_field, 'Ҳозир меоям');
    await tester.pump();
    expect(_sends(tester), isTrue);
    expect(repository.draftOf(chat)!.text, 'нав', reason: 'the draft is not written over');

    await tester.tap(_send);
    await bench.wait(const Duration(seconds: 2));
    expect(state.editing, isNull);
    expect(_text(tester), 'нав');
    expect(repository.messageAt(chat, mine.seq!)!.text, 'Ҳозир меоям');

    // Left with the cross, nothing is changed.
    state.change(repository.messageAt(chat, mine.seq!)!);
    await bench.wait(const Duration(milliseconds: 300));
    await tester.enterText(_field, 'дигар');
    await tester.tap(find.byTooltip('Закрыть'));
    await bench.wait(const Duration(milliseconds: 500));
    expect(_text(tester), 'нав');
    expect(repository.messageAt(chat, mine.seq!)!.text, 'Ҳозир меоям');
    await bench.close();
  });

  testWidgets('a change the server cannot take stays in the field', (tester) async {
    final bench = await Bench.open(tester);
    final state = await talk(bench, 'Оча');
    final chat = chatNamed(bench, 'Оча');
    await tester.enterText(_field, 'Ҳозир');
    await tester.pump();
    await tester.tap(_send);
    await bench.wait(const Duration(seconds: 2));
    state.change(_last(bench, chat));
    await bench.wait(const Duration(milliseconds: 300));
    await tester.enterText(_field, 'Ҳозир меоям');
    await bench.offline(true);
    await tester.tap(_send);
    final said = find.text(const L10n(Locale('ru')).t('app.problem_network'));
    for (var i = 0; i < 200 && said.evaluate().isEmpty; i++) {
      await bench.wait(const Duration(milliseconds: 100));
    }
    expect(said, findsOneWidget, reason: 'it says why');
    expect(state.editing, isNotNull);
    expect(_text(tester), 'Ҳозир меоям');
    await bench.close();
  });

  testWidgets('the letters that are left are counted, and nothing is cut', (tester) async {
    final bench = await Bench.open(tester);
    final state = await talk(bench, 'Оча');

    await tester.enterText(_field, 'а' * 3899);
    await tester.pump();
    expect(_words('Осталось знаков: 197'), findsNothing);
    await tester.enterText(_field, 'а' * 3900);
    await tester.pump();
    expect(_words('Осталось знаков: 196'), findsOneWidget);
    expect(_sends(tester), isTrue);

    // A sign of two units is counted as two, as the server counts it.
    await tester.enterText(_field, '${'а' * 4095}🌷');
    await tester.pump();
    expect(_text(tester).length, 4097, reason: 'nothing is cut');
    expect(find.textContaining('Лишних знаков: 1'), findsOneWidget);
    expect(_sends(tester), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await bench.wait(const Duration(milliseconds: 500));
    expect(state.sent, isEmpty);

    await tester.enterText(_field, 'а' * 4096);
    await tester.pump();
    expect(_words('Осталось знаков: 0'), findsOneWidget);
    expect(_sends(tester), isTrue);
    await bench.close();
  });

  testWidgets('without a network everything stays on and the message waits', (tester) async {
    final bench = await Bench.open(tester);
    final state = await talk(bench, 'Оча');
    final chat = chatNamed(bench, 'Оча');
    await bench.offline(true);
    await tester.enterText(_field, 'Мерасам');
    await tester.pump();
    expect(_sends(tester), isTrue);
    await tester.tap(_send);
    await bench.wait(const Duration(seconds: 1));
    expect(state.sent, hasLength(1));
    expect(_text(tester), isEmpty);
    expect(_last(bench, chat).state, MessageState.pending);
    await bench.close();
  });
}
