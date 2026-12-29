// A server that is reached and says nothing: whatever was asked of it comes back
// once the app has waited long enough, says so, and can be asked again.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/dialog.dart';
import 'package:sakina/src/ui/qr.dart';
import 'package:sakina/src/ui/sections/chats/people/channel_page.dart';
import 'package:sakina/src/ui/sections/chats/people/members_page.dart';
import 'package:sakina/src/ui/sections/chats/people/person_page.dart';
import 'package:sakina/src/ui/sections/chats/people/room_form_page.dart';
import 'package:sakina/src/ui/sections/chats/people/room_page.dart';
import 'package:sakina/src/ui/sections/profile/you/my_code_page.dart';
import 'package:sakina/src/ui/sections/section.dart';

import '../data/support.dart' show answer, refusal;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

void main() {
  final ru = words('ru');
  final sentence = find.text(ru.problem(const ApiException('timeout', '')));
  setUpAll(loadFonts);
  useTestDatabases();

  /// Longer than the client waits for an answer.
  Future<void> giveUp(Sheet page) =>
      page.wait(ApiClient.patience + const Duration(seconds: 1));

  SakinaButton button(WidgetTester tester, String key) =>
      tester.widget<SakinaButton>(find.widgetWithText(SakinaButton, ru.t(key)));

  dataTest('subscribing to a channel', (tester) async {
    final server = FakeServer();
    final page = await openPhone(tester, server);
    await page.open((scope) => ChannelPage(
          scope: scope,
          card: const ChannelCard(
            id: 'k1',
            username: 'kitob_1',
            title: 'Китоб',
            description: null,
            memberCount: 37,
          ),
        ));
    await giveUp(page);
    server.silent = true;
    await page.tap(find.text(ru.t('people.channel.join')));
    await giveUp(page);
    expect(sentence, findsOneWidget);
    expect(find.text(ru.t('people.channel.join')), findsOneWidget);
    await page.close();
  });

  dataTest('making a channel', (tester) async {
    final server = FakeServer();
    final page = await openPhone(tester, server);
    await page.open((scope) => RoomFormPage.newChannel(scope: scope));
    await tester.enterText(find.byType(EditableText).first, 'Ном');
    await page.wait();
    server.silent = true;
    await page.tap(find.text(ru.t('people.channel.create')));
    expect(button(tester, 'people.channel.create').busy, isTrue);
    // What was asked is looked for once before anything is said.
    await giveUp(page);
    await giveUp(page);
    expect(sentence, findsOneWidget);
    expect(button(tester, 'people.channel.create').busy, isFalse);
    expect(button(tester, 'people.channel.create').onPressed, isNotNull);
    await page.close();
  });

  FakeServer family() {
    final server = FakeServer()..chats = [room('c1', role: 'admin')];
    server.onRequest = (request) =>
        request.method == 'GET' && request.url.path == '/v1/chats/c1/members'
            ? answer({
                'members': [
                  member(zarina, 'owner', name: 'Зарина'),
                  member(me, 'admin', name: 'Некруз'),
                  member(bobo, 'member', name: 'Бобоҷон'),
                ],
                'total': 3,
              })
            : null;
    return server;
  }

  dataTest('who is in a group: asked again when the connection is back', (tester) async {
    final server = family();
    final page = await openPhone(tester, server);
    server.silent = true;
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    await giveUp(page);
    expect(find.text('Бобоҷон'), findsNothing);
    server.silent = false;
    server.wire.drop();
    await page.wait(const Duration(seconds: 20));
    expect(find.text('Бобоҷон'), findsOneWidget);
    await page.close();
  });

  for (final (name, opens) in <(String, Widget Function(SectionScope))>[
    ('the page of a group', (scope) => RoomPage(scope: scope, chatId: 'c1')),
    ('everybody in it', (scope) => MembersPage(scope: scope, chatId: 'c1')),
  ]) {
    dataTest('$name says that the members did not come, and asks again',
        (tester) async {
      final server = family();
      final well = server.onRequest;
      server.onRequest = (_) => refusal(500, 'internal');
      final page = await openPhone(tester, server);
      await page.open(opens);
      final wrong = find.text(ru.problem(const ApiException('internal', '', status: 500)));
      await page.wait(const Duration(seconds: 15));
      expect(wrong, findsOneWidget);
      expect(find.text('Бобоҷон'), findsNothing);

      // Pressed while it is still so, it says the same and stays.
      await page.tap(find.text(ru.t('kit.retry')));
      await page.wait(const Duration(seconds: 5));
      expect(wrong, findsOneWidget);

      server.onRequest = well;
      await page.tap(find.text(ru.t('kit.retry')));
      await page.wait(const Duration(seconds: 2));
      expect(wrong, findsNothing);
      expect(find.text(ru.t('kit.retry')), findsNothing);
      expect(find.text('Бобоҷон'), findsOneWidget);
      await page.close();
    });
  }

  dataTest('one\'s own code', (tester) async {
    final server = FakeServer()..onRequest = (_) => refusal(500, 'internal');
    final page = await openPhone(tester, server);
    await page.open((scope) => MyCodePage(scope: scope));
    await page.wait(const Duration(seconds: 5));
    final wrong = find.text(ru.problem(const ApiException('internal', '', status: 500)));
    expect(wrong, findsOneWidget);
    expect(find.byType(SakinaQr), findsNothing);

    server.onRequest = (request) => switch (request.url.path) {
          '/v1/me' => answer({'user': user(me, name: 'Некруз', username: 'nekruz_r')}),
          _ => null,
        };
    await page.tap(find.text(ru.t('kit.retry')));
    await page.wait(const Duration(seconds: 2));
    expect(wrong, findsNothing);
    expect(find.byType(SakinaQr), findsOneWidget);
    await page.close();
  });

  dataTest('leaving a group', (tester) async {
    final server = family();
    final page = await openPhone(tester, server);
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    server.silent = true;
    await page.tap(find.text(ru.t('people.room.leave')));
    await page.tap(find.descendant(
      of: find.byType(SakinaDialog),
      matching: find.text(ru.t('people.leave.do')),
    ));
    await giveUp(page);
    expect(sentence, findsOneWidget);
    expect(find.byType(RoomPage), findsOneWidget);
    await page.close();
  });

  dataTest('taking somebody out of a group', (tester) async {
    final server = family();
    final page = await openPhone(tester, server);
    await page.open((scope) => PersonPage(scope: scope, personId: bobo, roomId: 'c1'));
    server.silent = true;
    await page.tap(find.text(ru.t('people.person.remove')));
    await giveUp(page);
    expect(sentence, findsOneWidget);
    expect(find.byType(PersonPage), findsOneWidget);
    await page.close();
  });
}
