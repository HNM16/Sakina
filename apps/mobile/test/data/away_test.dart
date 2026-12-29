// What happens to a chat while this phone cannot be reached: a message changed
// before the chat was in the list, a list that does not come, a chat this person
// is no longer in, and somebody written to for the first time.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/models.dart';

import 'support.dart';

void main() {
  useTestDatabases();

  Json brigade({int lastSeq = 0, Json? last}) => chat(
        'g',
        kind: 'group',
        title: 'Бригада',
        lastSeq: lastSeq,
        last: last,
        members: [user(me), user(them)],
      );

  group('A chat whose messages came before it', () {
    dataTest('asks for what was changed since', (tester) async {
      final server = FakeServer();
      final phone = await TestPhone.start(tester, server);
      // Two messages of a chat this phone does not know, and then silence.
      server.wire
        ..say('message', message(1, chat: 'new'))
        ..say('message', message(2, chat: 'new'))
        ..drop();
      server.unreachable = true;
      await settle(tester, const Duration(seconds: 1));

      // Meanwhile the first was changed and the second deleted.
      final changes = [
        message(1, chat: 'new', text: 'new words', edited: true, changeSeq: 1),
        message(2, chat: 'new', deleted: true, changeSeq: 2),
      ];
      server
        ..unreachable = false
        ..chats = [chat('new', lastSeq: 2, changeSeq: 2, hideSeq: 1)]
        ..onFrame = (wire, kind, data) {
          if (kind != 'sync') return false;
          final cursor = Json.from((data['cursors'] as List).single as Map);
          wire.say('sync', {
            'chat_id': 'new',
            'messages': <Json>[],
            'has_more': false,
            'changes': [
              for (final change in changes)
                if ((change['change_seq'] as int) > (cursor['change_seq'] as int)) change,
            ],
            'change_seq': 2,
            'hide_seq': 1,
            'more_changes': false,
          });
          return true;
        };
      await settle(tester, const Duration(seconds: 60));
      expect(server.frames('sync'), isNotEmpty);

      final here = await phone.store.loadMessages('new');
      expect(here.first.text, 'new words');
      expect(here.where((m) => !m.deleted), hasLength(1));
      expect(await phone.store.findMessages(['text']), isEmpty);
    });

    dataTest('is asked for again when the list does not come', (tester) async {
      final server = FakeServer();
      final phone = await TestPhone.start(tester, server);
      var asked = 0;
      server
        ..onRequest = (request) {
          if (request.url.path != '/v1/chats') return null;
          asked += 1;
          return asked < 4 ? refusal(500, 'internal') : null;
        }
        ..chats = [chat('new', lastSeq: 1, last: message(1, chat: 'new'))];
      server.wire.say('message', message(1, chat: 'new'));
      await settle(tester, const Duration(seconds: 1));
      expect(phone.repository.chats, isEmpty);
      for (var i = 0; i < 20; i++) {
        await settle(tester, const Duration(seconds: 1));
      }
      expect([for (final c in phone.repository.chats) c.id], ['new']);
      // And no further: it is here.
      for (var i = 0; i < 40; i++) {
        await settle(tester, const Duration(seconds: 1));
      }
      expect(asked, 4);
    });
  });

  group('Somebody taken out of a group', () {
    Future<List<Json>> gone(
      WidgetTester tester, {
      required void Function(FakeServer server) how,
      bool wrote = true,
      bool typed = true,
    }) async {
      final server = FakeServer()..chats = [brigade(lastSeq: 1), chat('c1')];
      final phone = await TestPhone.start(tester, server);
      final told = <Json>[];
      final hears = phone.repository.notices.listen(told.add);
      await phone.repository.openChat('g');
      await settle(tester);
      server.onFrame = (wire, kind, data) => kind == 'send';
      if (wrote) await phone.repository.sendText('g', 'Буду к семи');
      if (typed) await phone.repository.saveDraft('g', 'И ещё одно');
      await settle(tester);
      how(server);
      await settle(tester, const Duration(seconds: 2));
      expect([for (final c in phone.repository.chats) c.id], ['c1']);
      expect(await phone.store.unsentCount(), 0);
      unawaited(hears.cancel());
      return [
        for (final frame in told)
          if (frame['t'] == 'unsent_left') Json.from(frame['d'] as Map),
      ];
    }

    dataTest('is told what did not get out, with the words', (tester) async {
      final told = await gone(
        tester,
        how: (server) => server.wire.say('chat_removed', {'chat_id': 'g'}),
      );
      expect(told.single, {'name': 'Бригада', 'words': 'Буду к семи\n\nИ ещё одно'});
    });

    dataTest('is told the same when it is the next list that says so', (tester) async {
      final told = await gone(
        tester,
        how: (server) => server
          ..chats = [chat('c1')]
          ..wire.drop(),
      );
      expect(told.single['words'], 'Буду к семи\n\nИ ещё одно');
    });

    dataTest('hears nothing when nothing waited there', (tester) async {
      final told = await gone(
        tester,
        wrote: false,
        typed: false,
        how: (server) => server.wire.say('chat_removed', {'chat_id': 'g'}),
      );
      expect(told, isEmpty);
    });
  });

  group('Somebody written to for the first time without a connection', () {
    /// A phone that knows [them] from a group and has no chat with them.
    Future<(FakeServer, TestPhone, String)> away(WidgetTester tester) async {
      final server = FakeServer()..chats = [brigade()];
      final phone = await TestPhone.start(tester, server);
      server
        ..unreachable = true
        ..wire.drop();
      await settle(tester, const Duration(seconds: 1));
      final made = await phone.repository.people.chatWith(them);
      return (server, phone, made.id);
    }

    void makes(FakeServer server) => server.onRequest = (request) =>
        request.method == 'POST' && request.url.path == '/v1/chats'
            ? answer(chat('real'))
            : null;

    Future<void> back(WidgetTester tester, FakeServer server) async {
      server
        ..requests.clear()
        ..unreachable = false;
      for (var i = 0; i < 40; i++) {
        await settle(tester, const Duration(seconds: 1));
      }
    }

    dataTest('gets it when the connection is back, in the chat the server made',
        (tester) async {
      final (server, phone, id) = await away(tester);
      expect(id, startsWith(LocalStore.ahead));
      await phone.repository.openChat(id);
      await phone.repository.sendText(id, 'Салом');
      await phone.repository.saveDraft(id, 'и ещё');
      await settle(tester);
      expect(phone.chat(id).lastMessage?.text, 'Салом');
      expect(phone.repository.historyState(id).name, 'ready');
      expect(phone.repository.hasMoreHistory(id), isFalse);

      makes(server);
      await back(tester, server);
      expect(server.asked('POST', '/v1/chats').single.body, contains(them));
      expect(server.frames('send').single['chat_id'], 'real');
      expect(phone.repository.idNow(id), 'real');
      expect(phone.repository.chats.where((c) => c.isDirect).single.id, 'real');
      // The page that was opened before goes on with the same words.
      final now = phone.repository.idNow(id);
      expect(phone.repository.messagesFor(now).single.text, 'Салом');
      expect(phone.repository.messagesFor(now).single.state, MessageState.sent);
      expect(phone.repository.draftOf(id)?.text, 'и ещё');
      // Nothing of it was ever asked for under its own name.
      for (final sync in server.frames('sync')) {
        for (final cursor in sync['cursors'] as List) {
          expect((cursor as Map)['chat_id'], isNot(startsWith(LocalStore.ahead)));
        }
      }
      expect(
        server.requests.where((request) => request.url.path.contains('with')),
        isEmpty,
      );
    });

    dataTest('and what was only recorded waits there, also under the new name',
        (tester) async {
      final (server, phone, id) = await away(tester);
      final said = Recording(
        chatId: id,
        file: 'r1-0.m4a',
        durationMs: 19000,
        loudness: const [3, 9],
        at: DateTime(2026, 12, 27, 9),
      );
      await phone.repository.keepRecordings([said]);
      expect(phone.repository.draftOf(id)?.voiceMs, 19000);
      expect(await phone.repository.store.emptyAhead(), isEmpty);

      // Then a word is written, and the server makes the chat.
      await phone.repository.sendText(id, 'Салом');
      makes(server);
      await back(tester, server);
      expect(phone.repository.idNow(id), 'real');
      expect(phone.repository.draftOf('real')?.voiceMs, 19000);
      final left = (await phone.repository.recordingsLeft()).single;
      expect([left.chatId, left.file, ...left.loudness], ['real', 'r1-0.m4a', 3, 9]);

      // With the chat goes what waited in it.
      await phone.repository.letGoOf('real');
      expect(await phone.repository.store.recordings(), isEmpty);
    });

    dataTest('is not written to when nothing was said, and the chat goes',
        (tester) async {
      final (server, phone, id) = await away(tester);
      await phone.repository.openChat(id);
      phone.repository.closeChat(id);
      makes(server);
      await back(tester, server);
      expect(server.asked('POST', '/v1/chats'), isEmpty);
      expect([for (final c in phone.repository.chats) c.id], ['g']);
    });

    dataTest('keeps the words and the reason when the server says no', (tester) async {
      final (server, phone, id) = await away(tester);
      await phone.repository.openChat(id);
      final sent = (await phone.repository.sendText(id, 'Салом'))!;
      server.onRequest = (request) =>
          request.method == 'POST' ? refusal(403, 'forbidden') : null;
      await back(tester, server);
      expect(phone.repository.messagesFor(id).single.state, MessageState.failed);
      expect(phone.repository.refusalOf(sent)?.code, 'forbidden');
      expect(server.frames('send'), isEmpty);

      // Sent once more, it asks again.
      makes(server);
      await phone.repository.retrySend(id, sent);
      await settle(tester, const Duration(seconds: 1));
      expect(server.frames('send').single['chat_id'], 'real');
    });
  });

  group('A message that was refused', () {
    dataTest('still says why after the app was closed', (tester) async {
      final database = newDatabase();
      final server = FakeServer()..chats = [chat('c1')];
      final phone = await TestPhone.start(tester, server, database: database);
      server.onFrame = (wire, kind, data) {
        if (kind != 'send') return false;
        wire.say('error', {'code': 'blocked', 'message': 'no', 'ref': data['client_id']});
        return true;
      };
      final id = (await phone.repository.sendText('c1', 'Салом'))!;
      await settle(tester);
      expect(phone.repository.refusalOf(id)?.code, 'blocked');
      await phone.stop();

      final again = await TestPhone.start(tester, server, database: database, connect: false);
      expect(again.repository.refusalOf(id)?.code, 'blocked');
      await again.repository.discard('c1', id);
      await settle(tester);
      await again.stop();

      final later = await TestPhone.start(tester, server, database: database, connect: false);
      expect(later.repository.refusalOf(id), isNull);
    });
  });

  group('A message that has not left yet', () {
    dataTest('goes out with its new words', (tester) async {
      final server = FakeServer()..chats = [chat('c1')];
      final phone = await TestPhone.start(tester, server);
      server
        ..unreachable = true
        ..wire.drop();
      await settle(tester);
      final id = (await phone.repository.sendText('c1', 'Буду к семи'))!;
      await phone.repository.rewrite('c1', id, 'Буду к восьми');
      server.unreachable = false;
      for (var i = 0; i < 40; i++) {
        await settle(tester, const Duration(seconds: 1));
      }
      expect((server.frames('send').single['payload'] as Map)['text'], 'Буду к восьми');
    });

    dataTest('is changed after it, when it was already on its way', (tester) async {
      final server = FakeServer()..chats = [chat('c1')];
      final phone = await TestPhone.start(tester, server);
      Json? held;
      server
        ..onFrame = (wire, kind, data) {
          if (kind != 'send') return false;
          held = data;
          return true;
        }
        ..onRequest = (request) => request.method == 'PATCH'
            ? answer({
                'message': message(1, from: me, clientId: held!['client_id'] as String,
                    text: 'Буду к восьми', edited: true, changeSeq: 1),
              })
            : null;
      await phone.repository.openChat('c1');
      final id = (await phone.repository.sendText('c1', 'Буду к семи'))!;
      await settle(tester);
      expect(held, isNotNull);
      await phone.repository.rewrite('c1', id, 'Буду к восьми');
      server.wire.say('sent', {
        'client_id': id,
        'chat_id': 'c1',
        'id': 'id-c1-1',
        'seq': 1,
        'created_at': 1754553601000,
      });
      await settle(tester);
      expect(server.requests.where((r) => r.method == 'PATCH'), hasLength(1));
      expect(phone.repository.messageAt('c1', 1)?.text, 'Буду к восьми');
    });
  });
}
