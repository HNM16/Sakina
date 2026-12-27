// The parts every screen shares: the question in the middle of the screen, the
// circle of a person, a button as wide as its page, and the composer.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/dialog.dart';
import 'package:sakina/src/ui/person.dart';
import 'package:sakina/src/ui/sections/chats/chat_info_screen.dart';
import 'package:sakina/src/ui/sections/chats/chat_list_screen.dart';
import 'package:sakina/src/ui/sections/chats/chat_screen.dart';
import 'package:sakina/src/ui/sections/chats/chat_sheets.dart';
import 'package:sakina/src/ui/sections/profile/profile_screen.dart';

import 'support.dart';

final tg = words('tg');
final ru = words('ru');

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i += 1) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Widget profile() => ProfileScreen(
      selfId: 'me',
      selfName: '@umed',
      language: 'tg',
      onLanguageChanged: (_) async {},
      themeId: null,
      onThemeChanged: (_) async {},
      onSignOut: () {},
      unsentCount: () async => 12,
    );

/// A page with one button that asks about a large file.
Widget asksAboutFile() => Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => confirmLargeUpload(context, bytes: 30 << 20),
          child: const Text('ask'),
        ),
      ),
    );

void main() {
  setUpAll(loadFonts);

  // ------------------------------------------------------------ the question

  final questions = <String, (Widget Function(), Future<void> Function(WidgetTester))>{
    'starting a chat': (
      () => ChatListScreen(repository: FakeRepository(), media: FakeMedia()),
      (tester) async {
        await tester.tap(find.byType(FloatingActionButton));
        await settle(tester);
        await tester.tap(find.widgetWithText(ListTile, tg.t('conversations.new_chat')));
      },
    ),
    'joining a channel': (
      () => ChatListScreen(repository: FakeRepository(), media: FakeMedia()),
      (tester) async {
        await tester.tap(find.byType(FloatingActionButton));
        await settle(tester);
        await tester.ensureVisible(find.text(tg.t('join_channel')));
        await tester.tap(find.text(tg.t('join_channel')));
      },
    ),
    'a large file': (
      asksAboutFile,
      (tester) => tester.tap(find.text('ask')),
    ),
    'leaving': (
      () => ChatInfoScreen(repository: FakeRepository(), chatId: 'c1'),
      (tester) async {
        await tester.scrollUntilVisible(find.text(tg.t('people.leave.do')), 100,
            scrollable: find.byType(Scrollable).first);
        await tester.tap(find.text(tg.t('people.leave.do')));
      },
    ),
    'adding somebody': (
      () => ChatInfoScreen(
          repository: FakeRepository(chats: [chat(role: 'admin')]), chatId: 'c1'),
      (tester) => tester.tap(find.byType(FloatingActionButton)),
    ),
    'signing out': (
      profile,
      (tester) async {
        await tester.scrollUntilVisible(find.text(tg.t('you.sign_out')), 100,
            scrollable: find.byType(Scrollable).first);
        await tester.tap(find.text(tg.t('you.sign_out')));
      },
    ),
  };

  for (final MapEntry(key: name, value: (page, ask)) in questions.entries) {
    testWidgets('$name: the answers stand under each other, the way out last',
        (tester) async {
      phone(tester);
      await tester.pumpWidget(frame(page(), language: 'tg', textScale: 1.5));
      await settle(tester);
      await ask(tester);
      await settle(tester);

      final dialog = find.byType(SakinaDialog);
      expect(dialog, findsOneWidget);
      final paper = tester.getRect(
          find.descendant(of: dialog, matching: find.byType(Material)).first);
      final answers = find.descendant(
          of: dialog, matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));
      expect(answers, findsNWidgets(2));
      final first = tester.getRect(answers.first);
      final last = tester.getRect(answers.last);
      for (final answer in [first, last]) {
        expect(answer.left - paper.left, 20);
        expect(paper.right - answer.right, 20);
        expect(answer.height, greaterThanOrEqualTo(48));
      }
      expect(last.top - first.bottom, 8);
      expect(
        find.descendant(of: answers.last, matching: find.text(tg.t('kit.cancel'))),
        findsOneWidget,
      );

      // Read to the end, it is still all on the screen.
      expect(paper.top, greaterThanOrEqualTo(0));
      expect(paper.bottom, lessThanOrEqualTo(640));

      await tester.tap(answers.last);
      await settle(tester);
      expect(dialog, findsNothing);
    });
  }

  for (final (platform, size, language, scale, up) in [
    (TargetPlatform.android, const Size(320, 640), 'tg', 1.0, 320.0),
    (TargetPlatform.android, const Size(320, 640), 'ru', 1.5, 320.0),
    (TargetPlatform.iOS, const Size(375, 667), 'ru', 1.5, 336.0),
    (TargetPlatform.iOS, const Size(320, 640), 'tg', 1.5, 336.0),
    (TargetPlatform.android, const Size(393, 852), 'ru', 1.0, 320.0),
  ]) {
    testWidgets(
        'why a chat was not started is read over the keyboard '
        '(${size.width.round()}x${size.height.round()}, $language, $scale)',
        (tester) async {
      final l10n = words(language);
      phone(tester, size);
      final repository = FakeRepository(
        api: apiWith((_) async => refusal('bad_request')),
      );
      await tester.pumpWidget(frame(
        ChatListScreen(repository: repository, media: FakeMedia()),
        language: language,
        textScale: scale,
        platform: platform,
      ));
      await settle(tester);
      await tester.tap(find.byType(FloatingActionButton));
      await settle(tester);
      await tester.tap(find.widgetWithText(ListTile, l10n.t('conversations.new_chat')));
      await settle(tester);
      keyboard(tester, up);
      await settle(tester);

      final dialog = find.byType(SakinaDialog);
      final go = find.descendant(of: dialog, matching: find.byType(FilledButton));
      await tester.ensureVisible(go);
      await settle(tester);
      await tester.tap(go);
      await settle(tester);

      final why = find.byType(SakinaReason);
      expect(why, findsOneWidget);
      final at = tester.getRect(why);
      final view = tester.getRect(
          find.descendant(of: dialog, matching: find.byType(Scrollable)).first);
      expect(at.top, greaterThanOrEqualTo(view.top));
      expect(at.bottom, lessThanOrEqualTo(view.bottom));
      expect(at.bottom, lessThanOrEqualTo(size.height - up));
      expect(tester.takeException(), isNull);
      if (go.hitTestable().evaluate().isEmpty) {
        expect(tester.widget<Scrollbar>(find.byType(Scrollbar)).thumbVisibility, isTrue);
      }
    });
  }

  testWidgets('a question takes the time it is given, and none with less movement',
      (tester) async {
    phone(tester);
    Future<void> ask() async {
      await tester.tap(find.text('ask'));
      await tester.pump();
    }

    double seen() => tester
        .widget<FadeTransition>(find
            .ancestor(of: find.byType(SakinaDialog), matching: find.byType(FadeTransition))
            .first)
        .opacity
        .value;

    await tester.pumpWidget(frame(asksAboutFile()));
    await ask();
    await tester.pump(const Duration(milliseconds: 60));
    expect(seen(), inExclusiveRange(0, 1));
    await tester.pump(SakinaMotion.quick - const Duration(milliseconds: 60));
    expect(seen(), 1);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(frame(
      asksAboutFile(),
      around: (child) => Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child,
        ),
      ),
    ));
    await ask();
    await tester.pump();
    expect(seen(), 1);
  });

  // ------------------------------------------------------------ the person

  testWidgets('a person has one letter and one circle wherever they appear',
      (tester) async {
    phone(tester, const Size(400, 800));
    const umed = PublicUser(id: 'u9', displayName: '', username: 'umed');
    final api = apiWith((_) async => answer({
          'members': [
            {'id': 'u9', 'display_name': '', 'username': 'umed', 'role': 'member'},
          ],
          'total': 1,
        }));

    for (final (page, side) in [
      (
        ChatListScreen(
          repository: FakeRepository(
              chats: [chat(kind: 'direct', title: null, members: [me, umed])])
            ..names.clear(),
          media: FakeMedia(),
        ),
        52.0,
      ),
      (
        ChatInfoScreen(repository: FakeRepository(api: api), chatId: 'c1') as Widget,
        52.0,
      ),
      (profile(), 64.0),
    ]) {
      await tester.pumpWidget(frame(page, textScale: 1.5));
      await settle(tester);
      // The circle of a chat has a sign and no letter.
      final circle = find.byWidgetPredicate((w) => w is PersonCircle && w.glyph == null);
      expect(circle, findsOneWidget);
      expect(tester.getSize(circle), Size.square(side));
      final letter = find.descendant(of: circle, matching: find.byType(Text));
      expect(tester.widget<Text>(letter).data, 'U');
      expect(tester.widget<Text>(letter).style!.fontSize, side * .42);
      expect(tester.takeException(), isNull);
    }
  });

  test('the first letter of a name', () {
    expect(initialOf('  нозанин'), 'Н');
    expect(initialOf('@umed'), 'U');
    expect(initialOf('👨‍👩‍👧 Оила'), '👨‍👩‍👧');
    expect(initialOf(' '), '?');
  });

  // ------------------------------------------------------------ the pages

  testWidgets('the one button of a page is as wide as the page allows', (tester) async {
    phone(tester, const Size(400, 800));
    Future<double> widthOf(Widget page) async {
      await tester.pumpWidget(frame(page));
      await settle(tester);
      return tester.getSize(find.byType(FilledButton).first).width;
    }

    final margins = {
      'no chats yet': (
        ChatListScreen(
            key: UniqueKey(), repository: FakeRepository(chats: []), media: FakeMedia()),
        64.0,
      ),
      'the list did not come': (
        ChatListScreen(
            key: UniqueKey(),
            repository: FakeRepository(chats: [])..firstLoadFailed = true,
            media: FakeMedia()),
        64.0,
      ),
      'the history did not come': (
        ChatScreen(
            key: UniqueKey(),
            repository: FakeRepository()..history = HistoryState.failed,
            chatId: 'c1',
            media: FakeMedia()),
        32.0,
      ),
    };
    for (final MapEntry(key: name, value: (page, margin)) in margins.entries) {
      expect(await widthOf(page), 400 - margin, reason: name);
    }
  });

  testWidgets('the field of the composer stands out from the bar it is in',
      (tester) async {
    phone(tester, const Size(400, 800));
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(frame(
        ChatScreen(repository: FakeRepository(), chatId: 'c1', media: FakeMedia()),
        brightness: brightness,
      ));
      await settle(tester);
      final palette = brightness == Brightness.dark ? SakinaPalette.night : SakinaPalette.day;
      final field = tester.widget<InputDecorator>(find.byType(InputDecorator)).decoration;
      expect(field.filled, isTrue);
      expect(field.fillColor, palette.fieldBar);
    }
  });

  testWidgets('the time in a bubble grows as much as the words it follows',
      (tester) async {
    phone(tester, const Size(400, 800));
    Future<Size> time(double textScale) async {
      await tester.pumpWidget(frame(
        ChatScreen(
          key: UniqueKey(),
          repository: FakeRepository(messages: [text('Салом', at: noon)]),
          chatId: 'c1',
          media: FakeMedia(),
        ),
        textScale: textScale,
      ));
      await settle(tester);
      return tester.getRect(find.text('12:00')).size;
    }

    final plain = await time(1);
    final large = await time(1.5);
    expect(large.height, moreOrLessEquals(plain.height * 1.5, epsilon: 1));
    expect(large.width, moreOrLessEquals(plain.width * 1.5, epsilon: 1));
  });

  testWidgets('the menu of a member is 220 to 280 wide', (tester) async {
    phone(tester, const Size(400, 800));
    final api = apiWith((_) async => answer({
          'members': [
            {'id': 'u2', 'display_name': farrukh.displayName, 'role': 'member'},
          ],
          'total': 1,
        }));
    await tester.pumpWidget(frame(ChatInfoScreen(
        repository: FakeRepository(api: api, chats: [chat(role: 'owner')]),
        chatId: 'c1')));
    await settle(tester);
    await tester.tap(find.byTooltip(ru.t('people.more')));
    await settle(tester);
    final item = find.byType(PopupMenuItem<String>);
    expect(item, findsNWidgets(2));
    expect(tester.getSize(item.first).width, inInclusiveRange(220, 280));
  });

  testWidgets('no picture flies between the list and the conversation', (tester) async {
    phone(tester, const Size(400, 800));
    await tester.pumpWidget(
        frame(ChatListScreen(repository: FakeRepository(), media: FakeMedia())));
    await settle(tester);
    await tester.tap(find.text('Оила'));
    await settle(tester);
    final circles = find.byType(PersonCircle, skipOffstage: false);
    expect(circles, findsNWidgets(2));
    expect(find.ancestor(of: circles, matching: find.byType(Hero, skipOffstage: false)),
        findsNothing);
  });

  testWidgets('a new chat opens with what the server answered', (tester) async {
    phone(tester, const Size(400, 800));
    final asked = <String>[];
    final api = apiWith((request) async {
      asked.add('${request.method} ${request.url.path}');
      return answer({
        'id': 'c9',
        'kind': 'direct',
        'title': null,
        'last_seq': 0,
        'read_up_to_seq': 0,
        'members': [
          {'id': 'me', 'display_name': 'Ман'},
          {'id': 'u2', 'display_name': farrukh.displayName},
        ],
      }, 201);
    });
    final repository = FakeRepository(api: api);
    await tester.pumpWidget(
        frame(ChatListScreen(repository: repository, media: FakeMedia())));
    await settle(tester);
    await tester.tap(find.byType(FloatingActionButton));
    await settle(tester);
    await tester.tap(find.widgetWithText(ListTile, ru.t('conversations.new_chat')));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'u2');
    await tester.tap(find.widgetWithText(FilledButton, ru.t('continue')));
    await settle(tester);

    expect(asked, ['POST /v1/chats']);
    expect(repository.adopted, ['c9']);
    expect(repository.resyncs, 0);
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).chatId, 'c9');
  });

  testWidgets('somebody who comes only by invitation is named', (tester) async {
    phone(tester, const Size(400, 800));
    final api = apiWith((request) async => request.method == 'POST'
        ? answer({'added': <String>[], 'refused': ['u2']})
        : answer({'members': <Object>[], 'total': 0}));
    await tester.pumpWidget(frame(ChatInfoScreen(
        repository: FakeRepository(api: api, chats: [chat(role: 'admin')]),
        chatId: 'c1')));
    await settle(tester);
    await tester.tap(find.byType(FloatingActionButton));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'u2');
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    expect(find.text(ru.t('people.add.refused', {'name': farrukh.displayName})),
        findsOneWidget);
  });
}
