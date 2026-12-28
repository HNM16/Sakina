// The page of a person: what can be done with them, and that the page shows
// what the server did and not what was asked of it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/ui/sections/chats/people/person_page.dart';

import '../data/support.dart' show answer, refusal;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

/// A group `c1` where I am [mine] and Бобоҷон is [theirs], and what the server
/// does with what it is asked. [refuse] names requests it says no to.
FakeServer world({
  String mine = 'owner',
  String theirs = 'member',
  bool directChat = false,
  Set<String> refuse = const {},
  String name = 'Бобоҷон',
}) {
  var role = theirs;
  var there = true;
  final server = FakeServer()
    ..chats = [
      room('c1', role: mine, members: [user(me), user(bobo, name: name)]),
      if (directChat) direct('c2', bobo, name),
    ];
  server.onRequest = (request) {
    final asked = '${request.method} ${request.url.path}';
    if (refuse.contains(asked)) return refusal(403, 'forbidden');
    switch (asked) {
      case 'GET /v1/people/bobo':
        return answer({'id': bobo, 'display_name': name, 'username': 'bobo_1', 'about': 'Дар роҳ'});
      case 'GET /v1/chats/c1/members':
        final all = [
          member(me, mine, name: 'Некруз'),
          if (there) member(bobo, role, name: name),
        ];
        return answer({'members': all, 'total': all.length});
      case 'POST /v1/chats/c1/role':
        role = request.body.contains('"admin"') ? 'admin' : 'member';
        return answer(const <String, Object>{});
      case 'DELETE /v1/chats/c1/members/bobo':
        there = false;
        return answer(const <String, Object>{});
      case 'PUT /v1/blocks/bobo' || 'DELETE /v1/blocks/bobo':
        return answer(const <String, Object>{});
      case 'POST /v1/chats':
        return answer(direct('c9', bobo, name));
    }
    return null;
  };
  return server;
}

void main() {
  final ru = words('ru');
  final forbidden = ru.problem(const ApiException('forbidden', '', status: 403));
  setUpAll(loadFonts);
  useTestDatabases();

  Finder row(String key, [Map<String, Object> vars = const {}]) =>
      find.text(ru.t(key, vars));

  Future<Sheet> open(WidgetTester tester, FakeServer server, {String? from = 'c1'}) async {
    final page = await openPhone(tester, server, size: const Size(400, 1600));
    await page.open((scope) => PersonPage(scope: scope, personId: bobo, roomId: from));
    return page;
  }

  group('each may do in a group what is theirs to do', () {
    const table = [
      (mine: 'owner', theirs: 'member', make: true, drop: false, remove: true),
      (mine: 'owner', theirs: 'admin', make: false, drop: true, remove: true),
      (mine: 'admin', theirs: 'member', make: false, drop: false, remove: true),
      (mine: 'admin', theirs: 'admin', make: false, drop: false, remove: false),
      (mine: 'admin', theirs: 'owner', make: false, drop: false, remove: false),
      (mine: 'member', theirs: 'member', make: false, drop: false, remove: false),
    ];
    for (final is_ in table) {
      dataTest('${is_.mine} with a ${is_.theirs}', (tester) async {
        final page = await open(tester, world(mine: is_.mine, theirs: is_.theirs));
        Matcher there(bool yes) => yes ? findsOneWidget : findsNothing;
        expect(row('people.person.make_admin'), there(is_.make));
        expect(row('people.person.drop_admin'), there(is_.drop));
        expect(row('people.person.remove'), there(is_.remove));
        expect(row('people.person.write'), findsOneWidget);
        await page.close();
      });
    }
  });

  dataTest('an admin is made once the server has agreed', (tester) async {
    final page = await open(tester, world());
    await page.tap(row('people.person.make_admin'));
    expect(row('people.person.drop_admin'), findsOneWidget);
    expect(row('people.person.now_admin', {'name': 'Бобоҷон'}), findsOneWidget);
    await page.close();
  });

  dataTest('and not when it refused', (tester) async {
    final page = await open(tester, world(refuse: {'POST /v1/chats/c1/role'}));
    await page.tap(row('people.person.make_admin'));
    expect(row('people.person.make_admin'), findsOneWidget);
    expect(row('people.person.now_admin', {'name': 'Бобоҷон'}), findsNothing);
    expect(find.text(forbidden), findsOneWidget);
    await page.close();
  });

  dataTest('removed: the page goes and says so', (tester) async {
    final server = world();
    final page = await open(tester, server);
    await page.tap(row('people.person.remove'));
    expect(server.asked('DELETE', '/v1/chats/c1/members/bobo'), hasLength(1));
    expect(find.byType(PersonPage), findsNothing);
    expect(row('people.person.removed', {'name': 'Бобоҷон'}), findsOneWidget);
    await page.close();
  });

  dataTest('not removed: the page stays and says why', (tester) async {
    final page = await open(tester, world(refuse: {'DELETE /v1/chats/c1/members/bobo'}));
    await page.tap(row('people.person.remove'));
    expect(find.byType(PersonPage), findsOneWidget);
    expect(row('people.person.removed', {'name': 'Бобоҷон'}), findsNothing);
    expect(find.text(forbidden), findsOneWidget);
    await page.close();
  });

  dataTest('blocked and unblocked', (tester) async {
    final server = world(mine: 'member');
    final page = await open(tester, server, from: null);
    expect(find.text('Дар роҳ'), findsOneWidget);
    await page.tap(row('people.person.block'));
    expect(server.asked('PUT', '/v1/blocks/bobo'), hasLength(1));
    expect(row('people.person.blocked_note'), findsOneWidget);
    expect(row('people.person.write'), findsNothing);
    expect(row('people.person.blocked_snack'), findsOneWidget);

    await page.tap(row('people.person.unblock'));
    expect(row('people.person.blocked_note'), findsNothing);
    expect(row('people.person.write'), findsOneWidget);
    await page.close();
  });

  dataTest('not blocked when the server refused', (tester) async {
    final page = await open(tester, world(refuse: {'PUT /v1/blocks/bobo'}), from: null);
    await page.tap(row('people.person.block'));
    expect(row('people.person.blocked_note'), findsNothing);
    expect(row('people.person.write'), findsOneWidget);
    expect(find.text(forbidden), findsOneWidget);
    await page.close();
  });

  dataTest('writing to somebody one has a chat with needs no network', (tester) async {
    final server = world(directChat: true);
    final page = await open(tester, server, from: null);
    server.unreachable = true;
    await page.tap(row('people.person.write'));
    expect(page.pages.asked, ['chat c2']);
    expect(server.asked('POST', '/v1/chats'), isEmpty);
    await page.close();
  });

  dataTest('the first letter to somebody makes the chat', (tester) async {
    final server = world();
    final page = await open(tester, server, from: null);
    await page.tap(row('people.person.write'));
    expect(page.pages.asked, ['chat c9']);
    await page.close();
  });

  dataTest('writing with no network opens the chat all the same', (tester) async {
    final server = world();
    final page = await open(tester, server, from: null);
    server.unreachable = true;
    await page.tap(row('people.person.write'));
    expect(find.text(ru.problem(const ApiException('network', ''))), findsNothing);
    expect(page.pages.asked.single, 'chat ${LocalStore.ahead}$bobo');
    await page.close();
  });

  dataTest('somebody with the same first name as one you know', (tester) async {
    final server = FakeServer()..chats = [direct('c2', zarina, 'Фаррух Назаров')];
    server.onRequest = (request) => request.url.path == '/v1/people/bobo'
        ? answer({'id': bobo, 'display_name': 'Фаррух Содиқов', 'username': 'farrukh'})
        : null;
    final page = await open(tester, server, from: null);
    expect(row('people.person.not_same', {'name': 'Фаррух Назаров'}), findsOneWidget);
    // As much as was drawn, and not that nothing was written yet: the page is
    // opened from the list that says it.
    expect(row('people.new.stranger'), findsNothing);
    expect(row('people.person.no_shared'), findsOneWidget);
    await page.close();
  });

  dataTest('the @name is copied by a press, and there is no link', (tester) async {
    final page = await open(tester, world(), from: null);
    expect(row('conversations.copy'), findsOneWidget);
    expect(find.text('@bobo_1'), findsWidgets);
    expect(find.textContaining('sakina.tj'), findsNothing);
    expect(row('people.copy_link'), findsNothing);
    expect(row('people.person.call'), findsNothing);
    await page.close();
  });
}
