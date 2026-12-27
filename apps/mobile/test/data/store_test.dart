// The database on the phone: how an older one is taken over, what a chat opens
// with, and whose messages these are.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support.dart';

/// The database as version 2 of the app made it.
Future<void> makeVersion2(String name, Future<void> Function(Database db) fill) async {
  final db = await databaseFactory.openDatabase(
    p.join(await databaseFactory.getDatabasesPath(), name),
    options: OpenDatabaseOptions(
      version: 2,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE chats (
            id TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            title TEXT,
            last_seq INTEGER NOT NULL DEFAULT 0,
            read_up_to_seq INTEGER NOT NULL DEFAULT 0,
            members_json TEXT NOT NULL,
            member_count INTEGER NOT NULL DEFAULT 0,
            role TEXT NOT NULL DEFAULT 'member',
            can_post INTEGER NOT NULL DEFAULT 1,
            username TEXT,
            description TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE messages (
            client_id TEXT PRIMARY KEY,
            chat_id TEXT NOT NULL,
            sender_id TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            id TEXT,
            seq INTEGER,
            state TEXT NOT NULL DEFAULT 'sent'
          )
        ''');
        await db.execute(
          'CREATE INDEX messages_chat_recent ON messages (chat_id, created_at DESC)',
        );
      },
    ),
  );
  await fill(db);
  await db.close();
}

Message kept(int seq, {String chat = 'c1', String from = them, String? clientId}) =>
    Message.fromJson(message(seq, chat: chat, from: from, clientId: clientId));

Message waiting(String clientId, {String chat = 'c1', int at = 0, String text = 'waits'}) =>
    Message(
      clientId: clientId,
      chatId: chat,
      senderId: me,
      payload: {'type': 'text', 'text': text},
      createdAt: DateTime.fromMillisecondsSinceEpoch(1754563600000 + at),
      state: MessageState.pending,
    );

ChatSummary summary(
  String id, {
  int lastSeq = 0,
  int read = 0,
  int unread = 0,
  bool archived = false,
  bool pinned = false,
}) =>
    ChatSummary.fromJson(chat(
      id,
      lastSeq: lastSeq,
      read: read,
      unread: unread,
      archived: archived,
      pinned: pinned,
    ));

void main() {
  useTestDatabases();

  test('a version 2 database opens as version 3 with every message in it', () async {
    final name = newDatabase();
    await makeVersion2(name, (db) async {
      await db.insert('chats', {
        'id': 'c1',
        'kind': 'group',
        'title': 'Оила',
        'last_seq': 3,
        'read_up_to_seq': 2,
        'members_json': jsonEncode([user(me), user(them, name: 'Нозанин')]),
        'member_count': 2,
        'role': 'owner',
        'can_post': 1,
        'description': 'about',
      });
      for (final n in range(1, 3)) {
        await db.insert('messages', {
          'client_id': 'k$n',
          'chat_id': 'c1',
          'sender_id': them,
          'payload_json': jsonEncode({'type': 'text', 'text': 'text $n'}),
          'created_at': 1000 + n,
          'id': 'id$n',
          'seq': n,
          'state': 'sent',
        });
      }
      for (final (id, state) in [('w', 'pending'), ('f', 'failed')]) {
        await db.insert('messages', {
          'client_id': id,
          'chat_id': 'c1',
          'sender_id': me,
          'payload_json': jsonEncode({'type': 'text', 'text': id}),
          'created_at': 2000,
          'state': state,
        });
      }
    });

    final store = await LocalStore.open(name: name);
    final messages = await store.loadMessages('c1');
    expect([for (final m in messages) m.text], ['text 1', 'text 2', 'text 3', 'w', 'f']);
    expect([for (final m in messages) m.seq], [1, 2, 3, null, null]);
    expect([for (final m in messages) m.state], [
      MessageState.sent,
      MessageState.sent,
      MessageState.sent,
      MessageState.pending,
      MessageState.failed,
    ]);

    final chat = (await store.loadChats()).single;
    expect(chat.title, 'Оила');
    expect(chat.role, 'owner');
    expect(chat.description, 'about');
    expect(chat.unread, 1);
    expect(chat.lastMessage?.text, 'f');
    expect((await store.syncCursors()).single,
        (chatId: 'c1', lastSeq: 3, changeSeq: 0, hideSeq: 0));
    expect({for (final person in await store.loadPeople()) person.id: person.displayName},
        {me: 'Name of me', them: 'Нозанин'});
    expect(await store.unsentCount(), 2);
    await store.close();
  });

  test('a new database and one from version 2 have the same columns', () async {
    final upgraded = newDatabase();
    await makeVersion2(upgraded, (_) async {});
    await (await LocalStore.open(name: upgraded)).close();
    final fresh = newDatabase();
    await (await LocalStore.open(name: fresh)).close();

    Future<Map<String, Set<Object?>>> columns(String name) async {
      final db = await databaseFactory
          .openDatabase(p.join(await databaseFactory.getDatabasesPath(), name));
      final found = {
        for (final table in ['chats', 'messages', 'people', 'facts'])
          table: {
            for (final row in await db.rawQuery('PRAGMA table_info($table)')) row['name'],
          },
      };
      await db.close();
      return found;
    }

    expect(await columns(upgraded), await columns(fresh));
  });

  test('a chat of 250 messages opens with the newest hundred, in order', () async {
    final store = await LocalStore.open(name: newDatabase());
    await store.takeList([summary('c1', lastSeq: 250, read: 250)], selfId: me);
    await store.receive([for (final n in range(1, 250)) kept(n)], selfId: me);
    await store.putOutgoing(waiting('w'));

    final opened = await store.loadMessages('c1');
    expect([for (final m in opened) m.seq], [...range(151, 250), null]);
    final older = await store.loadOlder('c1', before: 151);
    expect([for (final m in older) m.seq], range(101, 150));
    await store.close();
  });

  test('a page that starts after a gap is what the chat opens with', () async {
    final store = await LocalStore.open(name: newDatabase());
    await store.takeList([summary('c1', lastSeq: 10)], selfId: me);
    await store.receive([for (final n in range(1, 10)) kept(n)], selfId: me);

    final page = await store.receiveNewestPage(
      'c1',
      [for (final n in range(51, 60)) kept(n)],
      selfId: me,
    );
    expect(page.moved, isTrue);
    expect([for (final m in await store.loadMessages('c1')) m.seq], range(51, 60));
    expect(await store.loadOlder('c1', before: 51), isEmpty);

    // What was between comes, and the two runs are one.
    await store.receive([for (final n in range(11, 50)) kept(n)], selfId: me);
    expect([for (final m in await store.loadMessages('c1')) m.seq], range(1, 60));
    await store.close();
  });

  test('a message takes the place of another only with its chat, its id and its sender',
      () async {
    final store = await LocalStore.open(name: newDatabase());
    await store.takeList([summary('c1'), summary('c2')], selfId: me);
    await store.receive([
      kept(1, clientId: 'same'),
      kept(1, chat: 'c2', clientId: 'same'),
    ], selfId: me);
    final refused =
        await store.receive([kept(2, clientId: 'same', from: 'third')], selfId: me);
    expect(refused, isEmpty);
    expect((await store.loadMessages('c1')).single.senderId, them);
    expect((await store.loadMessages('c1')).single.seq, 1);
    expect((await store.loadMessages('c2')).single.seq, 1);
    await store.close();
  });

  test('pinned chats come first, then the one with the latest message', () async {
    final store = await LocalStore.open(name: newDatabase());
    await store.takeList([
      summary('old', lastSeq: 1),
      summary('new', lastSeq: 9),
      summary('pinned', pinned: true),
    ], selfId: me);
    await store.receive([kept(1, chat: 'old'), kept(9, chat: 'new')], selfId: me);
    expect([for (final c in await store.loadChats()) c.id], ['pinned', 'new', 'old']);
    await store.close();
  });

  test('what a person did not get out stays for them and for nobody else', () async {
    final store = await LocalStore.open(name: newDatabase());
    await store.claim(me);
    await store.takeList([summary('c1', lastSeq: 1)], selfId: me);
    await store.receive([kept(1)], selfId: me);
    await store.putOutgoing(waiting('w'));

    await store.keepOnlyUnsent();
    expect(await store.loadChats(), isEmpty);
    await store.claim(me);
    expect([for (final m in await store.pendingMessages()) m.clientId], ['w']);

    await store.claim(them);
    expect(await store.countRows(), {'chats': 0, 'messages': 0, 'people': 0, 'facts': 1});
    await store.close();
  });

  test('nothing is left after clearing', () async {
    final store = await LocalStore.open(name: newDatabase());
    await store.claim(me);
    await store.takeList([summary('c1', lastSeq: 1)], selfId: me);
    await store.putPeople([const PublicUser(id: them, displayName: 'Нозанин')]);
    await store.receive([kept(1)], selfId: me);
    await store.putOutgoing(waiting('w'));
    await store.clear();
    expect(await store.countRows(), {'chats': 0, 'messages': 0, 'people': 0, 'facts': 0});
    await store.close();
  });
}
