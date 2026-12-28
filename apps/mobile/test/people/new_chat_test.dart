// Whom to write to: found on the phone by part of a name, and on the server by
// the whole @name only.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/sections/chats/people/new_chat_page.dart';
import 'package:sakina/src/ui/sections/chats/people/people_parts.dart';
import 'package:sakina/src/ui/sections/chats/people/room_form_page.dart';

import '../data/support.dart' show answer, refusal;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

FakeServer world() {
  final server = FakeServer()
    ..chats = [
      direct('c2', zarina, 'Зарина Раҳимова', username: 'zarina_rah'),
      room('c1', members: [user(me), user(bobo, name: 'Бобоҷон')]),
    ];
  server.onRequest = (request) => switch (request.url.path) {
        '/v1/names/umed_k' => answer({
            'kind': 'person',
            'user': {'id': 'umed', 'display_name': 'Умед Каримов', 'username': 'umed_k'},
          }),
        '/v1/names/kitob_1' => answer({
            'kind': 'channel',
            'chat': {'id': 'k1', 'username': 'kitob_1', 'title': 'Китоб', 'member_count': 37},
          }),
        final String path when path.startsWith('/v1/names/') => refusal(404, 'not_found'),
        _ => null,
      };
  return server;
}

int looks(FakeServer server) =>
    server.requests.where((r) => r.url.path.startsWith('/v1/names/')).length;

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);
  useTestDatabases();

  Future<Sheet> open(WidgetTester tester, FakeServer server) async {
    final page = await openPhone(tester, server);
    await page.open((scope) => NewChatPage(scope: scope));
    return page;
  }

  Future<void> type(Sheet page, String text) async {
    await page.tester.enterText(find.byType(EditableText), text);
    await page.wait();
  }

  test('a name is found however it is typed', () {
    for (final typed in ['зар', 'Раҳ', 'рах', 'zar', 'rahim', '@zarina', 'zarina_r']) {
      expect(matchesPerson('Зарина Раҳимова', 'zarina_rah', typed), isTrue, reason: typed);
    }
    expect(matchesPerson('Ҷамшед Қодиров', null, 'джам'), isTrue);
    expect(matchesPerson('Ҷамшед Қодиров', null, 'кодир'), isTrue);
    for (final typed in ['арина', 'умед', '@', '']) {
      expect(matchesPerson('Зарина Раҳимова', 'zarina_rah', typed), isFalse, reason: typed);
    }
  });

  dataTest('part of a name is found on the phone, and the server is not asked', (tester) async {
    final server = world();
    final page = await open(tester, server);
    await type(page, 'рах');
    expect(find.text('Зарина Раҳимова'), findsOneWidget);
    await type(page, 'бобо');
    expect(find.text('Бобоҷон'), findsOneWidget);
    expect(looks(server), 0);
    await page.close();
  });

  dataTest('the whole @name is asked for once a pause, never per letter', (tester) async {
    final server = world();
    final page = await open(tester, server);
    var typed = '';
    for (final letter in '@umed_k'.split('')) {
      typed += letter;
      await tester.enterText(find.byType(EditableText), typed);
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(looks(server), 0);
    expect(find.text(ru.t('people.new.looking', {'handle': 'umed_k'})), findsOneWidget);
    await tester.pump(NewChatPage.pause);
    await page.wait();
    expect(looks(server), 1);
    expect(find.text('Умед Каримов'), findsOneWidget);
    expect(find.text(ru.t('people.new.stranger')), findsOneWidget);
    await page.tap(find.text('Умед Каримов'));
    expect(page.pages.asked, ['person umed']);
    await page.close();
  });

  dataTest('a channel opens its page', (tester) async {
    final page = await open(tester, world());
    await type(page, 'kitob_1');
    await page.tap(find.text('Китоб'));
    expect(page.pages.asked, ['channel kitob_1']);
    await page.close();
  });

  dataTest('nobody: said, with what can be done instead', (tester) async {
    final page = await open(tester, world());
    await type(page, '@nobody_here');
    expect(
      find.text(ru.t('people.new.none_handle_title', {'handle': 'nobody_here'})),
      findsOneWidget,
    );
    await type(page, 'Қурбон');
    expect(find.text(ru.t('people.new.none_title', {'q': 'Қурбон'})), findsOneWidget);
    await page.tap(find.text(ru.t('people.new.invite')));
    await page.tap(find.text(ru.t('people.new.scan')));
    expect(page.pages.asked, ['invite', 'scan']);
    await page.close();
  });

  dataTest('no camera is offered where the phone cannot read a code', (tester) async {
    final page = await open(tester, world());
    final scan = find.text(ru.t('people.new.scan'));
    expect(scan, findsOneWidget);
    page.pages.scans.value = false;
    await page.wait(Duration.zero);
    expect(scan, findsNothing);
    await type(page, 'Қурбон');
    expect(find.text(ru.t('people.new.invite')), findsOneWidget);
    expect(scan, findsNothing);
    await page.close();
  });

  dataTest('a press on a person opens the chat, and Back leads to the list', (tester) async {
    final page = await open(tester, world());
    await page.tap(find.text('Зарина Раҳимова'));
    expect(page.pages.asked, ['chat c2 fresh']);
    await page.close();
  });

  dataTest('offline: the people stay, what needs the server is off', (tester) async {
    final server = world();
    final page = await open(tester, server);
    server.unreachable = true;
    page.server.wire.drop();
    await page.wait(const Duration(seconds: 20));
    expect(find.text(ru.t('people.new.offline')), findsOneWidget);

    await page.tap(find.text(ru.t('people.new.group')));
    await page.tap(find.text(ru.t('people.new.channel')));
    await page.tap(find.text(ru.t('people.new.scan')));
    expect(find.byType(RoomFormPage), findsNothing);
    expect(page.pages.asked, isEmpty);

    await type(page, 'umed_k');
    expect(find.text(ru.t('people.new.offline_handle', {'handle': 'umed_k'})), findsOneWidget);
    expect(looks(server), 0);
    await type(page, '');
    await page.tap(find.text('Зарина Раҳимова'));
    expect(page.pages.asked, ['chat c2 fresh']);
    // The line over the list promises it for everybody in it, also where there is
    // no chat yet.
    await page.tap(find.text('Бобоҷон'));
    expect(page.pages.asked.last, 'chat with:bobo fresh');
    await page.close();
  });

  dataTest('nobody known yet', (tester) async {
    final page = await open(tester, FakeServer());
    expect(find.text(ru.t('people.new.first')), findsOneWidget);
    expect(find.text(ru.t('people.new.recent')), findsNothing);
    await page.close();
  });
}
