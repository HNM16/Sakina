// Passing messages on: whom they may go to, and what goes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/chats/list/forward_sheet.dart';

import '../bench.dart';
import '../fakes.dart' show words;
import 'support.dart';

final ru = words('ru');

Finder said(String key, [Map<String, Object>? vars]) =>
    find.text(ru.t(key, vars ?? const {}), findRichText: true);

Finder choice(String name) => find.byWidgetPredicate(
      (widget) => widget is SakinaCheckRow && widget.title == name,
    );

SakinaButton button(WidgetTester tester, String key) =>
    tester.widget<SakinaButton>(find.byWidgetPredicate(
      (widget) => widget is SakinaButton && widget.label == ru.t(key),
    ));

Message lastOf(Bench bench, String key) => bench.scope.repository.chats
    .firstWhere((chat) => chat.id == chatId(key))
    .lastMessage!;

/// Asks for whom to send [messages] to, over the list.
Future<void> ask(Bench bench, List<Message> messages) async {
  forwardMessages(bench.tester.element(page), bench.scope, messages).ignore();
  await bench.wait(const Duration(seconds: 1));
}

void main() {
  testWidgets('offers only chats one may write in, and nothing until one is '
      'chosen', (tester) async {
    final bench = await Bench.open(tester);
    await change(bench, 'umed', archived: true);
    await ask(bench, [lastOf(bench, 'ocha')]);

    expect(said('conversations.forward'), findsOneWidget);
    expect(choice('Оила'), findsOneWidget);
    // A channel where only its owner writes, and a chat put aside.
    expect(choice('Маҳаллаи Гулистон'), findsNothing);
    expect(choice('Умед Каримов'), findsNothing);
    expect(button(tester, 'conversations.choose_whom').onPressed, isNull);

    await tester.tap(choice('Оила'));
    await bench.wait(const Duration(milliseconds: 500));
    expect(button(tester, 'kit.send').onPressed, isNotNull);
    expect(said('conversations.to_names', {'names': 'Оила'}), findsOneWidget);
    await tester.tap(choice('Оила'));
    await bench.wait(const Duration(milliseconds: 500));
    expect(button(tester, 'conversations.choose_whom').onPressed, isNull);
    await bench.close();
  });

  testWidgets('to three chats makes three messages of their own',
      (tester) async {
    final bench = await Bench.open(tester);
    final original = lastOf(bench, 'ocha');
    await ask(bench, [original]);
    for (final name in ['Оила', 'Зарина Раҳимова', 'Бригада Химки']) {
      await tester.ensureVisible(choice(name));
      await tester.tap(choice(name));
      await bench.wait(const Duration(milliseconds: 300));
    }
    await tester.tap(said('kit.send'));
    await bench.wait(const Duration(seconds: 2));

    expect(said('conversations.sent_many', {'n': 3}), findsOneWidget);
    expect(said('conversations.forward'), findsNothing);
    final sent = [
      for (final key in ['oila', 'zarina', 'brigada']) lastOf(bench, key),
    ];
    for (final message in sent) {
      expect(message.senderId, bench.scope.repository.selfId);
      expect(message.type, original.type);
      expect(message.caption, original.caption);
      expect(message.state, isNot(MessageState.failed));
    }
    expect({for (final message in sent) message.clientId}, hasLength(3));
    await bench.close();
  });

  testWidgets('the field narrows the chats, and several messages keep their '
      'order', (tester) async {
    final bench = await Bench.open(tester);
    Future<List<Message>> textsOf(String key) async {
      await bench.done(bench.scope.repository.openChat(chatId(key)));
      await bench.wait(const Duration(seconds: 1));
      final list = [
        for (final message in bench.scope.repository.messagesFor(chatId(key)))
          if (message.type == 'text' && !message.deleted) message,
      ];
      bench.scope.repository.closeChat(chatId(key));
      return list;
    }

    final all = await textsOf('oila');
    final messages = all.sublist(all.length - 2);
    await ask(bench, messages);

    await tester.enterText(find.byType(TextField), 'zzz');
    await bench.wait(const Duration(milliseconds: 500));
    expect(find.byType(SakinaCheckRow), findsNothing);
    expect(said('conversations.no_such_chat'), findsOneWidget);
    // By the name of the person too.
    await tester.enterText(find.byType(TextField), 'zarina_rah');
    await bench.wait(const Duration(milliseconds: 500));
    expect(find.byType(SakinaCheckRow), findsOneWidget);

    await tester.tap(choice('Зарина Раҳимова'));
    await bench.wait(const Duration(milliseconds: 300));
    await tester.tap(said('kit.send'));
    await bench.wait(const Duration(seconds: 2));
    expect(
      said('conversations.sent_one', {'name': 'Зарина Раҳимова'}),
      findsOneWidget,
    );
    final there = await textsOf('zarina');
    expect(
      [for (final message in there.sublist(there.length - 2)) message.text],
      [for (final message in messages) message.text],
    );
    await bench.close();
  });
}
