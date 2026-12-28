// The page of a group or a channel: who sees which rows, what it hears while it
// is open, and leaving.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/ui/dialog.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/notice.dart';
import 'package:sakina/src/ui/sections/chats/people/room_page.dart';

import '../data/support.dart' show answer, refusal;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

/// Who is in the room, as the server lists them for somebody of [role].
List<Json> membersFor(String kind, String role) => [
      member(zarina, role == 'owner' ? 'admin' : 'owner', name: 'Зарина'),
      member(me, role, name: 'Некруз'),
      // A reader of a channel is told who runs it and no more.
      if (kind == 'group' || role != 'member') member(bobo, 'member', name: 'Бобоҷон'),
    ];

FakeServer serverWith(
  Json chat,
  List<Json> Function() members, {
  List<String>? refuse,
}) {
  final server = FakeServer()..chats = [chat];
  server.onRequest = (request) {
    final path = request.url.path;
    if (refuse != null && refuse.contains('${request.method} $path')) {
      return refusal(403, 'forbidden');
    }
    if (request.method == 'GET' && path == '/v1/chats/c1/members') {
      final all = members();
      return answer({'members': all, 'total': all.length});
    }
    return null;
  };
  return server;
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);
  useTestDatabases();

  Finder row(String key) => find.text(ru.t(key));

  group('each sees the rows that work for them', () {
    // Written out, and not taken from the page's own rules.
    const table = [
      (kind: 'group', role: 'owner', edit: true, add: true, members: true, report: false, leave: false),
      (kind: 'group', role: 'admin', edit: true, add: true, members: true, report: true, leave: true),
      (kind: 'group', role: 'member', edit: false, add: true, members: true, report: true, leave: true),
      (kind: 'channel', role: 'owner', edit: true, add: true, members: true, report: false, leave: false),
      (kind: 'channel', role: 'admin', edit: true, add: true, members: true, report: true, leave: true),
      (kind: 'channel', role: 'member', edit: false, add: false, members: false, report: true, leave: true),
    ];
    for (final is_ in table) {
      dataTest('${is_.kind}, ${is_.role}', (tester) async {
        final page = await openPhone(
          tester,
          serverWith(
            room('c1', kind: is_.kind, role: is_.role),
            () => membersFor(is_.kind, is_.role),
          ),
          size: const Size(400, 2000),
        );
        await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));

        Matcher there(bool yes) => yes ? findsOneWidget : findsNothing;
        expect(find.byTooltip(ru.t('people.room.edit')), there(is_.edit));
        expect(row('people.room.add'), there(is_.add));
        // The search in a chat is offered in the chat itself.
        expect(row('conversations.search_here'), findsNothing);
        expect(row('people.mute'), findsOneWidget);
        expect(find.byTooltip(ru.t('people.more')), findsOneWidget);
        // Who runs it and the sentence, or everybody.
        expect(row('people.room.admins'), there(!is_.members));
        expect(row('people.room.privacy'), there(!is_.members));
        expect(find.text('Бобоҷон'), there(is_.members));
        expect(find.text('Зарина'), findsOneWidget);
        expect(row('people.report.do'), there(is_.report));
        expect(
          row(is_.kind == 'group' ? 'people.room.leave' : 'people.room.unsubscribe'),
          there(is_.leave),
        );
        // Nothing the server cannot do, and nothing that is closed.
        for (final word in [
          'people.room.rule.write',
          'people.room.rule.add',
          'people.room.rule.rename',
          'people.room.link',
          'people.room.delete',
        ]) {
          expect(ru.t(word), isNot(word), reason: 'no such words');
          expect(row(word), findsNothing, reason: word);
        }
        expect(find.textContaining('sakina.tj'), findsNothing);
        await page.close();
      });
    }
  });

  dataTest('an open page hears of what others change', (tester) async {
    var people = [
      member(zarina, 'owner', name: 'Зарина'),
      member(me, 'member', name: 'Некруз'),
    ];
    final server = serverWith(room('c1', count: 2), () => people);
    final page = await openPhone(tester, server, size: const Size(400, 1400));
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    expect(find.text(ru.t('people.role.admin')), findsNothing);
    SakinaFace face() => tester.widget<SakinaFace>(find.byType(SakinaFace).first);
    expect((face().photoKey, face().size), (null, 96));

    // A new name and a new photo of the room.
    await page.hear(
      'chat',
      room('c1', title: 'Хонавода', count: 2, avatarKey: 'photo-2'),
    );
    expect(find.text('Хонавода'), findsOneWidget);
    expect((face().photoKey, face().size), ('photo-2', 96));

    // A new role: nothing of the room itself changes with it.
    people = [people.first, member(me, 'member', name: 'Некруз'), member(bobo, 'admin', name: 'Бобоҷон')];
    await page.hear('chat', room('c1', title: 'Хонавода', count: 3));
    expect(find.text('Бобоҷон'), findsOneWidget);
    expect(find.text(ru.t('people.role.admin')), findsOneWidget);
    people = [people[0], people[1], member(bobo, 'member', name: 'Бобоҷон')];
    await page.hear('chat', room('c1', title: 'Хонавода', count: 3));
    expect(find.text(ru.t('people.role.admin')), findsNothing);

    // A new name of a member.
    await page.hear('user', user(zarina, name: 'Зарина Раҳимова'));
    expect(find.text('Зарина Раҳимова'), findsOneWidget);
    await page.close();
  });

  dataTest('the members are counted in the words the number takes', (tester) async {
    final page = await openPhone(
      tester,
      serverWith(room('c1', count: 3), () => membersFor('group', 'member')),
    );
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    // Under the name of the group, and above its members.
    expect(find.textContaining(ru.n('people.n.members', 3)), findsNWidgets(2));
    await page.close();
  });

  group('leaving', () {
    Finder inDialog(String text) =>
        find.descendant(of: find.byType(SakinaDialog), matching: find.text(text));

    dataTest('a group asks first, and cancel stays', (tester) async {
      final server = serverWith(room('c1'), () => membersFor('group', 'member'));
      final page = await openPhone(tester, server);
      await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
      await page.tap(row('people.room.leave'));
      expect(find.text(ru.t('people.leave.group_title', {'name': 'Оила'})), findsOneWidget);
      expect(find.text(ru.t('people.leave.group_body')), findsOneWidget);

      await page.tap(find.text(ru.t('kit.cancel')));
      expect(server.requests.where((r) => r.method == 'DELETE'), isEmpty);
      expect(find.byType(RoomPage), findsOneWidget);
      await page.close();
    });

    dataTest('"you left" is said once the server has agreed', (tester) async {
      final server = serverWith(room('c1'), () => membersFor('group', 'member'));
      final page = await openPhone(tester, server);
      await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
      await page.tap(row('people.room.leave'));
      await page.tap(inDialog(ru.t('people.leave.do')));

      expect(server.requests.where((r) => r.method == 'DELETE'), hasLength(1));
      expect(find.text(ru.t('people.leave.left', {'name': 'Оила'})), findsOneWidget);
      expect(find.byType(RoomPage), findsNothing);
      await page.close();
    });

    dataTest('and not when it refused', (tester) async {
      final server = serverWith(
        room('c1'),
        () => membersFor('group', 'member'),
        refuse: ['DELETE /v1/chats/c1/members/me'],
      );
      final page = await openPhone(tester, server);
      await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
      await page.tap(row('people.room.leave'));
      await page.tap(inDialog(ru.t('people.leave.do')));

      expect(find.text(ru.t('people.leave.left', {'name': 'Оила'})), findsNothing);
      expect(find.byType(RoomPage), findsOneWidget);
      expect(
        find.text(ru.problem(const ApiException('forbidden', '', status: 403))),
        findsOneWidget,
      );
      await page.close();
    });

    dataTest('a channel with an @name is come back to by it, not by a link', (tester) async {
      final server = serverWith(
        room('c1', kind: 'channel', title: 'Маҳалла', username: 'mahalla_1'),
        () => membersFor('channel', 'member'),
      );
      final page = await openPhone(tester, server);
      await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
      await page.tap(row('people.room.unsubscribe'));
      expect(find.text(ru.t('app.leave_channel_named', {'name': 'mahalla_1'})), findsOneWidget);
      expect(find.textContaining('sakina.tj'), findsNothing);
      await page.tap(inDialog(ru.t('people.room.unsubscribe')));
      expect(find.text(ru.t('people.leave.unsubscribed', {'name': 'Маҳалла'})), findsOneWidget);
      expect(find.text(ru.t('kit.undo')), findsOneWidget);
      await page.close();
    });
  });

  dataTest('offline: what is known stays, and nothing can be asked of the server', (tester) async {
    final server = serverWith(room('c1', role: 'admin'), () => membersFor('group', 'admin'));
    final page = await openPhone(tester, server, size: const Size(400, 1400));
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    server.unreachable = true;
    server.wire.drop();
    await page.wait(const Duration(seconds: 20));
    server.requests.clear();

    expect(find.byType(SakinaBanner), findsOneWidget);
    expect(find.text('Зарина'), findsOneWidget);
    // An admin, who could change it: what cannot be done now is not offered.
    expect(find.byTooltip(ru.t('people.room.edit')), findsNothing);
    await page.tap(row('people.room.add'));
    await page.tap(row('people.mute'));
    await page.tap(row('people.report.do'));
    await page.tap(row('people.room.leave'));
    expect(find.byType(RoomPage), findsOneWidget);
    expect(find.byType(SakinaDialog), findsNothing);
    expect(find.text(ru.t('people.report.spam')), findsNothing);
    expect(server.requests.where((r) => r.method != 'GET'), isEmpty);
    await page.close();
  });

  dataTest('removed elsewhere while another page lies over it', (tester) async {
    final server = serverWith(room('c1'), () => membersFor('group', 'member'));
    final page = await openPhone(tester, server);
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    Navigator.of(tester.element(find.byType(RoomPage)))
        .push<void>(MaterialPageRoute(builder: (_) => const Scaffold(body: Text('over'))))
        .ignore();
    await page.wait();
    await page.hear('chat_removed', {'chat_id': 'c1'});
    expect(find.text('over'), findsOneWidget);
    expect(find.byType(RoomPage, skipOffstage: false), findsNothing);
    await page.close();
  });

  dataTest('more than eight members have a page of their own', (tester) async {
    final people = [
      member(zarina, 'owner', name: 'Зарина'),
      member(me, 'member', name: 'Некруз'),
      for (var n = 1; n <= 9; n++) member('m$n', 'member', name: 'Одам $n'),
    ];
    final page = await openPhone(
      tester,
      serverWith(room('c1', count: 11), () => people),
      size: const Size(400, 1600),
    );
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    expect(find.text('Одам 9'), findsNothing);
    await page.tap(row('people.room.everyone'));
    expect(find.text('Одам 9'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'одам 9');
    await page.wait();
    expect(find.text('Одам 9'), findsOneWidget);
    expect(find.text('Зарина'), findsNothing);
    await page.close();
  });
}
