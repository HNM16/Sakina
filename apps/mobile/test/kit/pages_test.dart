import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/chats/list/chats_page.dart';
import 'package:sakina/src/ui/sections/chats/list/search_page.dart';
import 'package:sakina/src/ui/sections/chats/people/channel_page.dart';
import 'package:sakina/src/ui/sections/chats/people/invite_page.dart';
import 'package:sakina/src/ui/sections/chats/people/new_chat_page.dart';
import 'package:sakina/src/ui/sections/chats/people/person_page.dart';
import 'package:sakina/src/ui/sections/chats/people/room_page.dart';
import 'package:sakina/src/ui/sections/profile/scan/scan_page.dart';
import 'package:sakina/src/ui/sections/profile/you/my_code_page.dart';
import 'package:sakina/src/ui/sections/profile/you/profile_page.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/ui/tab_bar.dart';

import '../bench.dart';

// One screen opens another through its scope and knows nothing about it. Every
// page there is opens from both sections, over the whole app, and Back leads to
// where one was.

typedef _Open = Future<void> Function(BuildContext context, SectionScope scope);

const _wait = Duration(milliseconds: 600);

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('every page opens from both sections, ${platform.name}',
        (tester) async {
      final bench = await Bench.open(tester, platform: platform);
      final scope = bench.scope;
      final repository = scope.repository;
      final group = repository.chats.firstWhere((chat) => chat.kind == 'group');
      final direct =
          repository.chats.firstWhere((chat) => chat.kind == 'direct');
      final person =
          direct.members.firstWhere((member) => member.id != repository.selfId);
      final pages = <Type, _Open>{
        ConversationPage: (context, scope) =>
            scope.pages.chat(context, scope, direct.id),
        PersonPage: (context, scope) =>
            scope.pages.person(context, scope, person.id),
        RoomPage: (context, scope) =>
            scope.pages.room(context, scope, group.id),
        ChannelPage: (context, scope) => scope.pages.channel(
              context,
              scope,
              const ChannelCard(id: 'x', username: 'kanal', title: 'Канал'),
            ),
        NewChatPage: (context, scope) => scope.pages.newChat(context, scope),
        InvitePage: (context, scope) => scope.pages.invite(context, scope),
        ScanPage: (context, scope) => scope.pages.scan(context, scope),
        MyCodePage: (context, scope) => scope.pages.myCode(context, scope),
        SearchPage: (context, scope) => scope.pages.search(context, scope),
      };

      for (final (tab, section) in [
        ('chats', ChatsPage),
        ('profile', ProfilePage),
      ]) {
        scope.tab.value = tab;
        await bench.wait(_wait);
        for (final MapEntry(key: page, value: open) in pages.entries) {
          var closed = false;
          unawaited(
            open(tester.element(find.byType(section)), scope)
                .then((_) => closed = true),
          );
          await bench.wait(_wait);
          expect(find.byType(page), findsOneWidget, reason: '$page');
          // Over the whole app, the bar included.
          expect(
            find.byType(SakinaTabBar).hitTestable(),
            findsNothing,
            reason: '$page',
          );
          expect(tester.takeException(), isNull, reason: '$page');
          expect(closed, isFalse);
          await tester.binding.handlePopRoute();
          await bench.wait(_wait);
          expect(find.byType(page), findsNothing, reason: '$page');
          expect(closed, isTrue, reason: '$page');
          expect(find.byType(section).hitTestable(), findsOneWidget);
          expect(scope.tab.value, tab);
        }
      }
      await bench.close();
    });
  }

  testWidgets('a chat that is opened afresh has only the list under it',
      (tester) async {
    final bench = await Bench.open(tester);
    final scope = bench.scope;
    final chat = scope.repository.chats.first;
    scope.tab.value = 'profile';
    await bench.wait(_wait);
    final profile = tester.element(find.byType(ProfilePage));
    unawaited(scope.pages.newChat(profile, scope));
    await bench.wait(_wait);
    unawaited(scope.pages.chat(
      tester.element(find.byType(NewChatPage)),
      scope,
      chat.id,
      fresh: true,
    ));
    await bench.wait(_wait);
    expect(find.byType(ConversationPage), findsOneWidget);
    await tester.binding.handlePopRoute();
    await bench.wait(_wait);
    expect(find.byType(NewChatPage), findsNothing);
    expect(find.byType(ChatsPage).hitTestable(), findsOneWidget);
    expect(scope.tab.value, 'chats');
    await bench.close();
  });

  testWidgets(
      'whoever writes to somebody from their page goes back to the '
      'chat it was opened from', (tester) async {
    final bench = await Bench.open(tester);
    final scope = bench.scope;
    final chat =
        scope.repository.chats.firstWhere((chat) => chat.kind == 'direct');
    BuildContext over(Type page) => tester.element(find.byType(page).last);
    unawaited(scope.pages.chat(over(ChatsPage), scope, chat.id));
    await bench.wait(_wait);
    unawaited(scope.pages.person(over(ConversationPage), scope, 'x'));
    await bench.wait(_wait);
    unawaited(scope.pages.chat(over(PersonPage), scope, chat.id));
    await bench.wait(_wait);
    expect(find.byType(PersonPage), findsNothing);
    expect(
      find.byType(ConversationPage, skipOffstage: false),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await bench.wait(_wait);
    expect(find.byType(ChatsPage).hitTestable(), findsOneWidget);
    await bench.close();
  });

  testWidgets('the bar and the scope name the same section, whoever changes it',
      (tester) async {
    final bench = await Bench.open(tester);
    final scope = bench.scope;
    expect(scope.tab.value, 'chats');
    await tester.tap(find.descendant(
      of: find.byType(SakinaTabBar),
      matching: find.text('Профиль'),
    ));
    await bench.wait(_wait);
    expect(scope.tab.value, 'profile');
    expect(find.byType(ProfilePage).hitTestable(), findsOneWidget);
    scope.tab.value = 'chats';
    await bench.wait(_wait);
    expect(find.byType(ChatsPage).hitTestable(), findsOneWidget);
    // Back from the second section goes to the first, and says so.
    scope.tab.value = 'profile';
    await bench.wait(_wait);
    await tester.binding.handlePopRoute();
    await bench.wait(_wait);
    expect(scope.tab.value, 'chats');
    await bench.close();
  });
}
