// Every page on the narrowest phone, in Tajik, with large letters and names of
// 64 letters: nothing overflows, what can be pressed is large enough and has
// words, and a choice says whether it is chosen.
import 'package:flutter/material.dart';
import 'dart:ui' show CheckedState;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/sections/chats/people/add_people_page.dart';
import 'package:sakina/src/ui/sections/chats/people/channel_page.dart';
import 'package:sakina/src/ui/sections/chats/people/invite_page.dart';
import 'package:sakina/src/ui/sections/chats/people/make_group_page.dart';
import 'package:sakina/src/ui/sections/chats/people/new_chat_page.dart';
import 'package:sakina/src/ui/sections/chats/people/person_page.dart';
import 'package:sakina/src/ui/sections/chats/people/report_sheet.dart';
import 'package:sakina/src/ui/sections/chats/people/room_form_page.dart';
import 'package:sakina/src/ui/sections/chats/people/room_page.dart';
import 'package:sakina/src/ui/sections/section.dart';

import '../data/support.dart' show answer;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

const long = 'Абдуқодиршоҳҳисомиддинзодаи Муҳаммадраҳимҷонмирзоалиевичҳо Ғӣӯ';

FakeServer world() {
  final people = [
    member(me, 'owner', name: long),
    member(zarina, 'admin', name: long, username: 'a_very_long_name_of_32_letters_x'),
    member(bobo, 'member', name: long),
  ];
  final server = FakeServer()
    ..chats = [
      room('c1', title: long, role: 'owner', about: long, members: [
        user(me, name: long),
        user(zarina, name: long),
        user(bobo, name: long),
      ]),
      room('c3', kind: 'channel', title: long, username: 'a_very_long_name_of_32_letters_x'),
      direct('c2', zarina, long),
    ];
  server.onRequest = (request) => switch (request.url.path) {
        '/v1/chats/c1/members' => answer({'members': people, 'total': 3}),
        '/v1/chats/c3/members' => answer({'members': people, 'total': 3}),
        '/v1/people/bobo' =>
          answer({'id': bobo, 'display_name': long, 'about': '$long $long'}),
        '/v1/auth/invites' => answer({
            'invites': [
              {'code': 'TEST2345', 'remaining_uses': 5, 'note': null, 'created_at': 1},
            ],
          }),
        _ => null,
      };
  return server;
}

class _Report extends StatelessWidget {
  const _Report(this.scope);

  final SectionScope scope;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: TextButton(
          onPressed: () => showReport(
            context,
            scope,
            target: const ReportTarget.person(zarina),
            name: long,
          ),
          child: const Text('ask'),
        ),
      );
}

final _pages = <String, Widget Function(SectionScope)>{
  'new chat': (scope) => NewChatPage(scope: scope),
  'person': (scope) => PersonPage(scope: scope, personId: bobo, roomId: 'c1'),
  'group': (scope) => RoomPage(scope: scope, chatId: 'c1'),
  'channel one reads': (scope) => RoomPage(scope: scope, chatId: 'c3'),
  'channel one is not in': (scope) => ChannelPage(
        scope: scope,
        card: const ChannelCard(
          id: 'k1',
          username: 'a_very_long_name_of_32_letters_x',
          title: long,
          description: long,
          memberCount: 1234567,
        ),
      ),
  'add': (scope) => AddPeoplePage(scope: scope, chatId: 'c3', refused: const [bobo]),
  'new group': (scope) => MakeGroupPage(
        scope: scope,
        draft: GroupDraft()
          ..people.addAll([zarina, bobo])
          ..name.text = long,
      ),
  'new channel': (scope) => RoomFormPage.newChannel(scope: scope),
  'change group': (scope) => RoomFormPage.edit(scope: scope, chatId: 'c1'),
  'invite': (scope) => InvitePage(scope: scope),
  'report': _Report.new,
};

void main() {
  setUpAll(loadFonts);
  useTestDatabases();

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final name in ['add', 'channel one is not in']) {
      dataTest('$name: the foot shows where the list under it ends, ${platform.name}',
          (tester) async {
        final page = await openPhone(tester, world(), platform: platform);
        await page.open(_pages[name]!);
        final foot = find.byType(SakinaFoot);
        final bar = SakinaPalette.of(tester.element(foot)).bar;
        expect(
          find.descendant(
            of: foot,
            matching: find.byWidgetPredicate((one) => one is ColoredBox && one.color == bar),
          ),
          // On an iPhone the page thickens there by itself.
          platform == TargetPlatform.android ? findsOneWidget : findsNothing,
        );
      });
    }
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final MapEntry(key: name, value: build) in _pages.entries) {
      dataTest('$name, 320 wide, Tajik, large, ${platform.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        final page = await openPhone(
          tester,
          world(),
          language: 'tg',
          size: const Size(320, 640),
          text: 1.5,
          platform: platform,
        );
        await page.open(build);
        if (name == 'report') await page.tap(find.text('ask'));

        // Down to the end, so that every row is laid out.
        for (var turns = 0; turns < 6; turns++) {
          final lists = find.byType(Scrollable).hitTestable();
          if (lists.evaluate().isEmpty) break;
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await tester.drag(lists.first, const Offset(0, -400), warnIfMissed: false);
          await page.wait();
        }
        await expectLater(
          tester,
          meetsGuideline(
            platform == TargetPlatform.iOS
                ? iOSTapTargetGuideline
                : androidTapTargetGuideline,
          ),
        );
        expect(tester.takeException(), isNull);
        semantics.dispose();
        await page.close();
      });
    }
  }

  dataTest('a choice says whether it is chosen', (tester) async {
    final semantics = tester.ensureSemantics();
    final page = await openPhone(tester, world());
    await page.open((scope) => AddPeoplePage(scope: scope));
    SemanticsFlags of() => tester.getSemantics(find.text(long).first).flagsCollection;
    expect(of().isChecked, CheckedState.isFalse);
    await page.tap(find.text(long).first);
    expect(of().isChecked, CheckedState.isTrue);
    semantics.dispose();
    await page.close();
  });

  dataTest('a member is said with their role', (tester) async {
    final semantics = tester.ensureSemantics();
    final ru = words('ru');
    final page = await openPhone(tester, world(), size: const Size(400, 1600));
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    expect(
      find.bySemanticsLabel(RegExp('$long, ${ru.t('people.role.admin')}')),
      findsOneWidget,
    );
    semantics.dispose();
    await page.close();
  });
}
