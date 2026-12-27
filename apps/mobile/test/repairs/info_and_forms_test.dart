
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/sections/chats/chat_avatar.dart';
import 'package:sakina/src/ui/sections/chats/chat_info_screen.dart';
import 'package:sakina/src/ui/sections/chats/chat_list_screen.dart';
import 'package:sakina/src/ui/sections/chats/create_chat_screen.dart';

import 'support.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i += 1) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

const members = {
  'members': [
    {'id': 'me', 'display_name': 'Ман', 'role': 'owner'},
    {'id': 'u1', 'display_name': 'Нозанин', 'role': 'member'},
  ],
  'total': 3,
};

/// Lists the members, and answers everything else with [change].
ApiClient server(
  List<String> asked, {
  http.Response Function()? change,
}) =>
    apiWith((request) async {
      asked.add('${request.method} ${request.url.path}');
      if (request.method == 'GET') return answer(members);
      return change?.call() ?? answer(const <String, Object>{});
    });

Finder inDialog(String words) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(words));

Future<void> openInfo(WidgetTester tester, FakeRepository repository) async {
  phone(tester, const Size(400, 900));
  await tester.pumpWidget(frame(Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => Navigator.of(context).push(SakinaPageRoute<void>(
          builder: (_) =>
              ChatInfoScreen(repository: repository, chatId: 'c1'),
        )),
        child: const Text('open'),
      ),
    ),
  )));
  await tester.tap(find.text('open'));
  await settle(tester);
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  group('4 roles, removing and leaving', () {
    testWidgets('each has its own words', (tester) async {
      final repository = FakeRepository(
        api: server([]),
        chats: [chat(role: 'owner')],
      );
      await openInfo(tester, repository);

      await tester.tap(find.byType(PopupMenuButton<String>));
      await settle(tester);
      expect(find.text(ru.t('people.person.make_admin')), findsOneWidget);
      expect(find.text(ru.t('people.person.remove')), findsOneWidget);
    });

    testWidgets('leaving a group asks first, and cancel stays', (tester) async {
      final asked = <String>[];
      final repository = FakeRepository(api: server(asked), chats: [chat()]);
      await openInfo(tester, repository);

      await tester.tap(find.text(ru.t('people.leave.do')));
      await settle(tester);
      expect(
          find.text(ru.t('people.leave.group_title', {'name': 'Оила'})),
          findsOneWidget);
      expect(find.text(ru.t('people.leave.group_body')), findsOneWidget);

      await tester.tap(find.text(ru.t('kit.cancel')));
      await settle(tester);
      expect(asked.where((a) => a.startsWith('DELETE')), isEmpty);
      expect(find.byType(ChatInfoScreen), findsOneWidget);
    });

    testWidgets('"you left" is said once the server has agreed',
        (tester) async {
      final asked = <String>[];
      final repository = FakeRepository(api: server(asked), chats: [chat()]);
      await openInfo(tester, repository);

      await tester.tap(find.text(ru.t('people.leave.do')));
      await settle(tester);
      await tester.tap(inDialog(ru.t('people.leave.do')));
      await settle(tester);

      expect(asked.where((a) => a.startsWith('DELETE')), hasLength(1));
      expect(find.text(ru.t('people.leave.left', {'name': 'Оила'})),
          findsOneWidget);
      expect(find.byType(ChatInfoScreen), findsNothing);
    });

    testWidgets('and not when it refused', (tester) async {
      final repository = FakeRepository(
        api: server([], change: () => refusal('forbidden', 403)),
        chats: [chat()],
      );
      await openInfo(tester, repository);

      await tester.tap(find.text(ru.t('people.leave.do')));
      await settle(tester);
      await tester.tap(inDialog(ru.t('people.leave.do')));
      await settle(tester);

      expect(find.text(ru.t('people.leave.left', {'name': 'Оила'})),
          findsNothing);
      expect(find.byType(ChatInfoScreen), findsOneWidget);
      expect(
          find.text(ru.problem(const ApiException('forbidden', '', status: 403))),
          findsOneWidget);
    });
  });

  testWidgets('27 the members are counted in the words the number takes',
      (tester) async {
    await openInfo(
        tester, FakeRepository(api: server([]), chats: [chat()]));
    expect(find.text(ru.n('people.n.members', 3)), findsOneWidget);
  });

  testWidgets('the page of a chat shows the picture of that chat', (tester) async {
    await openInfo(tester, FakeRepository(api: server([]), chats: [chat()]));
    final picture = tester.widget<ChatAvatar>(find.byType(ChatAvatar).first);
    expect((picture.chat.id, picture.size), ('c1', 96));
    expect(find.byType(ChorkhonaMark), findsNothing);
  });

  group('a group whose answer was lost', () {
    late List<Map<String, dynamic>> chats;
    late List<String> asked;
    late int lost;

    Map<String, dynamic> room(String id, {String role = 'owner'}) => {
          'id': id,
          'kind': 'channel',
          'title': 'Ном',
          'role': role,
          'last_seq': 0,
          'read_up_to_seq': 0,
          'member_count': 1,
          'members': const <Object>[],
        };

    ApiClient api() => apiWith((request) async {
          asked.add('${request.method} ${request.url.path}');
          if (request.method == 'GET') return answer({'chats': chats});
          chats.add(room('c${chats.length}'));
          if (lost-- > 0) throw http.ClientException('no road');
          return answer(chats.last);
        });

    Future<List<ChatSummary?>> make(WidgetTester tester) async {
      phone(tester, const Size(400, 900));
      final made = <ChatSummary?>[];
      final known = [ChatSummary.fromJson(room('c0'))];
      await tester.pumpWidget(frame(Builder(
        builder: (context) => TextButton(
          onPressed: () async => made.add(await Navigator.of(context)
              .push(SakinaPageRoute<ChatSummary>(
                  builder: (_) => CreateChatScreen(
                      api: api(), kind: 'channel', selfId: 'me', known: () => known)))),
          child: const Text('open'),
        ),
      )));
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, 'Ном');
      await settle(tester);
      await tester.tap(find.text(ru.t('create')));
      await settle(tester);
      return made;
    }

    setUp(() {
      asked = [];
      chats = [room('c0')];
    });

    testWidgets('is found by the second try, and not made twice', (tester) async {
      lost = 1;
      final made = await make(tester);
      expect(made, isEmpty);
      await tester.tap(find.text(ru.t('create')));
      await settle(tester);
      expect(made.single!.id, 'c1');
      expect(asked, ['POST /v1/chats', 'GET /v1/chats']);
    });

    testWidgets('is made when it was not there', (tester) async {
      lost = 1;
      final made = await make(tester);
      chats.removeLast();
      await tester.tap(find.text(ru.t('create')));
      await settle(tester);
      expect(made.single!.id, 'c1');
      expect(asked, ['POST /v1/chats', 'GET /v1/chats', 'POST /v1/chats']);
    });

    testWidgets('is one request when the answer came', (tester) async {
      lost = 0;
      final made = await make(tester);
      expect(made.single!.id, 'c1');
      expect(asked, ['POST /v1/chats']);
    });
  });

  testWidgets('30 a channel says it is private once', (tester) async {
    phone(tester, const Size(400, 900));
    await tester.pumpWidget(frame(
        CreateChatScreen(api: silentApi(), kind: 'channel', selfId: 'me')));
    await settle(tester);

    expect(find.text(ru.t('channel_private_note')), findsOneWidget);
  });

  testWidgets('29 the way back from the form is named in Tajik',
      (tester) async {
    phone(tester, const Size(400, 900));
    await tester.pumpWidget(frame(Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context).push(SakinaPageRoute<void>(
            builder: (_) => CreateChatScreen(
                api: silentApi(), kind: 'group', selfId: 'me'),
          )),
          child: const Text('open'),
        ),
      ),
    ), language: 'tg'));
    await tester.tap(find.text('open'));
    await settle(tester);

    expect(find.byTooltip(words('tg').t('kit.back')), findsOneWidget);
    // The way back with the app's own words, not the system's button.
    expect(find.byType(BackButton), findsNothing);
  });

  group('3 with no network', () {
    ApiClient offline() =>
        apiWith((_) async => throw http.ClientException('no road'));
    final sentence = ru.problem(const ApiException('network', ''));

    testWidgets('creating says so and the button comes back', (tester) async {
      phone(tester, const Size(400, 900));
      await tester.pumpWidget(frame(
          CreateChatScreen(api: offline(), kind: 'channel', selfId: 'me')));
      await tester.enterText(find.byType(TextField).first, 'Ном');
      await settle(tester);
      await tester.tap(find.text(ru.t('create')));
      await settle(tester);

      expect(find.text(sentence), findsWidgets);
      expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNotNull);
    });

    testWidgets('joining and starting a chat say so', (tester) async {
      phone(tester, const Size(400, 900));
      final repository = FakeRepository(api: offline(), chats: []);
      await tester.pumpWidget(frame(
          ChatListScreen(repository: repository, media: FakeMedia())));
      await settle(tester);

      await tester.tap(find.byType(FloatingActionButton));
      await settle(tester);
      await tester.tap(find.text(ru.t('join_channel')));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'dushanbe');
      await tester.tap(find.widgetWithText(FilledButton, ru.t('join_channel')));
      await settle(tester);
      expect(find.text(sentence), findsOneWidget);

      await tester.tap(find.text(ru.t('kit.cancel')));
      await settle(tester);
      await tester.tap(find.byType(FloatingActionButton));
      await settle(tester);
      await tester.tap(find.widgetWithText(ListTile, ru.t('conversations.new_chat')));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'id');
      await tester.tap(find.widgetWithText(FilledButton, ru.t('continue')));
      await settle(tester);
      expect(find.text(sentence), findsOneWidget);
    });
  });
}
