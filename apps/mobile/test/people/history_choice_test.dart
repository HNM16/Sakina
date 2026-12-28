// What people added to a group from now on are shown: whose it is to choose,
// and where the choice is said.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/chats/people/add_people_page.dart';
import 'package:sakina/src/ui/sections/chats/people/room_page.dart';

import '../data/support.dart' show answer, refusal;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

/// The server of one group, which takes the choice or, with [no], refuses it.
FakeServer _server({String role = 'owner', bool open = false, bool no = false}) {
  Json group(bool open) =>
      {...room('c1', role: role), 'new_members_see_history': open};
  final server = FakeServer()..chats = [group(open)];
  server.onRequest = (request) {
    if (request.method == 'PATCH' && request.url.path == '/v1/chats/c1') {
      if (no) return refusal(403, 'forbidden');
      final all = (jsonDecode(request.body) as Map)['new_members_see_history'] as bool;
      server.chats = [group(all)];
      return answer(group(all));
    }
    return null;
  };
  return server;
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);
  useTestDatabases();

  Finder said(String key) => find.text(ru.t(key));
  final rule = said('people.room.rule.history');
  final all = said('people.room.history.all');
  final fresh = said('people.room.history.new');
  VoidCallback? press(WidgetTester tester) => tester
      .widget<SakinaRow>(find.ancestor(of: rule, matching: find.byType(SakinaRow)))
      .onTap;

  dataTest('the owner opens a group, and it is said when the server has it',
      (tester) async {
    final server = _server();
    final page = await openPhone(tester, server, size: const Size(400, 2000));
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    expect(fresh, findsOneWidget);

    await page.tap(rule);
    expect(said('people.room.history.foot'), findsOneWidget);
    await page.tap(said('people.room.history.all_long'));
    expect(all, findsOneWidget);
    expect(fresh, findsNothing);
    expect(page.it.repository.chats.single.newMembersSeeHistory, isTrue);

    // Closed without another answer, nothing is asked of the server.
    final asked = server.requests.length;
    await page.tap(rule);
    await page.tap(said('people.room.history.all_long'));
    expect(server.requests, hasLength(asked));
    await page.close();
  });

  dataTest('a refusal leaves it as it is, and is said', (tester) async {
    final page = await openPhone(tester, _server(no: true), size: const Size(400, 2000));
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    await page.tap(rule);
    await page.tap(said('people.room.history.all_long'));
    expect(fresh, findsOneWidget);
    expect(find.text(ru.problem(const ApiException('forbidden', '', status: 403))),
        findsOneWidget);
    await page.close();
  });

  dataTest('everybody reads it, and only the owner opens it', (tester) async {
    for (final (role, opens) in [('owner', true), ('admin', false), ('member', false)]) {
      final page = await openPhone(tester, _server(role: role, open: true),
          size: const Size(400, 2000));
      await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
      expect(all, findsOneWidget, reason: role);
      expect(press(tester) != null, opens, reason: role);
      await page.close();
    }
  });

  dataTest('without a connection it is read, and not opened', (tester) async {
    final server = _server();
    final page = await openPhone(tester, server, size: const Size(400, 2000));
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    server.unreachable = true;
    server.wire.drop();
    await page.wait(const Duration(seconds: 20));
    expect(fresh, findsOneWidget);
    expect(press(tester), isNull);
    await page.close();
  });

  dataTest('whoever adds people is told what they will see', (tester) async {
    for (final open in [false, true]) {
      final page = await openPhone(tester, _server(role: 'member', open: open),
          size: const Size(400, 900));
      await page.open((scope) => AddPeoplePage(scope: scope, chatId: 'c1'));
      expect(said('people.add.history'), open ? findsOneWidget : findsNothing);
      expect(said('people.add.history_new'), open ? findsNothing : findsOneWidget);
      await page.close();
    }
  });
}
