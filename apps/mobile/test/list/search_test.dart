// Search: what is found on the phone, and where a result leads.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/chats/list/chat_row.dart';
import 'package:sakina/src/ui/sections/chats/list/search_page.dart';
import 'package:sakina/src/ui/sections/chats/people/new_chat_page.dart';
import 'package:sakina/src/ui/sections/chats/people/person_page.dart';

import '../bench.dart';
import '../fakes.dart' show words;
import 'support.dart';

final ru = words('ru');

Finder said(String key, [Map<String, Object>? vars]) =>
    find.text(ru.t(key, vars ?? const {}), findRichText: true);

/// The chats whose messages are among the results, from the top down.
List<String> results(WidgetTester tester) => [
      for (final row in tester.widgetList<ListChatRow>(find.byType(ListChatRow)))
        row.data.id,
    ];

/// The bench with the histories of a few chats on the phone and the search open.
Future<Bench> openSearch(WidgetTester tester, {String? chat}) async {
  final bench = await Bench.open(tester);
  for (final key in ['oila', 'zarina', 'ocha']) {
    await opened(bench, key);
  }
  await bench.show(
    SearchPage(scope: bench.scope, chatId: chat == null ? null : chatId(chat)),
  );
  return bench;
}

Future<void> type(Bench bench, String words) async {
  await bench.tester.enterText(find.byType(TextField), words);
  await bench.wait(const Duration(milliseconds: 600));
}

void main() {
  test('what was looked for is found in the line it was found in', () {
    TextRange? at(String line, String asked) => findFolded(line, asked);
    String? part(String line, String asked) => at(line, asked)?.textInside(line);

    expect(part('Ба бобо гӯед', 'бобо'), 'бобо');
    // Tajik written on a Russian keyboard, and the other way about.
    expect(part('Сӯҳбати имрӯза', 'сухбат'), 'Сӯҳбат');
    expect(part('сухбат', 'сӯҳбат'), 'сухбат');
    // A mark written after its letter stays with it.
    expect(part('ру\u0304з', 'рӯ'), 'ру\u0304');
    // Two words that do not stand together: the first of them.
    expect(part('нон ва об', 'об нон'), 'об');
    expect(at('салом', 'хайр'), isNull);
  });

  testWidgets('opens with the field ready and the chats opened lately',
      (tester) async {
    final bench = await openSearch(tester);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus,
      isTrue,
    );
    expect(said('conversations.recent'), findsOneWidget);
    for (final name in ['Оча', 'Зарина Раҳимова', 'Оила']) {
      expect(find.text(name), findsOneWidget);
    }
    await bench.close();
  });

  testWidgets('waits for the last letter, then finds chats and messages',
      (tester) async {
    final bench = await openSearch(tester);
    await tester.enterText(find.byType(TextField), 'бобо');
    await bench.wait(const Duration(milliseconds: 100));
    expect(said('conversations.messages'), findsNothing);
    await bench.wait(const Duration(milliseconds: 500));
    expect(said('conversations.people_chats'), findsOneWidget);
    expect(said('conversations.messages'), findsOneWidget);
    expect(find.text('Бобоҷон'), findsOneWidget);
    expect(
      results(tester).toSet(),
      containsAll([chatId('ocha'), chatId('oila')]),
    );

    // Somebody there is no chat with yet is a person, with a page.
    await tester.tap(find.text('Бобоҷон'));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(PersonPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await bench.wait(const Duration(seconds: 1));

    // A result opens its chat at the message that was found.
    final wanted = (await bench.done(bench.scope.repository.search('бобо')))
        .messages
        .first;
    await tester.tap(find.byType(ListChatRow).first);
    await bench.wait(const Duration(seconds: 1));
    final page =
        tester.widget<ConversationPage>(find.byType(ConversationPage));
    expect(page.chatId, wanted.chatId);
    expect(page.seq, wanted.seq);
    expect(wanted.seq, isNotNull);

    // The words are still there when one comes back.
    await tester.binding.handlePopRoute();
    await bench.wait(const Duration(seconds: 1));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'бобо',
    );
    expect(said('conversations.messages'), findsOneWidget);
    await bench.close();
  });

  testWidgets('in one chat finds only that chat, and can look everywhere',
      (tester) async {
    final bench = await openSearch(tester, chat: 'oila');
    await type(bench, 'бобо');
    expect(results(tester), isNotEmpty);
    expect(said('conversations.people_chats'), findsNothing);
    final here = (await bench.done(
      bench.scope.repository.search('бобо', chatId: chatId('oila')),
    ))
        .messages;
    expect(find.byType(ListChatRow), findsNWidgets(here.length));
    // The row says who wrote it, not the name of the chat.
    expect(find.text('Оила'), findsNothing);

    await type(bench, 'пурсид');
    expect(said('conversations.none_here_body'), findsOneWidget);
    await tester.tap(said('conversations.search_all'));
    await bench.wait(const Duration(seconds: 1));
    expect(results(tester), contains(chatId('ocha')));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'пурсид',
    );
    await bench.close();
  });

  testWidgets('one\'s own words in a chat stand beside one\'s own face',
      (tester) async {
    final bench = await openSearch(tester, chat: 'oila');
    final repository = bench.scope.repository;
    final mine = repository
        .messagesFor(chatId('oila'))
        .lastWhere((message) => message.seq != null && message.senderId == repository.selfId && message.text.isNotEmpty);
    await type(bench, mine.text);
    final row = find.byWidgetPredicate(
        (widget) => widget is ListChatRow && widget.data.name == ru.t('conversations.you'));
    final face = tester.widget<SakinaFace>(
        find.descendant(of: row.first, matching: find.byType(SakinaFace)));
    expect(face.id, repository.selfId);
    expect(face.name, repository.nameOf(repository.selfId));
    expect(face.name, isNot(ru.t('conversations.you')));
    await bench.close();
  });

  testWidgets('says when nothing is found, and leads to finding a person',
      (tester) async {
    final bench = await openSearch(tester);
    await type(bench, 'самолёт');
    expect(said('conversations.none_title', {'q': 'самолёт'}), findsOneWidget);
    expect(said('conversations.none_body'), findsOneWidget);
    await tester.tap(said('conversations.find_person'));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(NewChatPage), findsOneWidget);
    // With what was typed, and looked for: nobody here is called that.
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller!.text,
      'самолёт',
    );
    expect(said('people.new.none_title', {'q': 'самолёт'}), findsOneWidget);
    await bench.close();
  });

  testWidgets('a whole @name that was searched for is asked of the server there',
      (tester) async {
    final bench = await openSearch(tester);
    await type(bench, '@qzxwvj');
    await tester.tap(said('conversations.find_person'));
    // Before the pause is over, the page says it is looking.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(said('people.new.looking', {'handle': 'qzxwvj'}), findsOneWidget);
    await bench.wait(const Duration(seconds: 2));
    expect(said('people.new.looking', {'handle': 'qzxwvj'}), findsNothing);
    await bench.close();
  });

  testWidgets('brings more as one scrolls', (tester) async {
    final bench = await Bench.open(tester);
    // Written without a network: they are on the phone at once.
    await bench.offline(true);
    for (var i = 0; i < 70; i += 1) {
      await bench.done(
        bench.scope.repository.sendText(chatId('brigada'), 'кирпич $i'),
      );
    }
    await bench.show(SearchPage(scope: bench.scope, chatId: chatId('brigada')));
    await type(bench, 'кирпич');

    final oldest = find.textContaining(RegExp(r'кирпич 0$'), findRichText: true);
    final list = find.byType(Scrollable).first;
    for (var i = 0; i < 30 && oldest.evaluate().isEmpty; i += 1) {
      await tester.drag(list, const Offset(0, -600));
      await bench.wait(const Duration(milliseconds: 300));
    }
    expect(oldest, findsOneWidget);
    await bench.close();
  });
}
