// The screens of Chats, Profile and signing in on the narrowest phone, in
// Tajik, with text at 1.5, night and day: nothing overflows and every control
// is at least 48 high.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/photo_store.dart';
import 'package:sakina/src/session.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/token_vault.dart';
import 'package:sakina/src/ui/auth/auth_screen.dart';
import 'package:sakina/src/ui/sections/chats/chat_info_screen.dart';
import 'package:sakina/src/ui/sections/chats/chat_list_screen.dart';
import 'package:sakina/src/ui/sections/chats/chat_screen.dart';
import 'package:sakina/src/ui/sections/chats/create_chat_screen.dart';
import 'package:sakina/src/ui/sections/profile/profile_section.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const longName = 'Муҳаммадҷон Ҳакимзодаи Қӯрғонтеппагӣ';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i += 1) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// What stands in an empty field is there to its last word.
void isWhole(WidgetTester tester, String hint) {
  final words = tester.renderObject<RenderParagraph>(find.descendant(
    of: find.text(hint),
    matching: find.byType(RichText),
  ));
  expect(words.didExceedMaxLines, isFalse, reason: hint);
}

/// Every control on the screen that a finger or a screen reader can press.
void everyControlIsHighEnough(WidgetTester tester, String where) {
  final screenOf =
      Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
  // What a list shows of a row that is half out of it is not the row's height.
  final lists = [
    for (final element in find.byType(Scrollable).evaluate())
      if ((element.widget as Scrollable).axisDirection == AxisDirection.down)
        tester.getRect(find.byElementPredicate((e) => e == element)),
  ];
  bool cut(Rect rect) => lists.any((list) =>
      list.overlaps(rect) &&
      (rect.top <= list.top + 0.5 || rect.bottom >= list.bottom - 0.5));

  void visit(SemanticsNode node, Matrix4 toRoot) {
    final here = node.transform == null
        ? toRoot
        : toRoot.multiplied(node.transform!);
    final data = node.getSemanticsData();
    final pressed = data.hasAction(SemanticsAction.tap) ||
        data.hasAction(SemanticsAction.longPress);
    if (pressed && !node.isMergedIntoParent && !node.isInvisible) {
      final rect = MatrixUtils.transformRect(here, node.rect);
      // A row cut by the edge of the screen is measured when it is scrolled to.
      final whole = rect.top > screenOf.top + 1 &&
          rect.bottom < screenOf.bottom - 1;
      if (whole && (rect.height >= 48 - 0.01 || !cut(rect))) {
        expect(rect.height, greaterThanOrEqualTo(48 - 0.01),
            reason: '$where: "${data.label}${data.tooltip}" $rect');
      }
    }
    node.visitChildren((child) {
      visit(child, here);
      return true;
    });
  }

  visit(RendererBinding.instance.renderViews.first.owner!.semanticsOwner!
          .rootSemanticsNode!,
      Matrix4.identity());
}

void main() {
  final tg = words('tg');
  setUpAll(loadFonts);

  final people = [
    me,
    const PublicUser(id: 'u1', displayName: longName, username: 'muhammad'),
    const PublicUser(id: 'u2', displayName: 'Ғуломалӣ Ӯлмасов'),
  ];

  List<Message> everyKind() => [
        service('chat_created', {'title': 'Оила'}),
        service('member_added', {'first': 'u2', 'count': '1'}),
        service('member_removed', {'user_id': 'u2'}),
        service('title_changed', {'title': longName}),
        text('Салом! Имрӯз соати чанд меоед? Ман дар хона интизорам.',
            seq: 101),
        text('https://example.tj/ягон/суроғаи/хеле/дарози/бе/фосила/якбора',
            from: 'u2'),
        text('Ҷавоб ба савол', from: 'u2', replyTo: 101),
        text('Ҷавоб ба паёми нестшуда', replyTo: 9999),
        attachment('image', caption: 'Акс аз тӯй'),
        attachment('video'),
        attachment('file',
            name: 'ҳуҷҷати_хеле_дарози_бе_фосила_барои_санҷиш.pdf'),
        text('Ман меоям', from: 'me', seq: 201),
        text('Ҷавоби ман', from: 'me', replyTo: 101),
        attachment('file', from: 'me'),
        attachment('image', from: 'me'),
        text('Ҳанӯз меравад', from: 'me', state: MessageState.pending),
        text('Нарафт', from: 'me', state: MessageState.failed),
      ];

  FakeRepository full({ApiClient? api, String role = 'owner'}) =>
      FakeRepository(
        api: api,
        messages: everyKind(),
        chats: [
          chat(
            title: 'Оилаи калони Ҳакимзодаҳо аз Қӯрғонтеппа',
            role: role,
            members: people,
            memberCount: 21,
            unread: 124,
            username: 'oila_kalon',
            description: 'Гурӯҳ барои ҳамаи хешу табори мо. ' * 3,
            lastMessage: service('member_added', {'first': 'u2', 'count': '1'}),
          ),
          chat(
            id: 'c2',
            kind: 'direct',
            title: null,
            members: [me, people[1]],
            lastMessage: text('Салом, чӣ хел шумо? Корҳо нағз?'),
          ),
          chat(id: 'c3', kind: 'channel', title: longName, canPost: false),
        ],
      )
        ..names['u1'] = longName
        ..names['u2'] = 'Ғуломалӣ Ӯлмасов';

  for (final brightness in Brightness.values) {
    Widget framed(Widget home) => frame(home,
        language: 'tg', brightness: brightness, textScale: 1.5);
    final light = brightness.name;

    testWidgets('the chat list and its sheets, $light', (tester) async {
      final handle = tester.ensureSemantics();
      phone(tester);
      final repository = full();
      await tester.pumpWidget(framed(
          ChatListScreen(repository: repository, media: FakeMedia())));
      await settle(tester);
      everyControlIsHighEnough(tester, 'list');

      await tester.tap(find.byType(FloatingActionButton));
      await settle(tester);
      everyControlIsHighEnough(tester, 'new chat sheet');
      await tester.tap(find.widgetWithText(ListTile, tg.t('conversations.new_chat')));
      await settle(tester);
      everyControlIsHighEnough(tester, 'direct chat dialog');
      isWhole(tester, tg.t('peer_id_hint'));
      await tester.tap(find.text(tg.t('kit.cancel')));
      await settle(tester);
      await tester.tap(find.byType(FloatingActionButton));
      await settle(tester);
      await tester.ensureVisible(find.text(tg.t('join_channel')));
      await settle(tester);
      await tester.tap(find.text(tg.t('join_channel')));
      await settle(tester);
      everyControlIsHighEnough(tester, 'join dialog');
      handle.dispose();
    });

    testWidgets('the chat list in its other states, $light', (tester) async {
      final handle = tester.ensureSemantics();
      phone(tester);
      for (final repository in [
        FakeRepository(chats: [])..firstLoadFailed = true,
        FakeRepository(chats: [])..loading = true,
        FakeRepository(chats: []),
        full()..connection = SocketStatus.disconnected,
        full()
          ..mustUpdate = true
          ..connection = SocketStatus.mustUpdate,
      ]) {
        await tester.pumpWidget(framed(ChatListScreen(
            key: UniqueKey(), repository: repository, media: FakeMedia())));
        await settle(tester);
        everyControlIsHighEnough(tester, 'list state');
      }
      handle.dispose();
    });

    testWidgets('a group chat with every kind of message, $light',
        (tester) async {
      final handle = tester.ensureSemantics();
      // Tall, so that every message is laid out.
      for (final size in [const Size(320, 4200), narrow]) {
        phone(tester, size);
        await tester.pumpWidget(framed(ChatScreen(
            key: UniqueKey(),
            repository: full(),
            chatId: 'c1',
            media: FakeMedia()..fails = true)));
        await settle(tester);
        everyControlIsHighEnough(tester, 'chat $size');
      }

      phone(tester, const Size(320, 4200));
      await tester.pumpWidget(framed(ChatScreen(
          key: UniqueKey(),
          repository: full(),
          chatId: 'c1',
          media: FakeMedia()..fails = true)));
      await settle(tester);
      for (final icon in [
        Icons.image_outlined,
        Icons.play_circle_outline,
        Icons.insert_drive_file_outlined,
      ]) {
        await tester.tap(find.byIcon(icon).first);
        await settle(tester);
      }
      everyControlIsHighEnough(tester, 'failed downloads');

      phone(tester);
      await settle(tester);
      // The newest message, which is at the foot of the list.
      final newest = find.textContaining('Нарафт', findRichText: true);
      await settle(tester);
      await tester.longPress(newest.first);
      await settle(tester);
      expect(find.text(tg.t('conversations.delete')), findsOneWidget);
      everyControlIsHighEnough(tester, 'message menu');
      handle.dispose();
    });

    testWidgets('replying, attaching and a history that did not come, $light',
        (tester) async {
      final handle = tester.ensureSemantics();
      phone(tester);
      await tester.pumpWidget(framed(ChatScreen(
          repository: FakeRepository(messages: [
            text('Паёми хеле дароз барои иқтибос ' * 4, seq: 1),
          ])
            ..history = HistoryState.failed,
          chatId: 'c1',
          media: FakeMedia())));
      await settle(tester);
      await tester.longPress(
          find.textContaining('Паёми хеле', findRichText: true).first);
      await settle(tester);
      await tester.tap(find.text(tg.t('kit.reply')));
      await settle(tester);
      everyControlIsHighEnough(tester, 'replying');
      await tester.tap(find.byTooltip(tg.t('kit.attach')));
      await settle(tester);
      everyControlIsHighEnough(tester, 'attach sheet');

      await tester.pumpWidget(framed(ChatScreen(
          key: UniqueKey(),
          repository: FakeRepository()..history = HistoryState.failed,
          chatId: 'c1',
          media: FakeMedia())));
      await settle(tester);
      everyControlIsHighEnough(tester, 'nothing came');
      handle.dispose();
    });

    testWidgets('the info page, $light', (tester) async {
      final handle = tester.ensureSemantics();
      phone(tester);
      final api = apiWith((_) async => answer({
            'members': [
              for (final (i, person) in people.indexed)
                {
                  'id': person.id,
                  'display_name': person.displayName,
                  'role': ['owner', 'admin', 'member'][i],
                },
            ],
            'total': 21,
          }));
      await tester.pumpWidget(framed(
          ChatInfoScreen(repository: full(api: api), chatId: 'c1')));
      await settle(tester);
      everyControlIsHighEnough(tester, 'info');

      await tester.scrollUntilVisible(find.text(tg.t('people.leave.do')), 200,
          scrollable: find.byType(Scrollable).first);
      await settle(tester);
      everyControlIsHighEnough(tester, 'info, foot');
      await tester.tap(find.text(tg.t('people.leave.do')));
      await settle(tester);
      everyControlIsHighEnough(tester, 'leave question');
      handle.dispose();
    });

    for (final kind in ['group', 'channel']) {
      testWidgets('the form for a new $kind, $light', (tester) async {
        final handle = tester.ensureSemantics();
        phone(tester);
        await tester.pumpWidget(framed(CreateChatScreen(
            api: apiWith((_) async => refusal('network')),
            kind: kind,
            selfId: 'me')));
        await settle(tester);
        everyControlIsHighEnough(tester, kind);
        await tester.scrollUntilVisible(find.text(tg.t('add_by_id')), 100,
            scrollable: find.byType(Scrollable).first);
        isWhole(tester, tg.t('add_by_id'));
        await tester.enterText(find.byType(TextField).first, longName);
        await settle(tester);
        await tester.scrollUntilVisible(find.byType(FilledButton), 200,
            scrollable: find.byType(Scrollable).first);
        await settle(tester);
        await tester.tap(find.byType(FilledButton));
        await settle(tester);
        everyControlIsHighEnough(tester, '$kind, refused');
        handle.dispose();
      });
    }

    testWidgets('the profile and its sheets, $light', (tester) async {
      final handle = tester.ensureSemantics();
      phone(tester);
      await tester.pumpWidget(framed(Builder(
        builder: (context) => const ProfileSection().build(
          context,
          SectionScope(
            repository: FakeRepository()..unsent = 12,
            media: FakeMedia(),
            selfName: longName,
            language: 'tg',
            onLanguageChanged: (_) async {},
            themeId: null,
            onThemeChanged: (_) async {},
            onSignOut: () {},
            photos: PhotoStore(silentApi()),
            onTextSizeChanged: (_) async {},
          ),
        ),
      )));
      await settle(tester);
      everyControlIsHighEnough(tester, 'profile');

      for (final row in ['you.language', 'you.theme']) {
        await tester.ensureVisible(find.text(tg.t(row)));
        await settle(tester);
        await tester.tap(find.text(tg.t(row)));
        await settle(tester);
        everyControlIsHighEnough(tester, '$row sheet');
        await tester.tapAt(const Offset(10, 10));
        await settle(tester);
      }

      await tester.ensureVisible(find.text(tg.t('you.sign_out')));
      await settle(tester);
      everyControlIsHighEnough(tester, 'profile, foot');
      await tester.tap(find.text(tg.t('you.sign_out')));
      await settle(tester);
      everyControlIsHighEnough(tester, 'sign out question');
      handle.dispose();
    });

    testWidgets('every step of signing in, $light', (tester) async {
      final handle = tester.ensureSemantics();
      phone(tester);
      SharedPreferences.setMockInitialValues({});
      final session = await Session.load(vault: MemoryTokenVault());
      final api = apiWith((request) async =>
          request.url.path.endsWith('/request')
              ? answer(const {'resend_after': 60})
              : refusal('forbidden', 403, {'invite': 'required'}));
      await tester.pumpWidget(framed(AuthScreen(
        api: api,
        session: session,
        onSignedIn: () {},
        onLanguageChanged: session.setLanguage,
        ended: const ApiException('unauthorized', '',
            status: 401, details: {'reason': 'expired'}),
      )));
      await settle(tester);
      everyControlIsHighEnough(tester, 'language');

      Future<void> press(Finder finder) async {
        await tester.ensureVisible(finder);
        await settle(tester);
        await tester.tap(finder);
        await settle(tester);
      }

      await press(find.text('Тоҷикӣ'));
      everyControlIsHighEnough(tester, 'address');
      await tester.enterText(find.byType(TextField), 'нодуруст');
      await press(find.byType(FilledButton));
      everyControlIsHighEnough(tester, 'address refused');
      await tester.enterText(
          find.byType(TextField), 'muhammadjon.hakimzoda@example.tj');
      await press(find.byType(FilledButton));
      everyControlIsHighEnough(tester, 'code');
      await tester.enterText(find.byType(TextField), '123456');
      await press(find.byType(FilledButton));
      expect(find.byType(TextField), findsNWidgets(2));
      everyControlIsHighEnough(tester, 'invitation');
      for (var i = 0; i < 61; i += 1) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.ensureVisible(find.text(tg.t('arrival.code.again')));
      await settle(tester);
      everyControlIsHighEnough(tester, 'code again');
      handle.dispose();
    });
  }
}
