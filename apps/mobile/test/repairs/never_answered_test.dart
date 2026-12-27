import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/session.dart';
import 'package:sakina/src/token_vault.dart';
import 'package:sakina/src/ui/auth/auth_screen.dart';
import 'package:sakina/src/ui/sections/chats/chat_info_screen.dart';
import 'package:sakina/src/ui/sections/chats/chat_list_screen.dart';
import 'package:sakina/src/ui/sections/chats/create_chat_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i += 1) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// Longer than the client waits for an answer.
Future<void> giveUp(WidgetTester tester) async {
  await tester.pump(ApiClient.patience + const Duration(seconds: 1));
  await settle(tester);
}

/// Answers the reading of members; everything else is never answered.
ApiClient readOnly() => apiWith((request) {
      if (request.method != 'GET') return Completer<http.Response>().future;
      return Future.value(answer(const {
        'members': [
          {'id': 'me', 'display_name': 'Ман', 'role': 'owner'},
          {'id': 'u1', 'display_name': 'Нозанин', 'role': 'member'},
        ],
        'total': 2,
      }));
    });

void main() {
  final ru = words('ru');
  final sentence = ru.problem(const ApiException('timeout', ''));
  setUpAll(loadFonts);

  bool enabled(WidgetTester tester, Finder button) =>
      tester.widget<ButtonStyleButton>(button).onPressed != null;

  testWidgets('asking for a code and checking it come back', (tester) async {
    var answers = false;
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final session = await Session.load(vault: MemoryTokenVault());
    phone(tester, const Size(400, 900));
    await tester.pumpWidget(frame(AuthScreen(
      api: apiWith((_) => answers
          ? Future.value(answer(const {'resend_after': 60}))
          : Completer<http.Response>().future),
      session: session,
      onSignedIn: () {},
      onLanguageChanged: session.setLanguage,
    )));
    await settle(tester);

    await tester.enterText(find.byType(TextField), 'a@example.tj');
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    await giveUp(tester);
    expect(find.text(sentence), findsOneWidget);
    expect(enabled(tester, find.byType(FilledButton)), isTrue);

    answers = true;
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    answers = false;
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    await giveUp(tester);
    expect(find.text(sentence), findsOneWidget);
    expect(enabled(tester, find.byType(FilledButton)), isTrue);
  });

  testWidgets('joining a channel and starting a chat come back',
      (tester) async {
    phone(tester, const Size(400, 800));
    await tester.pumpWidget(frame(ChatListScreen(
        repository: FakeRepository(api: silentApi(), chats: []),
        media: FakeMedia())));
    await settle(tester);

    for (final (row, typed, button) in [
      ('join_channel', 'dushanbe', 'join_channel'),
      ('conversations.new_chat', 'id', 'continue'),
    ]) {
      await tester.tap(find.byType(FloatingActionButton));
      await settle(tester);
      await tester.tap(find.widgetWithText(ListTile, ru.t(row)));
      await settle(tester);
      await tester.enterText(find.byType(TextField), typed);
      await tester.tap(find.widgetWithText(FilledButton, ru.t(button)));
      await tester.pump();
      await giveUp(tester);

      expect(find.text(sentence), findsOneWidget, reason: row);
      expect(enabled(tester, find.widgetWithText(FilledButton, ru.t(button))),
          isTrue,
          reason: row);
      // The sheet the dialog was opened from closes with it.
      await tester.tap(find.text(ru.t('kit.cancel')));
      await settle(tester);
    }
  });

  testWidgets('creating comes back', (tester) async {
    phone(tester, const Size(400, 900));
    await tester.pumpWidget(frame(
        CreateChatScreen(api: silentApi(), kind: 'channel', selfId: 'me')));
    await tester.enterText(find.byType(TextField).first, 'Ном');
    await settle(tester);
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await giveUp(tester);

    expect(find.text(sentence), findsWidgets);
    expect(enabled(tester, find.byType(FilledButton)), isTrue);
  });

  testWidgets('the members list, its actions and leaving come back',
      (tester) async {
    phone(tester, const Size(400, 900));
    await tester.pumpWidget(frame(ChatInfoScreen(
        repository: FakeRepository(api: silentApi()), chatId: 'c1')));
    await tester.pump();
    await giveUp(tester);
    expect(find.text(sentence), findsOneWidget);
    expect(find.text(ru.t('kit.retry')), findsOneWidget);

    await tester.pumpWidget(frame(ChatInfoScreen(
        key: UniqueKey(),
        repository: FakeRepository(
            api: readOnly(), chats: [chat(role: 'owner')]),
        chatId: 'c1')));
    await settle(tester);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await settle(tester);
    await tester.tap(find.text(ru.t('people.person.make_admin')));
    await tester.pump();
    await giveUp(tester);
    expect(find.text(sentence), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await settle(tester);

    await tester.tap(find.text(ru.t('people.leave.do')));
    await settle(tester);
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(ru.t('people.leave.do'))));
    await tester.pump();
    await giveUp(tester);
    expect(find.text(sentence), findsOneWidget);
    expect(find.text(ru.t('people.leave.do')), findsOneWidget);
  });
}
