// The people round an account and the account itself: what is asked, what the
// phone remembers of it, and what a page shows without a network.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/models.dart';

import 'support.dart';

/// A server with answers of its own to some questions.
class _Server {
  _Server(this.fake) {
    fake.onRequest = (request) {
      final asked = '${request.method} ${request.url.path}';
      return answers[asked]?.call(request);
    };
  }

  final FakeServer fake;
  final answers = <String, http.Response Function(http.Request request)>{};

  List<Object?> bodies(String method, String path) => [
        for (final request in fake.asked(method, path))
          request.body.isEmpty ? null : jsonDecode(request.body),
      ];
  int times(String method, String path) => fake.asked(method, path).length;
}

Json card(String id, {String? name, String? about, bool blocked = false}) =>
    {...user(id, name: name), 'about': about, 'blocked': blocked};

Matcher fails(String code) => throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

void main() {
  useTestDatabases();
  final none = http.Response('', 204);

  FakeServer world() => FakeServer()
    ..chats = [
      chat('c1', lastSeq: 1, last: message(1), members: [user(me), user(them, name: 'Нозанин')]),
      chat('c2', lastSeq: 1, last: {...message(1, chat: 'c2'), 'created_at': 1754553700000},
          members: [user(me), user('b', name: 'Баҳром')]),
      chat('g', kind: 'group', title: 'Оила', lastSeq: 1, last: message(1, chat: 'g'), members: [
        user(me),
        user(them, name: 'Нозанин'),
        user('z', name: 'Ҷамшед'),
        user('a', name: 'Анора'),
      ]),
    ];

  dataTest('who is known: from direct chats by time, from groups by name', (tester) async {
    final phone = await TestPhone.start(tester, world());
    final people = phone.repository.people;
    expect([for (final person in people.recent) person.id], ['b', them]);
    expect([for (final person in people.fromGroups) person.id], ['a', 'z']);
    expect([for (final group in people.sharedGroups(them)) group.id], ['g']);
    expect(people.chatWithKnown('b')!.id, 'c2');
    expect(people.chatWithKnown('a'), isNull);
  });

  dataTest('a card is asked for, kept, and there without a network', (tester) async {
    final server = _Server(world());
    server.answers['GET /v1/people/$them'] =
        (_) => answer(card(them, name: 'Нозанин', about: 'дар роҳ'));
    server.answers['GET /v1/people/gone'] = (_) => refusal(404, 'not_found');
    final name = newDatabase();
    final phone = await TestPhone.start(tester, server.fake, database: name);
    final people = phone.repository.people;
    expect(people.cardOf(them), isNull);
    var told = 0;
    people.addListener(() => told += 1);
    // Two pages that ask at once ask once.
    final [first, _] = await Future.wait([people.load(them), people.load(them)]);
    expect(first!.about, 'дар роҳ');
    expect(server.times('GET', '/v1/people/$them'), 1);
    expect(told, greaterThan(0));
    expect(await people.load('gone'), isNull);

    // A new name reaches the card without another question.
    server.fake.wire.say('user', user(them, name: 'Нозанин Р.'));
    await settle(tester);
    expect(people.cardOf(them)!.displayName, 'Нозанин Р.');
    expect(people.cardOf(them)!.about, 'дар роҳ');
    await phone.stop();

    final next = await TestPhone.start(tester, FakeServer()..unreachable = true, database: name);
    expect(next.repository.people.cardOf(them)!.about, 'дар роҳ');
    await expectLater(next.repository.people.load(them), fails('network'));
    expect(next.repository.people.cardOf(them)!.about, 'дар роҳ');
  });

  dataTest('names and links are asked once for a while', (tester) async {
    final server = _Server(world());
    server.answers['GET /v1/names/umed_k'] = (_) => answer({'kind': 'person', 'user': card('u')});
    server.answers['GET /v1/links/Token123'] = (_) => answer({'kind': 'person', 'user': card('u')});
    server.answers['GET /v1/names/umed_k/status'] =
        (_) => answer({'username': 'umed_k', 'status': 'taken'});
    final phone = await TestPhone.start(tester, server.fake);
    final people = phone.repository.people;
    for (final typed in ['umed_k', '@Umed_K', ' umed_k ']) {
      expect((await people.find(typed) as PersonTarget).person.id, 'u');
      expect((await people.nameStatus(typed)).state, NameState.taken);
    }
    await people.openLink('Token123');
    await people.openLink('Token123');
    expect(server.times('GET', '/v1/names/umed_k'), 1);
    expect(server.times('GET', '/v1/names/umed_k/status'), 1);
    expect(server.times('GET', '/v1/links/Token123'), 1);
    // Who was found is known from then on.
    expect(people.cardOf('u'), isNotNull);
    expect(phone.repository.nameOf('u'), 'Name of u');
  });

  dataTest('a chat with somebody: the one there is, else a new one', (tester) async {
    final server = _Server(world());
    server.answers['POST /v1/chats'] =
        (_) => answer(chat('new', members: [user(me), user('a', name: 'Анора')]), 201);
    final phone = await TestPhone.start(tester, server.fake);
    final people = phone.repository.people;
    expect((await people.chatWith(them)).id, 'c1');
    expect(server.times('POST', '/v1/chats'), 0);
    expect((await people.chatWith('a')).id, 'new');
    expect(server.bodies('POST', '/v1/chats'), [
      {'kind': 'direct', 'peer_id': 'a'}
    ]);
    expect(phone.repository.chats.map((c) => c.id), contains('new'));
    expect(people.fromGroups.map((p) => p.id), ['z']);
  });

  dataTest('blocking', (tester) async {
    final server = _Server(world());
    server.answers['PUT /v1/blocks/$them'] = (_) => none;
    server.answers['DELETE /v1/blocks/$them'] = (_) => none;
    server.answers['PUT /v1/blocks/z'] = (_) => none;
    server.answers['GET /v1/blocks'] = (_) => answer({
          'blocks': [
            {'user': user('old', name: 'Касе'), 'blocked_at': 1754553600000}
          ],
          'total': 1,
        });
    final name = newDatabase();
    final phone = await TestPhone.start(tester, server.fake, database: name);
    final repository = phone.repository;
    final people = repository.people;
    expect(people.blocked, isNull);
    await people.loadBlocked();
    expect([for (final person in people.blocked!) person.displayName], ['Касе']);

    await people.block(them);
    await people.block('z');
    await settle(tester);
    expect(people.isBlocked(them), isTrue);
    expect([for (final person in people.blocked!) person.id], ['z', them, 'old']);
    expect(repository.canWrite(phone.chat('c1')), isFalse);
    expect([for (final person in people.recent) person.id], ['b']);
    expect([for (final person in people.fromGroups) person.id], ['a']);
    await phone.stop();

    final next = await TestPhone.start(tester, FakeServer()..unreachable = true, database: name);
    expect([for (final person in next.repository.people.blocked!) person.id], ['z', them, 'old']);
    expect(next.repository.people.isBlocked(them), isTrue);
    await expectLater(next.repository.people.unblock(them), fails('network'));
    expect(next.repository.people.isBlocked(them), isTrue, reason: 'nothing changed');
    await next.stop();

    final again = await TestPhone.start(tester, server.fake, database: name);
    await again.repository.people.unblock(them);
    await settle(tester);
    expect(again.repository.people.isBlocked(them), isFalse);
    expect(again.repository.canWrite(again.chat('c1')), isTrue);
  });

  dataTest('members come in pages: owner, admins, then by name', (tester) async {
    final server = _Server(world());
    final all = [
      {...user('o', name: 'Ҷ'), 'role': 'owner'},
      {...user('ad', name: 'Я'), 'role': 'admin'},
      for (var i = 0; i < 128; i++) {...user('m$i', name: 'Н ${2000 - i}'), 'role': 'member'},
    ];
    server.answers['GET /v1/chats/g/members'] = (request) {
      final offset = int.parse(request.url.queryParameters['offset']!);
      final limit = int.parse(request.url.queryParameters['limit']!);
      return answer({'members': all.skip(offset).take(limit).toList(), 'total': all.length});
    };
    final name = newDatabase();
    final phone = await TestPhone.start(tester, server.fake, database: name);
    final people = phone.repository.people;
    expect(people.membersOf('g'), isNull);
    await people.loadMembers('g');
    var room = people.membersOf('g')!;
    expect((room.people.length, room.total, room.all), (100, 130, false));
    expect([for (final member in room.people.take(3)) member.user.id], ['o', 'ad', 'm97']);
    await people.loadMembers('g', more: true);
    room = people.membersOf('g')!;
    expect((room.people.length, room.total, room.all), (130, 130, true));
    await people.loadMembers('g', more: true);
    expect(server.times('GET', '/v1/chats/g/members'), 2, reason: 'there is no third page');
    expect(people.fromGroups.map((p) => p.id), contains('m5'));

    server.answers['POST /v1/chats/g/role'] = (_) => none;
    server.answers['DELETE /v1/chats/g/members/ad'] = (_) => none;
    await people.setAdmin('g', 'm0', true);
    await people.removePerson('g', 'ad');
    room = people.membersOf('g')!;
    expect([for (final member in room.people.take(2)) (member.user.id, member.role)],
        [('o', 'owner'), ('m0', 'admin')]);
    expect((room.total, room.all), (129, true));
    expect(server.bodies('POST', '/v1/chats/g/role'), [
      {'user_id': 'm0', 'role': 'admin'}
    ]);
    await phone.stop();

    final next = await TestPhone.start(tester, FakeServer()..unreachable = true, database: name);
    await expectLater(next.repository.people.loadMembers('g'), fails('network'));
    room = next.repository.people.membersOf('g')!;
    expect((room.people.length, room.total), (129, 129));
    expect(room.people.first.user.id, 'o');
  });

  dataTest('a reader of a channel is given its owner and admins, and is told so', (tester) async {
    final server = _Server(world());
    server.answers['GET /v1/chats/c/members'] = (_) => answer({
          'members': [
            {...user('o'), 'role': 'owner'}
          ],
          'total': 5000,
        });
    final phone = await TestPhone.start(tester, server.fake);
    await phone.repository.people.loadMembers('c');
    await phone.repository.people.loadMembers('c', more: true);
    final room = phone.repository.people.membersOf('c')!;
    expect((room.people.length, room.total, room.all), (1, 5000, false));
    expect(server.times('GET', '/v1/chats/c/members'), 1);
  });

  dataTest('a group needs somebody else, and says who could not be added', (tester) async {
    final server = _Server(world());
    server.answers['POST /v1/chats'] = (_) => answer({
          ...chat('new', kind: 'group', title: 'Дӯстон', members: [user(me), user('a')]),
          'refused': ['z'],
        }, 201);
    final phone = await TestPhone.start(tester, server.fake);
    final people = phone.repository.people;
    await expectLater(people.createGroup(title: 'Дӯстон', people: const []), fails('bad_request'));
    await expectLater(people.createGroup(title: 'Дӯстон', people: const [me]), fails('bad_request'));
    expect(server.times('POST', '/v1/chats'), 0);

    final made = await people.createGroup(title: ' Дӯстон ', people: ['a', 'z', 'a', me]);
    expect(made.chat.id, 'new');
    expect(made.refused, ['z']);
    expect(server.bodies('POST', '/v1/chats'), [
      {
        'kind': 'group',
        'title': 'Дӯстон',
        'member_ids': ['a', 'z'],
      }
    ]);
    expect(phone.repository.chats.map((c) => c.id), contains('new'));
  });

  dataTest('making, changing, joining and leaving', (tester) async {
    final server = _Server(world());
    final channel = chat('k', kind: 'channel', title: 'Хабар');
    server.answers['POST /v1/chats'] = (_) => answer(channel, 201);
    server.answers['PATCH /v1/chats/k'] = (_) => answer({...channel, 'title': 'Навид'});
    server.answers['POST /v1/chats/join'] =
        (_) => answer({...chat('j', kind: 'channel', title: 'Бозор'), 'can_post': false});
    server.answers['DELETE /v1/chats/j/members/$me'] = (_) => none;
    server.answers['DELETE /v1/chats/k/photo'] = (_) => answer(channel);
    server.answers['POST /v1/chats/g/members'] = (_) => answer({'refused': ['q']});
    final phone = await TestPhone.start(tester, server.fake);
    final people = phone.repository.people;

    expect((await people.createChannel(title: 'Хабар', username: '@Khabar', description: '')).id, 'k');
    expect(server.bodies('POST', '/v1/chats').single,
        {'kind': 'channel', 'title': 'Хабар', 'member_ids': <String>[], 'username': 'khabar'});
    await people.changeRoom('k', title: 'Навид', description: '', username: '');
    expect(server.bodies('PATCH', '/v1/chats/k').single,
        {'title': 'Навид', 'description': null, 'username': null});
    expect(phone.chat('k').title, 'Навид');
    await people.setRoomPhoto('k', null);
    expect(server.times('DELETE', '/v1/chats/k/photo'), 1);

    expect((await people.joinChannel('@bozor')).id, 'j');
    expect(phone.repository.canWrite(phone.chat('j')), isFalse);
    await people.leave('j');
    expect(phone.repository.chats.map((c) => c.id), isNot(contains('j')));

    expect(await people.addPeople('g', ['q', 'r']), ['q']);
    expect(server.bodies('POST', '/v1/chats/g/members').single, {
      'user_ids': ['q', 'r']
    });
  });

  dataTest('the pictures and files of a chat, the newest first', (tester) async {
    Json media(int seq, {bool deleted = false, String type = 'media'}) => {
          ...message(seq, deleted: deleted),
          'payload': {
            'type': type,
            'kind': 'image',
            'key': 'k$seq',
            'mime': 'image/jpeg',
            'size': 1,
            'duration_ms': 1,
          },
        };
    final fake = FakeServer()
      ..chats = [chat('c1', lastSeq: 6, last: message(6))]
      ..history['c1'] = [
        media(1),
        message(2),
        media(3),
        media(4, deleted: true),
        media(5, type: 'voice'),
        message(6),
      ];
    final phone = await TestPhone.start(tester, fake);
    await phone.repository.openChat('c1');
    await settle(tester);
    final people = phone.repository.people;
    expect([for (final m in await people.mediaIn('c1')) m.seq], [3, 1]);
    expect([for (final m in await people.mediaIn('c1', limit: 1)) m.seq], [3]);
    expect([for (final m in await people.mediaIn('c1', beforeSeq: 3)) m.seq], [1]);
  });

  group('The account', () {
    Json mine({String name = 'Фирӯз', String? about, String? username, List<String> phones = const ['device', 'other']}) => {
          'user': {...user(me, name: name, username: username), 'about': about},
          'devices': [
            for (final id in phones)
              {'id': id, 'name': 'телефон', 'platform': 'android', 'created_at': 1, 'last_seen_at': 2},
          ],
          'identities': [
            {'kind': 'email', 'value': 'firuz@example.tj', 'verified_at': 1}
          ],
        };

    dataTest('is asked for, changed, and there at the next start', (tester) async {
      final server = _Server(world());
      server.answers['GET /v1/me'] = (_) => answer(mine(about: 'салом', username: 'firuz'));
      server.answers['PATCH /v1/me'] = (request) {
        final changed = jsonDecode(request.body) as Json;
        // The answer to a change carries no lists.
        return answer({
          'user': {
            ...user(me, name: changed['display_name'] as String? ?? 'Фирӯз'),
            'about': changed['about'],
          },
        });
      };
      final name = newDatabase();
      final phone = await TestPhone.start(tester, server.fake, database: name);
      final account = phone.repository.account;
      expect(account.me, isNull);
      await account.loadMe();
      expect((account.me!.about, account.me!.user.username), ('салом', 'firuz'));
      expect([for (final device in account.devices!) device.id], ['device', 'other']);

      await account.change(name: ' Фирӯз Р. ', about: ' ', username: '');
      expect(server.bodies('PATCH', '/v1/me').single,
          {'display_name': 'Фирӯз Р.', 'about': null, 'username': null});
      expect(account.me!.user.displayName, 'Фирӯз Р.');
      expect(account.devices, hasLength(2), reason: 'the list of before stays');
      expect(phone.repository.nameOf(me), 'Фирӯз Р.');
      await account.change();
      expect(server.times('PATCH', '/v1/me'), 1);
      await phone.stop();

      final next = await TestPhone.start(tester, FakeServer()..unreachable = true, database: name);
      expect(next.repository.account.me!.user.displayName, 'Фирӯз Р.');
      expect(next.repository.account.devices, hasLength(2));
      await expectLater(next.repository.account.loadMe(), fails('network'));
      await expectLater(next.repository.account.change(name: 'x'), fails('network'));
      expect(next.repository.account.me!.user.displayName, 'Фирӯз Р.');
    });

    dataTest('other phones are signed out one by one or all', (tester) async {
      final server = _Server(world());
      var phones = ['device', 'b', 'c'];
      server.answers['GET /v1/me'] = (_) => answer(mine(phones: phones));
      server.answers['DELETE /v1/devices/b'] = (request) =>
          request.body.isEmpty ? refusal(403, 'code_required') : none;
      server.answers['DELETE /v1/devices/others'] = (_) {
        phones = ['device'];
        return none;
      };
      final phone = await TestPhone.start(tester, server.fake);
      final account = phone.repository.account;
      await account.loadDevices();
      await expectLater(account.signOutDevice('b'), fails('code_required'));
      expect(account.devices, hasLength(3));
      await account.signOutDevice('b', code: '123456');
      expect([for (final device in account.devices!) device.id], ['device', 'c']);
      await account.signOutOthers();
      expect([for (final device in account.devices!) device.id], ['device']);
    });

    Json invite(String code, int left, int at) => {
          'code': code,
          'max_uses': 3,
          'used_count': 3 - left,
          'remaining_uses': left,
          'created_at': at,
          'expires_at': null,
        };

    dataTest('the invitation is the newest with uses left, and a new one is made once', (tester) async {
      final server = _Server(world());
      var made = [invite('OLD', 2, 1), invite('NEW', 1, 5), invite('USED', 0, 9)];
      server.answers['GET /v1/auth/invites'] = (_) => answer({'invites': made});
      server.answers['POST /v1/auth/invites'] = (_) {
        made = [...made, invite('FRESH', 0, 20)];
        return answer(invite('FRESH', 3, 20), 201);
      };
      final name = newDatabase();
      final phone = await TestPhone.start(tester, server.fake, database: name);
      final account = phone.repository.account;
      expect(account.invite, isNull);
      await account.loadInvite();
      expect(account.invite!.code, 'NEW');
      expect(server.times('POST', '/v1/auth/invites'), 0);

      made = [invite('USED', 0, 9)];
      await Future.wait([account.loadInvite(), account.loadInvite()]);
      expect((account.invite!.code, account.invite!.remainingUses), ('FRESH', 3));
      expect(server.times('POST', '/v1/auth/invites'), 1);
      await account.loadInvite();
      expect(server.times('POST', '/v1/auth/invites'), 1, reason: 'not on every opening of the page');
      expect((account.invite!.code, account.invite!.remainingUses), ('FRESH', 0));
      await phone.stop();

      final next = await TestPhone.start(tester, FakeServer()..unreachable = true, database: name);
      expect(next.repository.account.invite!.code, 'FRESH');
    });

    dataTest('the link is asked for once, and serves without a network', (tester) async {
      final server = _Server(world());
      server.answers['GET /v1/me/link'] = (_) => answer({'token': 'Token-of-mine-123'});
      final name = newDatabase();
      final phone = await TestPhone.start(tester, server.fake, database: name);
      final account = phone.repository.account;
      expect(await Future.wait([account.linkToken(), account.linkToken()]),
          ['Token-of-mine-123', 'Token-of-mine-123']);
      await account.linkToken();
      expect(server.times('GET', '/v1/me/link'), 1);
      await phone.stop();
      final next = await TestPhone.start(tester, FakeServer()..unreachable = true, database: name);
      expect(await next.repository.account.linkToken(), 'Token-of-mine-123');
    });

    dataTest('somebody new is new until they wrote, and knows who invited them', (tester) async {
      const by = PublicUser(id: them, displayName: 'Нозанин');
      final phone = await TestPhone.start(tester, world(),
          arrival: const Arrival(newcomer: true, invitedBy: by));
      final account = phone.repository.account;
      expect(account.newcomer, isTrue);
      expect(account.invitedBy!.displayName, 'Нозанин');
      await phone.repository.sendText('c1', 'Салом');
      await settle(tester);
      expect(account.newcomer, isFalse);

      final other = await TestPhone.start(tester, world());
      expect(other.repository.account.newcomer, isFalse);
      expect(other.repository.account.invitedBy, isNull);
    });
  });

  dataTest('a photo of a room or of oneself goes up in two sizes and is counted', (tester) async {
    final server = _Server(world());
    final messenger = tester.binding.defaultBinaryMessenger;
    const channel = MethodChannel('sakina/phone');
    messenger.setMockMethodCallHandler(channel, (call) async => Uint8List(call.arguments['longestSide'] as int));
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Json put(String where) =>
        {'url': 'https://test/put/$where', 'method': 'PUT', 'headers': <String, String>{}};
    server.answers['POST /v1/photos'] =
        (_) => answer({'key': 'photo-key', 'large': put('large'), 'small': put('small')}, 201);
    server.answers['PUT /v1/me/photo'] = (_) => none;
    server.answers['PUT /v1/chats/g/photo'] =
        (_) => answer({...server.fake.chats.last, 'avatar_key': 'photo-key'});
    server.answers['DELETE /v1/me/photo'] = (_) => none;
    server.answers['GET /v1/me'] = (_) => answer({
          'user': user(me, avatarKey: 'photo-key'),
          'devices': <Json>[],
          'identities': <Json>[],
        });
    final phone = await TestPhone.start(tester, server.fake);
    final photo = PickedMedia(file: File('/nowhere/a.jpg'), name: 'a.jpg', mime: 'image/jpeg', size: 1);
    await phone.repository.people.setRoomPhoto('g', photo);
    expect(phone.chat('g').avatarKey, 'photo-key');
    expect(server.bodies('PUT', '/v1/chats/g/photo'), [
      {'key': 'photo-key'}
    ]);
    final account = phone.repository.account;
    await account.setPhoto(photo);
    expect(account.me!.user.avatarKey, 'photo-key');
    await account.setPhoto(null);
    expect(account.me!.user.avatarKey, isNull);
    expect(server.times('PUT', '/put/large'), 2);
  });
}
