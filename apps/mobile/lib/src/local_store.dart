import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'account_models.dart';
import 'models.dart';
import 'search_words.dart';
import 'settings.dart' show LoadSort;

/// Where a phone got to in one chat, as the `sync` frame says it.
typedef Cursor = ({String chatId, int lastSeq, int changeSeq, int hideSeq});

/// An answer of the server that is kept whole, and when it came.
typedef Kept = ({Object? json, DateTime at});

/// A file on this phone that can be had again from storage.
typedef KeptFile = ({String name, LoadSort sort, int size, DateTime usedAt});

/// What came of a `changed` frame.
enum ChangeResult {
  /// The message is as the server has it, or is not one this phone keeps.
  done,

  /// Something before it is missing here: ask with a `sync`.
  behind,
}

/// The device's copy of the world.
///
/// The rule this file exists to enforce: **the UI reads only from here.** The
/// network layer's entire job is to write into this database; widgets never
/// render a network response directly. That is what makes the app instant on a
/// slow link and usable with no link at all — and it is a discipline that has to
/// hold from the first screen, because it cannot be introduced later.
///
/// ## Runs of messages
///
/// `seq` is gapless in a chat, so what a phone holds is a set of unbroken runs.
/// `chats.synced_seq` is the message up to which everything new has arrived: the
/// next `sync` asks for what comes after it. The run it stands in is what a chat
/// opens with, so a conversation is never shown with a silent gap in it; the
/// older runs come back into view as they are joined by reading further up.
///
/// The SQL stays within what the SQLite of Android 7 knows: no upsert, no window
/// functions.
class LocalStore {
  LocalStore._(this._db);

  final Database _db;

  static const version = 4;

  /// How many messages a chat opens with.
  static const pageSize = 100;

  /// What the id of a chat begins with that is on this phone alone: somebody was
  /// written to for the first time while the server could not be asked for a
  /// chat with them. Their own id follows. The server's ids never look like it.
  static const ahead = 'with:';

  static Future<LocalStore> open({String name = 'sakina.db'}) async {
    final path = p.join(await getDatabasesPath(), name);
    final db = await openDatabase(
      path,
      version: version,
      onConfigure: (db) async {
        try {
          // What is deleted is also overwritten in the file.
          await db.rawQuery('PRAGMA secure_delete = ON');
        } catch (_) {
          // A SQLite without it deletes as it always did.
        }
      },
      onCreate: (db, _) async {
        await db.execute(_createChats);
        await _createMessages(db);
        await _createPeopleAndFacts(db);
        await _toVersion4(db);
        await db.insert('facts', {'name': _folded, 'value': '1'});
      },
      // An upgrade rather than a wipe: the local database IS the UI's source of
      // truth (see the rule at the end of docs/UX.md), so dropping it on an app
      // update would empty every conversation until the first successful sync —
      // on a bad connection, that is a user staring at nothing.
      onUpgrade: (db, from, to) async {
        if (from < 2) await _toVersion2(db);
        if (from < 3) await _toVersion3(db);
        if (from < 4) await _toVersion4(db);
      },
    );
    return LocalStore._(db);
  }

  /// The folder the database is in.
  String get folder => p.dirname(_db.path);

  static const _createChats = '''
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
      description TEXT,
      unread INTEGER NOT NULL DEFAULT 0,
      others_read_up_to_seq INTEGER NOT NULL DEFAULT 0,
      change_seq INTEGER NOT NULL DEFAULT 0,
      hide_seq INTEGER NOT NULL DEFAULT 0,
      muted INTEGER NOT NULL DEFAULT 0,
      pinned INTEGER NOT NULL DEFAULT 0,
      archived INTEGER NOT NULL DEFAULT 0,
      archived_at_seq INTEGER NOT NULL DEFAULT 0,
      blocked INTEGER NOT NULL DEFAULT 0,
      avatar_key TEXT,
      synced_seq INTEGER NOT NULL DEFAULT 0
    )
  ''';

  static Future<void> _createMessages(Database db) async {
    // The key mirrors the server's uniqueness rule, so a replayed message
    // collapses onto the existing row on this side too.
    await db.execute('''
      CREATE TABLE messages (
        chat_id TEXT NOT NULL,
        client_id TEXT NOT NULL,
        sender_id TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        id TEXT,
        seq INTEGER,
        state TEXT NOT NULL DEFAULT 'sent',
        edited_at INTEGER,
        deleted INTEGER NOT NULL DEFAULT 0,
        change_seq INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (chat_id, client_id)
      )
    ''');
    // Serves a chat's page, its newest message and the search for a gap.
    await db.execute('CREATE INDEX messages_chat_seq ON messages (chat_id, seq)');
    // Only what has not left yet, so it stays tiny whatever the history.
    await db.execute(
      "CREATE INDEX messages_outbox ON messages (created_at) WHERE state <> 'sent'",
    );
  }

  static Future<void> _createPeopleAndFacts(Database db) async {
    // The last name known for everybody ever seen in a chat, those who left too.
    await db.execute('''
      CREATE TABLE people (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        username TEXT,
        avatar_key TEXT
      )
    ''');
    await db.execute('CREATE TABLE facts (name TEXT PRIMARY KEY, value TEXT)');
  }

  /// The group and channel columns.
  static Future<void> _toVersion2(Database db) async {
    for (final column in const [
      'member_count INTEGER NOT NULL DEFAULT 0',
      "role TEXT NOT NULL DEFAULT 'member'",
      'can_post INTEGER NOT NULL DEFAULT 1',
      'username TEXT',
      'description TEXT',
    ]) {
      await db.execute('ALTER TABLE chats ADD COLUMN $column');
    }
  }

  /// Messages by chat and client id, changes and deletions, the settings of a
  /// chat, and the people table.
  static Future<void> _toVersion3(Database db) async {
    for (final column in const [
      'unread INTEGER NOT NULL DEFAULT 0',
      'others_read_up_to_seq INTEGER NOT NULL DEFAULT 0',
      'change_seq INTEGER NOT NULL DEFAULT 0',
      'hide_seq INTEGER NOT NULL DEFAULT 0',
      'muted INTEGER NOT NULL DEFAULT 0',
      'pinned INTEGER NOT NULL DEFAULT 0',
      'archived INTEGER NOT NULL DEFAULT 0',
      'archived_at_seq INTEGER NOT NULL DEFAULT 0',
      'blocked INTEGER NOT NULL DEFAULT 0',
      'avatar_key TEXT',
      'synced_seq INTEGER NOT NULL DEFAULT 0',
    ]) {
      await db.execute('ALTER TABLE chats ADD COLUMN $column');
    }

    await db.execute('ALTER TABLE messages RENAME TO messages_before');
    for (final index in const [
      'messages_chat_seq',
      'messages_outbox',
      'messages_chat_recent',
    ]) {
      await db.execute('DROP INDEX IF EXISTS $index');
    }
    await _createMessages(db);
    await db.execute('''
      INSERT INTO messages (chat_id, client_id, sender_id, payload_json, created_at, id, seq, state)
      SELECT chat_id, client_id, sender_id, payload_json, created_at, id, seq, state
      FROM messages_before ORDER BY rowid
    ''');
    await db.execute('DROP TABLE messages_before');

    await db.execute('''
      UPDATE chats SET
        unread = MAX(last_seq - read_up_to_seq, 0),
        synced_seq = COALESCE((SELECT MAX(seq) FROM messages WHERE chat_id = chats.id), last_seq)
    ''');

    await _createPeopleAndFacts(db);
    final rows = await db.query('chats', columns: ['members_json']);
    final batch = db.batch();
    for (final row in rows) {
      for (final person in ChatSummary.membersFrom(row['members_json'] as String)) {
        batch.insert('people', _personRow(person), conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
    await batch.commit(noResult: true);
  }

  /// Drafts, what was heard, cards, members, whole answers, the files on the
  /// phone, what the mobile network was used for, the words of each message as a
  /// search reads them, the direct chats in which this person has written, and
  /// where a group starts for them.
  static Future<void> _toVersion4(Database db) async {
    for (final column in const ['history_after_seq', 'new_members_see_history']) {
      await db.execute('ALTER TABLE chats ADD COLUMN $column INTEGER NOT NULL DEFAULT 0');
    }
    await db.execute('ALTER TABLE messages ADD COLUMN fold TEXT');
    // Everything a search has to read, newest first, without the messages
    // themselves. NULL is a message from before this version that was not folded
    // yet: see [foldOld].
    await db.execute(
      'CREATE INDEX messages_words ON messages (created_at, chat_id, fold)'
      " WHERE fold <> ''",
    );
    await db.execute('ALTER TABLE chats ADD COLUMN answered INTEGER NOT NULL DEFAULT 0');
    await db.execute('''
      UPDATE chats SET answered = 1 WHERE EXISTS (
        SELECT 1 FROM messages m WHERE m.chat_id = chats.id AND m.seq IS NOT NULL
          AND m.sender_id = (SELECT value FROM facts WHERE name = 'owner')
          AND instr(m.payload_json, '"type":"system"') = 0
      )
    ''');

    await db.execute('''
      CREATE TABLE drafts (
        chat_id TEXT PRIMARY KEY,
        text TEXT NOT NULL,
        reply_to_seq INTEGER,
        at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE heard (
        chat_id TEXT NOT NULL,
        client_id TEXT NOT NULL,
        PRIMARY KEY (chat_id, client_id)
      )
    ''');
    await db.execute('CREATE TABLE opened (chat_id TEXT PRIMARY KEY, at INTEGER NOT NULL)');
    await db.execute('''
      CREATE TABLE cards (
        id TEXT PRIMARY KEY,
        json TEXT NOT NULL,
        read_at INTEGER NOT NULL
      )
    ''');
    // Who they are is in `people`.
    await db.execute('''
      CREATE TABLE members (
        chat_id TEXT NOT NULL,
        user_id TEXT NOT NULL,
        role TEXT NOT NULL,
        PRIMARY KEY (chat_id, user_id)
      )
    ''');
    await db.execute('''
      CREATE TABLE rooms (
        chat_id TEXT PRIMARY KEY,
        total INTEGER NOT NULL,
        read_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE answers (
        name TEXT PRIMARY KEY,
        json TEXT NOT NULL,
        read_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE files (
        name TEXT PRIMARY KEY,
        sort TEXT NOT NULL,
        size INTEGER NOT NULL,
        used_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE used (
        day TEXT NOT NULL,
        sort TEXT NOT NULL,
        bytes INTEGER NOT NULL,
        PRIMARY KEY (day, sort)
      )
    ''');
  }

  // ---------------------------------------------------------------- whose it is

  static const _owner = 'owner';

  /// The words of every message here are folded.
  static const _folded = 'folded';
  static const _updatedAt = 'updated_at';

  /// Every table that holds something of a person. `used` is not among them: it
  /// says how much of the phone's mobile network was used on which day, and its
  /// month goes on whoever signs in.
  static const _personal = [
    'messages',
    'chats',
    'people',
    'facts',
    'drafts',
    'heard',
    'opened',
    'cards',
    'members',
    'rooms',
    'answers',
    'files',
  ];

  /// Says who is signed in. What another person left here is removed; what this
  /// one wrote and did not get out stays, and goes out under their name. True
  /// when somebody else was here before.
  Future<bool> claim(String userId) async {
    final before = await _fact(_owner);
    if (before == userId) return false;
    if (before != null) await clear();
    await _db.delete(
      'messages',
      where: "state <> 'sent' AND sender_id <> ?",
      whereArgs: [userId],
    );
    await _setFact(_owner, userId);
    return before != null;
  }

  Future<String?> _fact(String name) async {
    final rows = await _db.query('facts', where: 'name = ?', whereArgs: [name]);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> _setFact(String name, String value) => _db.insert(
        'facts',
        {'name': name, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  /// Removes everything but what this person wrote and did not get out, the
  /// messages and the drafts, for a sign-in that the server ended. Which voices
  /// were heard stays too: nobody but this phone knows it.
  Future<void> keepOnlyUnsent() async {
    final batch = _db.batch()
      ..delete('messages', where: "state = 'sent'")
      ..delete('facts', where: 'name = ?', whereArgs: [_updatedAt]);
    for (final table in _personal) {
      if (const {'messages', 'facts', 'drafts', 'heard'}.contains(table)) continue;
      batch.delete(table);
    }
    await batch.commit(noResult: true);
    _membersOf.clear();
  }

  Future<void> clear() async {
    final batch = _db.batch();
    for (final table in _personal) {
      batch.delete(table);
    }
    await batch.commit(noResult: true);
    _membersOf.clear();
  }

  Future<void> close() => _db.close();

  // ---------------------------------------------------------------- the chats

  /// The whole list as `ready` brings it: a chat that is not in it is gone, and
  /// what was in it goes too. Gives the chats read further here than the server
  /// knows, with how far.
  Future<Map<String, int>> takeList(List<ChatSummary> chats, {required String selfId}) async {
    final present = {for (final chat in chats) chat.id};
    return _db.transaction((txn) async {
      final gone = <String>{
        for (final row in await txn.rawQuery('SELECT id FROM chats')) row['id'] as String,
        for (final row in await txn.rawQuery(
          "SELECT chat_id FROM messages WHERE state <> 'sent'"
          ' UNION SELECT chat_id FROM drafts UNION SELECT chat_id FROM heard'
          ' UNION SELECT chat_id FROM opened UNION SELECT chat_id FROM rooms',
        ))
          row['chat_id'] as String,
      }
        ..removeAll(present)
        ..removeWhere((id) => id.startsWith(ahead));
      for (final chatId in gone) {
        await _remove(txn, chatId);
      }
      return _takeSummaries(txn, chats, selfId);
    });
  }

  /// Some chats as the server now has them. Gives the same as [takeList].
  Future<Map<String, int>> upsertChats(
    List<ChatSummary> chats, {
    required String selfId,
  }) =>
      _db.transaction((txn) => _takeSummaries(txn, chats, selfId));

  Future<Map<String, int>> _takeSummaries(
    Transaction txn,
    List<ChatSummary> chats,
    String selfId,
  ) async {
    final readFurther = <String, int>{};

    for (final chat in chats) {
      final rows = await txn.query('chats', where: 'id = ?', whereArgs: [chat.id]);
      final held = rows.isEmpty ? null : rows.first;
      if (chat.historyAfterSeq > 0) await _removeUpTo(txn, chat.id, chat.historyAfterSeq);
      final holdsNothing = await _newestSeq(txn, chat.id) == null;

      final last = chat.lastMessage;
      if (last != null) await _merge(txn, chat.id, [last]);

      final lastSeq = max(chat.lastSeq, (held?['last_seq'] as int?) ?? 0);
      final read = max(chat.readUpToSeq, (held?['read_up_to_seq'] as int?) ?? 0);
      if (read > chat.readUpToSeq) readFurther[chat.id] = read;

      // The server's count is of what it had when it wrote the summary. What
      // arrived here since is counted on top of it.
      var unread = chat.unread;
      if (lastSeq > chat.lastSeq) {
        unread += await _countWaiting(txn, chat.id, selfId, after: max(read, chat.lastSeq));
      }
      if (read > chat.readUpToSeq) {
        unread = await _unreadAfter(txn, chat.id, selfId, read, lastSeq, unread);
      }

      final row = chat.toRow()
        ..['last_seq'] = lastSeq
        ..['read_up_to_seq'] = read
        ..['unread'] = unread
        // A message that was read stays read.
        ..['others_read_up_to_seq'] =
            max(chat.othersReadUpToSeq, (held?['others_read_up_to_seq'] as int?) ?? 0)
        // The kept numbers are moved by changes alone, except in a chat this
        // phone holds nothing of: its history comes as things are. Messages that
        // were here before their chat was are older than it, so all that was
        // changed since is asked for.
        ..['change_seq'] = holdsNothing ? chat.changeSeq : held?['change_seq'] ?? 0
        ..['hide_seq'] = holdsNothing ? chat.hideSeq : held?['hide_seq'] ?? 0
        ..['synced_seq'] = holdsNothing ? chat.lastSeq : held?['synced_seq'] ?? chat.lastSeq
        ..['archived_at_seq'] = chat.lastSeq
        ..['archived'] = chat.archived && (chat.muted || lastSeq <= chat.lastSeq) ? 1 : 0
        ..['answered'] =
            held?['answered'] == 1 || last != null && _says(last, selfId) ? 1 : 0;
      await txn.insert('chats', row, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    return readFurther;
  }

  Future<void> setBlocked(String chatId, {required bool blocked}) => _db.update(
        'chats',
        {'blocked': blocked ? 1 : 0},
        where: 'id = ?',
        whereArgs: [chatId],
      );

  /// Whether [selfId] wrote this, and it is not a notice of what they did.
  static bool _says(Message message, String selfId) =>
      message.senderId == selfId && message.type != 'system';

  /// Keeps a chat that is on this phone alone, see [ahead].
  Future<void> putAhead(ChatSummary chat) => _db.insert(
        'chats',
        chat.toRow(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

  /// The server has made the chat [from] was ahead of: all of it is [to] now.
  Future<void> becomes(String from, String to) => _db.transaction((txn) async {
        for (final table in const ['messages', 'drafts', 'heard', 'opened']) {
          await txn.rawUpdate(
            'UPDATE OR IGNORE $table SET chat_id = ? WHERE chat_id = ?',
            [to, from],
          );
        }
        await _remove(txn, from);
      });

  /// The chats of this phone alone in which nothing was written or said after
  /// all.
  Future<List<String>> emptyAhead() async {
    final said = {for (final one in await recordings()) one.chatId};
    return [
      for (final row in await _db.rawQuery(
        "SELECT id FROM chats WHERE id LIKE '$ahead%'"
        ' AND NOT EXISTS (SELECT 1 FROM messages WHERE chat_id = chats.id)'
        ' AND NOT EXISTS (SELECT 1 FROM drafts WHERE chat_id = chats.id)',
      ))
        if (!said.contains(row['id'])) row['id'] as String,
    ];
  }

  /// What was written in the chats that are not among [present], or in [only],
  /// and did not get out: the words of each message, then those still in the
  /// field.
  Future<Map<String, List<String>>> unsentWords({Set<String>? present, String? only}) async {
    final left = <String, List<String>>{};
    void take(String chatId, String words) {
      if (only != null && chatId != only) return;
      if (present != null && (present.contains(chatId) || chatId.startsWith(ahead))) return;
      (left[chatId] ??= []).add(words);
    }

    for (final row in await _db.rawQuery(
      "SELECT * FROM messages WHERE state <> 'sent' ORDER BY created_at, rowid",
    )) {
      final message = Message.fromRow(row);
      take(message.chatId, message.isMedia ? message.caption ?? '' : message.text);
    }
    for (final MapEntry(key: chatId, value: draft) in (await loadDrafts()).entries) {
      take(chatId, draft.text);
    }
    for (final one in await recordings()) {
      take(one.chatId, '');
    }
    return left;
  }

  /// Leaving, or being removed.
  ///
  /// The messages go with the chat. Keeping them would mean a "deleted" chat's
  /// history quietly occupying the phone forever, and being re-added would
  /// resurrect it from a cache rather than from the server — which is where the
  /// history the user is actually entitled to now lives.
  Future<void> removeChat(String chatId) =>
      _db.transaction((txn) => _remove(txn, chatId));

  Future<void> _remove(Transaction txn, String chatId) async {
    for (final table in const ['messages', 'drafts', 'heard', 'opened', 'members', 'rooms']) {
      await txn.delete(table, where: 'chat_id = ?', whereArgs: [chatId]);
    }
    await txn.delete('chats', where: 'id = ?', whereArgs: [chatId]);
    _membersOf.remove(chatId);
  }

  /// The chat starts for this person after [seq]. What is here from before goes:
  /// they were taken out and added again while this phone was away, and it is not
  /// told when one of those messages is changed or deleted.
  static Future<void> _removeUpTo(Transaction txn, String chatId, int seq) async {
    await txn.rawDelete(
      'DELETE FROM heard WHERE chat_id = ? AND client_id IN'
      ' (SELECT client_id FROM messages WHERE chat_id = ? AND seq <= ?)',
      [chatId, chatId, seq],
    );
    await txn.delete('messages', where: 'chat_id = ? AND seq <= ?', whereArgs: [chatId, seq]);
  }

  /// Decoding every member of every chat again for one new message is most of
  /// the cost of [loadChats]; the text they come from rarely changes.
  final Map<String, (String, List<PublicUser>)> _membersOf = {};

  /// One query, not one per chat: pinned chats first, then the latest.
  ///
  /// The newest message is what has not left yet, or else the highest `seq` that
  /// was not deleted. Each half is one step down an index.
  Future<List<ChatSummary>> loadChats() async {
    final rows = await _db.rawQuery(
      'SELECT c.*,'
      // Whether the whole of a chat nobody has answered in is here.
      " CASE WHEN c.kind = 'direct' AND c.answered = 0 AND c.last_seq > 0 THEN"
      '   (SELECT COUNT(*) FROM messages WHERE chat_id = c.id AND seq IS NOT NULL) = c.last_seq'
      ' END AS stranger,'
      '       m.client_id AS m_client_id, m.sender_id AS m_sender_id,'
      '       m.payload_json AS m_payload_json, m.created_at AS m_created_at,'
      '       m.id AS m_id, m.seq AS m_seq, m.state AS m_state,'
      '       m.edited_at AS m_edited_at, m.change_seq AS m_change_seq '
      'FROM chats c '
      'LEFT JOIN messages m ON m.rowid = COALESCE('
      '  (SELECT rowid FROM messages WHERE chat_id = c.id AND seq IS NULL'
      '   ORDER BY created_at DESC, rowid DESC LIMIT 1),'
      '  (SELECT rowid FROM messages WHERE chat_id = c.id AND seq IS NOT NULL AND deleted = 0'
      '   ORDER BY seq DESC LIMIT 1)'
      ') '
      'ORDER BY c.pinned DESC, COALESCE(m.created_at, 0) DESC, c.id',
    );

    return rows.map((row) {
      final last = row['m_client_id'] == null
          ? null
          : Message.fromRow(<String, dynamic>{
              'client_id': row['m_client_id'],
              'chat_id': row['id'],
              'sender_id': row['m_sender_id'],
              'payload_json': row['m_payload_json'],
              'created_at': row['m_created_at'],
              'id': row['m_id'],
              'seq': row['m_seq'],
              'state': row['m_state'],
              'edited_at': row['m_edited_at'],
              'change_seq': row['m_change_seq'],
            });
      final id = row['id'] as String;
      final json = row['members_json'] as String;
      var members = _membersOf[id];
      if (members == null || members.$1 != json) {
        _membersOf[id] = members = (json, ChatSummary.membersFrom(json));
      }
      return ChatSummary.fromRow(row, lastMessage: last, members: members.$2);
    }).toList();
  }

  // ---------------------------------------------------------------- the people

  Future<List<PublicUser>> loadPeople() async {
    final rows = await _db.query('people');
    return rows.map(_personOf).toList();
  }

  static PublicUser _personOf(Map<String, Object?> row) => PublicUser(
        id: row['id'] as String,
        displayName: row['name'] as String,
        username: row['username'] as String?,
        avatarKey: row['avatar_key'] as String?,
      );

  Future<void> putPeople(Iterable<PublicUser> people) async {
    final batch = _db.batch();
    for (final person in people) {
      batch.insert('people', _personRow(person), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  static Map<String, Object?> _personRow(PublicUser person) => {
        'id': person.id,
        'name': person.displayName,
        'username': person.username,
        'avatar_key': person.avatarKey,
      };

  /// Someone's name, @name or photo changed: here it is, in every chat they are
  /// in.
  Future<void> putPerson(PublicUser person) => _db.transaction((txn) async {
        await txn.insert(
          'people',
          _personRow(person),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        final rows = await txn.query(
          'chats',
          columns: ['id', 'members_json'],
          where: 'members_json LIKE ?',
          whereArgs: ['%${person.id}%'],
        );
        for (final row in rows) {
          final members = ChatSummary.membersFrom(row['members_json'] as String);
          await txn.update(
            'chats',
            {
              'members_json': jsonEncode([
                for (final member in members) (member.id == person.id ? person : member).toJson(),
              ]),
            },
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      });

  /// The cards that were opened, by id, each as the server last gave it.
  Future<Map<String, PersonCard>> loadCards() async => {
        for (final row in await _db.query('cards'))
          row['id'] as String: PersonCard.fromJson(
            Map<String, dynamic>.from(jsonDecode(row['json'] as String) as Map),
          ),
      };

  Future<void> putCard(PersonCard card, DateTime at) => _db.insert(
        'cards',
        {
          'id': card.id,
          'json': jsonEncode(card.toJson()),
          'read_at': at.millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> removeCard(String id) => _db.delete('cards', where: 'id = ?', whereArgs: [id]);

  /// The members of a room this phone knows, in no order, and how many there
  /// are in all. Null when they were never asked for.
  Future<({List<ChatMember> people, int total})?> loadMembers(String chatId) async {
    final room = await _db.query('rooms', where: 'chat_id = ?', whereArgs: [chatId]);
    if (room.isEmpty) return null;
    final rows = await _db.rawQuery(
      'SELECT p.*, m.role FROM members m JOIN people p ON p.id = m.user_id WHERE m.chat_id = ?',
      [chatId],
    );
    return (
      people: [
        for (final row in rows) ChatMember(user: _personOf(row), role: row['role'] as String),
      ],
      total: room.first['total'] as int,
    );
  }

  /// A page of them; the [first] one takes the place of all that is here. Who
  /// they are goes to `people` before this.
  Future<void> putMembers(
    String chatId,
    List<ChatMember> page, {
    required int total,
    required bool first,
    required DateTime at,
  }) =>
      _db.transaction((txn) async {
        final batch = txn.batch();
        if (first) batch.delete('members', where: 'chat_id = ?', whereArgs: [chatId]);
        for (final member in page) {
          batch.insert(
            'members',
            {'chat_id': chatId, 'user_id': member.user.id, 'role': member.role},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        batch.insert(
          'rooms',
          {'chat_id': chatId, 'total': total, 'read_at': at.millisecondsSinceEpoch},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await batch.commit(noResult: true);
      });

  Future<void> removeMember(String chatId, String userId) => _db.transaction((txn) async {
        final gone = await txn.delete(
          'members',
          where: 'chat_id = ? AND user_id = ?',
          whereArgs: [chatId, userId],
        );
        if (gone > 0) {
          await txn.rawUpdate(
            'UPDATE rooms SET total = MAX(total - 1, 0) WHERE chat_id = ?',
            [chatId],
          );
        }
      });

  Future<void> setRole(String chatId, String userId, String role) => _db.update(
        'members',
        {'role': role},
        where: 'chat_id = ? AND user_id = ?',
        whereArgs: [chatId, userId],
      );

  /// Everybody this phone has met in a group: the members of each that come with
  /// the list, and those that were asked for.
  Future<Set<String>> membersOfGroups() async => {
        for (final row in await _db.rawQuery(
          "SELECT DISTINCT user_id FROM members WHERE chat_id IN (SELECT id FROM chats WHERE kind = 'group')",
        ))
          row['user_id'] as String,
      };

  // ------------------------------------------------------------- whole answers

  /// What the server last said of something there is one of: the own account,
  /// the phones, the invitation, the blocked people, the link.
  Future<Kept?> kept(String name) async {
    final rows = await _db.query('answers', where: 'name = ?', whereArgs: [name]);
    if (rows.isEmpty) return null;
    return (
      json: jsonDecode(rows.first['json'] as String),
      at: DateTime.fromMillisecondsSinceEpoch(rows.first['read_at'] as int),
    );
  }

  Future<void> keep(String name, Object json, DateTime at) => _db.insert(
        'answers',
        {'name': name, 'json': jsonEncode(json), 'read_at': at.millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  static const _arrival = 'arrival';

  Future<Arrival?> arrival() async {
    final kept = await this.kept(_arrival);
    return kept == null ? null : Arrival.fromJson(Map<String, dynamic>.from(kept.json! as Map));
  }

  Future<void> putArrival(Arrival arrival) => keep(_arrival, arrival.toJson(), DateTime.now());

  /// When this phone last had everything the server has.
  Future<DateTime?> updatedAt() async {
    final ms = int.tryParse(await _fact(_updatedAt) ?? '');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> setUpdatedAt(DateTime at) => _setFact(_updatedAt, '${at.millisecondsSinceEpoch}');

  // ------------------------------------------------------------------- drafts

  Future<Map<String, Draft>> loadDrafts() async => {
        for (final row in await _db.query('drafts'))
          row['chat_id'] as String: Draft(
            text: row['text'] as String,
            replyToSeq: row['reply_to_seq'] as int?,
            at: DateTime.fromMillisecondsSinceEpoch(row['at'] as int),
          ),
      };

  static const _recordings = 'recordings';

  /// What was recorded and neither sent nor thrown away, the oldest first.
  Future<List<Recording>> recordings() async {
    final kept = await _fact(_recordings);
    if (kept == null) return const [];
    return [
      for (final one in jsonDecode(kept) as List<dynamic>)
        Recording.fromJson(Map<String, dynamic>.from(one as Map)),
    ];
  }

  Future<void> putRecordings(List<Recording> now) =>
      _setFact(_recordings, jsonEncode([for (final one in now) one.toJson()]));

  /// Null takes it away.
  Future<void> putDraft(String chatId, Draft? draft) async {
    if (draft == null) {
      await _db.delete('drafts', where: 'chat_id = ?', whereArgs: [chatId]);
      return;
    }
    await _db.insert(
      'drafts',
      {
        'chat_id': chatId,
        'text': draft.text,
        'reply_to_seq': draft.replyToSeq,
        'at': draft.at.millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --------------------------------------------------------- what was done here

  Future<Set<(String chatId, String clientId)>> loadHeard() async => {
        for (final row in await _db.query('heard'))
          (row['chat_id'] as String, row['client_id'] as String),
      };

  Future<void> putHeard(String chatId, String clientId) => _db.insert(
        'heard',
        {'chat_id': chatId, 'client_id': clientId},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

  /// The chats somebody opened on this phone, the last one first.
  Future<List<String>> loadOpened() async => [
        for (final row in await _db.query('opened', orderBy: 'at DESC', limit: 50))
          row['chat_id'] as String,
      ];

  Future<void> putOpened(String chatId, DateTime at) => _db.insert(
        'opened',
        {'chat_id': chatId, 'at': at.millisecondsSinceEpoch},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  // ---------------------------------------------------------- files and network

  Future<List<KeptFile>> loadFiles() async => [
        for (final row in await _db.query('files', orderBy: 'used_at'))
          (
            name: row['name'] as String,
            sort: LoadSort.values.byName(row['sort'] as String),
            size: row['size'] as int,
            usedAt: DateTime.fromMillisecondsSinceEpoch(row['used_at'] as int),
          ),
      ];

  Future<void> putFiles(Iterable<KeptFile> files) async {
    final batch = _db.batch();
    for (final file in files) {
      batch.insert(
        'files',
        {
          'name': file.name,
          'sort': file.sort.name,
          'size': file.size,
          'used_at': file.usedAt.millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> removeFiles(Iterable<String> names) async {
    final batch = _db.batch();
    for (final name in names) {
      batch.delete('files', where: 'name = ?', whereArgs: [name]);
    }
    await batch.commit(noResult: true);
  }

  /// Bytes over a mobile network on a day, 'yyyy-mm-dd', by the name of a sort.
  Future<void> addUse(String day, Map<String, int> bytes) => _db.transaction((txn) async {
        for (final MapEntry(key: sort, value: more) in bytes.entries) {
          final changed = await txn.rawUpdate(
            'UPDATE used SET bytes = bytes + ? WHERE day = ? AND sort = ?',
            [more, day, sort],
          );
          if (changed == 0) await txn.insert('used', {'day': day, 'sort': sort, 'bytes': more});
        }
      });

  /// The sums since a day, that day with it, and before [until].
  Future<Map<String, int>> usedSince(String day, {required String until}) async => {
        for (final row in await _db.rawQuery(
          'SELECT sort, SUM(bytes) AS n FROM used WHERE day >= ? AND day < ? GROUP BY sort',
          [day, until],
        ))
          row['sort'] as String: row['n'] as int,
      };

  /// Lets go of the days before one, which no page asks for any more.
  Future<void> forgetUseBefore(String day) =>
      _db.delete('used', where: 'day < ?', whereArgs: [day]);

  // ------------------------------------------------------------------- search

  /// The newest messages that hold every one of [words], folded as
  /// [foldWords] does it.
  ///
  /// Every word is looked for anywhere in the text, which no index can answer.
  /// `messages_words` holds the folded texts next to one another and newest
  /// first, so that a search reads those alone and stops at [limit].
  Future<List<Message>> findMessages(
    List<String> words, {
    String? chatId,
    int limit = 50,
  }) async {
    if (words.isEmpty) return const [];
    final rows = await _db.rawQuery(
      'SELECT * FROM messages WHERE rowid IN ('
      " SELECT rowid FROM messages WHERE fold <> ''"
      '${chatId == null ? '' : ' AND chat_id = ?'}'
      '${' AND instr(fold, ?) > 0' * words.length}'
      ' ORDER BY created_at DESC LIMIT ?'
      ') ORDER BY created_at DESC, seq DESC',
      [if (chatId != null) chatId, ...words, limit],
    );
    return rows.map(Message.fromRow).toList();
  }

  /// Folds the messages of a version that did not, [step] at a time so that
  /// nobody waits for it. Once: later messages are folded as they are written.
  Future<void> foldOld({int step = 100}) async {
    if (await _fact(_folded) != null) return;
    var from = 0;
    while (true) {
      final rows = await _db.query(
        'messages',
        columns: ['rowid AS n', '*'],
        where: 'fold IS NULL AND rowid > ?',
        whereArgs: [from],
        orderBy: 'rowid',
        limit: step,
      );
      if (rows.isEmpty) break;
      from = rows.last['n'] as int;
      final batch = _db.batch();
      for (final row in rows) {
        // Only where it is still missing: it may have been written anew.
        batch.rawUpdate(
          'UPDATE messages SET fold = ? WHERE rowid = ? AND fold IS NULL',
          [foldOf(Message.fromRow(row)), row['n']],
        );
      }
      await batch.commit(noResult: true);
    }
    await _setFact(_folded, '1');
  }

  /// The photos, videos and files of a chat that are here, newest first.
  Future<List<Message>> mediaIn(String chatId, {int limit = 100, int? beforeSeq}) async {
    final rows = await _db.query(
      'messages',
      // The words of a text have their quotes escaped, so only the field itself
      // is found.
      where: 'chat_id = ? AND seq < ? AND deleted = 0'
          " AND instr(payload_json, '\"type\":\"media\"') > 0",
      whereArgs: [chatId, beforeSeq ?? 0x7fffffffffffffff],
      orderBy: 'seq DESC',
      limit: limit,
    );
    return rows.map(Message.fromRow).toList();
  }

  // ---------------------------------------------------------------- the messages

  /// A message as it is written: also with the words a search finds it by.
  static Map<String, dynamic> _row(Message message) =>
      message.toRow()..['fold'] = foldOf(message);

  /// The newest [limit] messages of the run a chat stands in, oldest first, and
  /// after them what has not left yet: it was composed after everything the
  /// server has acked, and slots into place once its seq arrives.
  Future<List<Message>> loadMessages(String chatId, {int limit = pageSize}) async {
    final rows = await _db.query(
      'messages',
      where: 'chat_id = ? AND seq >= ?',
      whereArgs: [chatId, await _runStart(chatId)],
      orderBy: 'seq DESC',
      limit: limit,
    );
    return [...rows.reversed.map(Message.fromRow), ...await loadUnsent(chatId)];
  }

  /// The page just before [before] as far as it is here without a gap, oldest
  /// first. Empty when the server has to be asked.
  Future<List<Message>> loadOlder(String chatId, {required int before, int limit = 50}) async {
    final rows = await _db.query(
      'messages',
      where: 'chat_id = ? AND seq < ?',
      whereArgs: [chatId, before],
      orderBy: 'seq DESC',
      limit: limit,
    );
    final page = <Message>[];
    for (final row in rows) {
      if (row['seq'] != before - page.length - 1) break;
      page.add(Message.fromRow(row));
    }
    return page.reversed.toList();
  }

  /// The page just after [after] as far as it is here without a gap, oldest
  /// first.
  Future<List<Message>> loadNewer(String chatId, {required int after, int limit = 50}) async {
    final rows = await _db.query(
      'messages',
      where: 'chat_id = ? AND seq > ?',
      whereArgs: [chatId, after],
      orderBy: 'seq',
      limit: limit,
    );
    final page = <Message>[];
    for (final row in rows) {
      if (row['seq'] != after + page.length + 1) break;
      page.add(Message.fromRow(row));
    }
    return page;
  }

  /// The messages round [seq] that are here without a gap, oldest first. Empty
  /// when that one is not here.
  Future<List<Message>> loadAround(String chatId, int seq, {int each = 50}) async {
    final rows = await _db.query(
      'messages',
      where: 'chat_id = ? AND seq = ?',
      whereArgs: [chatId, seq],
    );
    if (rows.isEmpty) return const [];
    return [
      ...await loadOlder(chatId, before: seq, limit: each),
      Message.fromRow(rows.first),
      ...await loadNewer(chatId, after: seq, limit: each),
    ];
  }

  /// What was composed in a chat and has not left.
  Future<List<Message>> loadUnsent(String chatId) async {
    final waiting = await _db.query(
      'messages',
      where: 'chat_id = ? AND seq IS NULL',
      whereArgs: [chatId],
      orderBy: 'created_at, rowid',
    );
    return waiting.map(Message.fromRow).toList();
  }

  /// The first message of the run that [_syncedSeq] stands in.
  Future<int> _runStart(String chatId) async {
    final synced = await _syncedSeq(_db, chatId);
    final anchor = _int(await _db.rawQuery(
      'SELECT MAX(seq) AS n FROM messages WHERE chat_id = ? AND seq <= ?',
      [chatId, synced],
    ));
    if (anchor == null) return 0;
    // The top of the run below it, if there is one.
    final below = _int(await _db.rawQuery(
      'SELECT m.seq AS n FROM messages m WHERE m.chat_id = ? AND m.seq < ?'
      ' AND NOT EXISTS (SELECT 1 FROM messages x WHERE x.chat_id = m.chat_id AND x.seq = m.seq + 1)'
      ' ORDER BY m.seq DESC LIMIT 1',
      [chatId, anchor],
    ));
    return below == null ? 0 : below + 1;
  }

  /// The highest number of a chat that this phone has heard of.
  Future<int> lastSeq(String chatId) async =>
      _int(await _db.rawQuery('SELECT last_seq AS n FROM chats WHERE id = ?', [chatId])) ?? 0;

  Future<int> _syncedSeq(DatabaseExecutor db, String chatId) async =>
      _int(await db.rawQuery('SELECT synced_seq AS n FROM chats WHERE id = ?', [chatId])) ?? 0;

  Future<int?> _newestSeq(DatabaseExecutor db, String chatId) async =>
      _int(await db.rawQuery('SELECT MAX(seq) AS n FROM messages WHERE chat_id = ?', [chatId]));

  static int? _int(List<Map<String, Object?>> rows) =>
      rows.isEmpty ? null : rows.first['n'] as int?;

  /// A message composed here, before it leaves.
  Future<void> putOutgoing(Message message) => _db.insert(
        'messages',
        _row(message),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

  /// Messages as the server has them, of any chats. Raises the last number and
  /// the count of what waits to be read, and brings a chat out of the archive.
  ///
  /// Gives the copies that now stand; one that lost to what is already here is
  /// not among them.
  Future<List<Message>> receive(List<Message> messages, {required String selfId}) =>
      _db.transaction((txn) => _receive(txn, messages, selfId));

  Future<List<Message>> _receive(Transaction txn, List<Message> messages, String selfId) async {
    final byChat = <String, List<Message>>{};
    for (final message in messages) {
      (byChat[message.chatId] ??= []).add(message);
    }

    final standing = <Message>[];
    for (final MapEntry(key: chatId, value: incoming) in byChat.entries) {
      final merged = await _merge(txn, chatId, incoming);
      standing.addAll(merged.map((m) => m.now));

      final rows = await txn.query('chats', where: 'id = ?', whereArgs: [chatId]);
      if (rows.isEmpty) continue;
      final chat = rows.first;
      final lastSeq = chat['last_seq'] as int;
      final read = chat['read_up_to_seq'] as int;

      bool waits(Message? m) =>
          m != null && !m.deleted && m.senderId != selfId && (m.seq ?? 0) > read;

      var newest = lastSeq;
      var unread = chat['unread'] as int;
      var filled = false;
      for (final (:before, :now) in merged) {
        final seq = now.seq ?? 0;
        newest = max(newest, seq);
        if (seq > lastSeq) {
          if (waits(now)) unread += 1;
        } else if (waits(before) && now.deleted) {
          unread -= 1;
        } else if (before == null && seq > read) {
          filled = true;
        }
      }
      // Nobody knew whose the missing ones were. Once all of them are here, they
      // can be counted.
      if (filled && await _countAfter(txn, chatId, read) == newest - read) {
        unread = await _countWaiting(txn, chatId, selfId, after: read);
      }

      final back = chat['archived'] == 1 &&
          chat['muted'] != 1 &&
          newest > (chat['archived_at_seq'] as int);
      final answers = chat['answered'] != 1 &&
          incoming.any((m) => _says(m, selfId));
      if (newest != lastSeq || unread != chat['unread'] || back || answers) {
        await txn.update(
          'chats',
          {
            'last_seq': newest,
            'unread': max(unread, 0),
            if (back) 'archived': 0,
            if (answers) 'answered': 1,
          },
          where: 'id = ?',
          whereArgs: [chatId],
        );
      }
      if (newest > (chat['synced_seq'] as int)) await _advance(txn, chatId);
    }
    return standing;
  }

  /// Writes the copies that win over what is held, and gives each with what was
  /// there before it.
  Future<List<({Message? before, Message now})>> _merge(
    Transaction txn,
    String chatId,
    List<Message> incoming,
  ) async {
    final held = <String, Message>{};
    // SQLite takes at most 999 values in one statement.
    for (var from = 0; from < incoming.length; from += 400) {
      final ids = [
        for (final m in incoming.sublist(from, min(from + 400, incoming.length))) m.clientId,
      ];
      final rows = await txn.query(
        'messages',
        where: 'chat_id = ? AND client_id IN (${List.filled(ids.length, '?').join(',')})',
        whereArgs: [chatId, ...ids],
      );
      for (final row in rows) {
        final message = Message.fromRow(row);
        held[message.clientId] = message;
      }
    }

    final merged = <({Message? before, Message now})>[];
    final batch = txn.batch();
    for (final message in incoming) {
      final before = held[message.clientId];
      if (before != null && !Message.replaces(before, message)) continue;
      batch.insert('messages', _row(message), conflictAlgorithm: ConflictAlgorithm.replace);
      held[message.clientId] = message;
      merged.add((before: before, now: message));
    }
    await batch.commit(noResult: true);
    return merged;
  }

  /// Moves `synced_seq` over whatever now follows it without a gap.
  Future<void> _advance(Transaction txn, String chatId) async {
    final synced = await _syncedSeq(txn, chatId);
    final next = _int(await txn.rawQuery(
      'SELECT seq AS n FROM messages WHERE chat_id = ? AND seq = ?',
      [chatId, synced + 1],
    ));
    if (next == null) return;
    final end = _int(await txn.rawQuery(
      'SELECT m.seq AS n FROM messages m WHERE m.chat_id = ? AND m.seq > ?'
      ' AND NOT EXISTS (SELECT 1 FROM messages x WHERE x.chat_id = m.chat_id AND x.seq = m.seq + 1)'
      ' ORDER BY m.seq LIMIT 1',
      [chatId, synced],
    ));
    await _setSynced(txn, chatId, end ?? next);
  }

  Future<void> _setSynced(Transaction txn, String chatId, int seq) => txn.rawUpdate(
        'UPDATE chats SET synced_seq = MAX(synced_seq, ?) WHERE id = ?',
        [seq, chatId],
      );

  /// The answer to a `sync` for one chat: [messages] follow the cursor without a
  /// gap, and [changes] are of messages before it.
  Future<List<Message>> receiveSync(
    String chatId,
    List<Message> messages,
    List<Message> changes, {
    int? changeSeq,
    int? hideSeq,
    required String selfId,
  }) =>
      _db.transaction((txn) async {
        // A change of a message this phone does not hold is not a message to
        // keep: it comes with the history when somebody reads that far.
        final known = await _onlyHeld(txn, chatId, changes);
        final standing = await _receive(txn, [...messages, ...known], selfId);
        final end = messages.fold(0, (seq, m) => max(seq, m.seq ?? 0));
        if (end > 0) {
          await _setSynced(txn, chatId, end);
          await _advance(txn, chatId);
        }
        await _raiseNumbers(txn, chatId, changeSeq, hideSeq);
        return standing;
      });

  Future<List<Message>> _onlyHeld(Transaction txn, String chatId, List<Message> messages) async {
    final known = <Message>[];
    for (final message in messages) {
      final rows = await txn.query(
        'messages',
        columns: ['seq'],
        where: 'chat_id = ? AND client_id = ?',
        whereArgs: [chatId, message.clientId],
      );
      if (rows.isNotEmpty) known.add(message);
    }
    return known;
  }

  Future<void> _raiseNumbers(Transaction txn, String chatId, int? changeSeq, int? hideSeq) =>
      txn.rawUpdate(
        'UPDATE chats SET change_seq = MAX(change_seq, ?), hide_seq = MAX(hide_seq, ?)'
        ' WHERE id = ?',
        [changeSeq ?? 0, hideSeq ?? 0, chatId],
      );

  /// The newest page of a chat's history. True when it starts after a gap: the
  /// chat then stands in the run of this page, and [loadMessages] gives that.
  Future<({List<Message> standing, bool moved})> receiveNewestPage(
    String chatId,
    List<Message> page, {
    required String selfId,
  }) =>
      _db.transaction((txn) async {
        final before = await _syncedSeq(txn, chatId);
        final standing = await _receive(txn, page, selfId);
        final seqs = [for (final m in page) m.seq ?? 0];
        final moved = seqs.isNotEmpty && seqs.reduce(min) > before + 1;
        if (moved) {
          await _setSynced(txn, chatId, seqs.reduce(max));
          await _advance(txn, chatId);
        }
        return (standing: standing, moved: moved);
      });

  /// A message as somebody changed or deleted it, from a `changed` frame or the
  /// answer to this phone's own request. [hideSeq] comes with a deletion for
  /// oneself.
  ///
  /// The kept number moves when this change is the next one.
  Future<({List<Message> standing, ChangeResult result})> receiveChange(
    Message message, {
    int? hideSeq,
    required String selfId,
  }) =>
      _db.transaction((txn) async {
        final chatId = message.chatId;
        final known = await _onlyHeld(txn, chatId, [message]);
        if (known.isEmpty && (message.seq ?? 0) > (await _newestSeq(txn, chatId) ?? 0)) {
          // Still on its way, with this change in it.
          return (standing: const <Message>[], result: ChangeResult.behind);
        }

        final standing = await _receive(txn, known, selfId);

        final column = hideSeq != null ? 'hide_seq' : 'change_seq';
        final number = hideSeq ?? message.changeSeq;
        final kept = _int(await txn.rawQuery(
              'SELECT $column AS n FROM chats WHERE id = ?',
              [chatId],
            )) ??
            0;
        if (number > kept + 1) return (standing: standing, result: ChangeResult.behind);
        if (number == kept + 1) {
          await txn.update('chats', {column: number}, where: 'id = ?', whereArgs: [chatId]);
        }
        return (standing: standing, result: ChangeResult.done);
      });

  /// The ack of a message sent from here. Null when it is not here any more.
  Future<Message?> markSent(
    String chatId,
    String clientId, {
    required String id,
    required int seq,
    DateTime? createdAt,
    required String selfId,
  }) =>
      _db.transaction((txn) async {
        final rows = await txn.query(
          'messages',
          where: 'chat_id = ? AND client_id = ?',
          whereArgs: [chatId, clientId],
        );
        if (rows.isEmpty) return null;
        final sent = Message.fromRow(rows.first).copyWith(
          id: id,
          seq: seq,
          state: MessageState.sent,
          createdAt: createdAt,
        );
        final standing = await _receive(txn, [sent], selfId);
        return standing.isEmpty ? null : standing.first;
      });

  /// Marks a message that has not left as waiting again, or as failed. Gives it
  /// as it now is, or null when it left or is not here.
  Future<Message?> setUnsent(String clientId, MessageState state, {String? chatId}) =>
      _db.transaction((txn) async {
        final where = 'client_id = ? AND seq IS NULL${chatId == null ? '' : ' AND chat_id = ?'}';
        final args = [clientId, if (chatId != null) chatId];
        await txn.update('messages', {'state': state.name}, where: where, whereArgs: args);
        final rows = await txn.query('messages', where: where, whereArgs: args);
        return rows.isEmpty ? null : Message.fromRow(rows.first);
      });

  /// Gives a message that has not left another payload. Null when it left or is
  /// not here.
  Future<Message?> setPayload(
    String chatId,
    String clientId,
    Map<String, dynamic> payload,
  ) =>
      _db.transaction((txn) async {
        const where = 'chat_id = ? AND client_id = ? AND seq IS NULL';
        final args = [chatId, clientId];
        await txn.update(
          'messages',
          {'payload_json': jsonEncode(payload)},
          where: where,
          whereArgs: args,
        );
        final rows = await txn.query('messages', where: where, whereArgs: args);
        if (rows.isEmpty) return null;
        final message = Message.fromRow(rows.first);
        await txn.update('messages', {'fold': foldOf(message)}, where: where, whereArgs: args);
        return message;
      });

  /// A message that never left, or null when it did or is not here.
  Future<Message?> unsent(String chatId, String clientId) async {
    final rows = await _db.query(
      'messages',
      where: 'chat_id = ? AND client_id = ? AND seq IS NULL',
      whereArgs: [chatId, clientId],
    );
    return rows.isEmpty ? null : Message.fromRow(rows.first);
  }

  /// Removes a message that never left. False when it did.
  Future<bool> discard(String chatId, String clientId) async {
    final removed = await _db.delete(
      'messages',
      where: 'chat_id = ? AND client_id = ? AND seq IS NULL',
      whereArgs: [chatId, clientId],
    );
    return removed > 0;
  }

  /// The outbox: everything composed and not yet acked, oldest first. What
  /// failed is not in it; that goes out when somebody asks for it.
  Future<List<Message>> pendingMessages() async {
    final rows = await _db.query(
      'messages',
      where: "state <> 'sent' AND state = ?",
      whereArgs: [MessageState.pending.name],
      orderBy: 'created_at, rowid',
    );
    return rows.map(Message.fromRow).toList();
  }

  /// How many messages never left, the failed ones too.
  Future<int> unsentCount() async =>
      _int(await _db.rawQuery("SELECT COUNT(*) AS n FROM messages WHERE state <> 'sent'")) ?? 0;

  /// The client ids of what never left.
  Future<Set<String>> unsentIds() async => {
        for (final row in await _db.rawQuery("SELECT client_id FROM messages WHERE state <> 'sent'"))
          row['client_id'] as String,
      };

  /// The chats they were written in, the one written in first at the front.
  Future<List<String>> chatsWithUnsent() async => [
        for (final row in await _db.rawQuery(
          "SELECT chat_id FROM messages WHERE state <> 'sent'"
          ' GROUP BY chat_id ORDER BY MIN(created_at)',
        ))
          row['chat_id'] as String,
      ];

  /// The files that messages here still wait to take to storage.
  Future<Set<String>> filesWaiting() async {
    final rows = await _db.query('messages', where: "state <> 'sent'");
    return rows.map((row) => Message.fromRow(row).here).nonNulls.toSet();
  }

  // ---------------------------------------------------------------- where we are

  /// Where this phone got to in every chat.
  Future<List<Cursor>> syncCursors() async {
    final rows = await _db.query(
      'chats',
      columns: ['id', 'synced_seq', 'change_seq', 'hide_seq'],
      where: "id NOT LIKE '$ahead%'",
      orderBy: 'id',
    );
    return [
      for (final row in rows)
        (
          chatId: row['id'] as String,
          lastSeq: row['synced_seq'] as int,
          changeSeq: row['change_seq'] as int,
          hideSeq: row['hide_seq'] as int,
        ),
    ];
  }

  /// The chats that have something after `synced_seq` without what is between.
  Future<Set<String>> chatsWithGaps() async {
    final rows = await _db.query('chats', columns: ['id'], where: 'last_seq > synced_seq');
    return {for (final row in rows) row['id'] as String};
  }

  /// Moves this person's own read mark, here or on another of their phones.
  /// True when it moved.
  Future<bool> setReadCursor(String chatId, int upToSeq, {required String selfId}) =>
      _db.transaction((txn) async {
        final rows = await txn.query('chats', where: 'id = ?', whereArgs: [chatId]);
        if (rows.isEmpty) return false;
        final chat = rows.first;
        if (upToSeq <= (chat['read_up_to_seq'] as int)) return false;
        final unread = await _unreadAfter(
          txn,
          chatId,
          selfId,
          upToSeq,
          chat['last_seq'] as int,
          chat['unread'] as int,
        );
        await txn.update(
          'chats',
          {'read_up_to_seq': upToSeq, 'unread': unread},
          where: 'id = ?',
          whereArgs: [chatId],
        );
        return true;
      });

  /// Somebody else has read this far. In a channel that says nothing about the
  /// others.
  Future<void> setOthersRead(String chatId, int upToSeq) => _db.rawUpdate(
        'UPDATE chats SET others_read_up_to_seq = MAX(others_read_up_to_seq, ?)'
        " WHERE id = ? AND kind <> 'channel'",
        [upToSeq, chatId],
      );

  /// What still waits once everything up to [read] is read: what is here after
  /// it, and what is not here yet.
  Future<int> _unreadAfter(
    Transaction txn,
    String chatId,
    String selfId,
    int read,
    int lastSeq,
    int unread,
  ) async {
    if (read >= lastSeq) return 0;
    final waiting = await _countWaiting(txn, chatId, selfId, after: read);
    final here = await _countAfter(txn, chatId, read);
    return min(unread, waiting + max(lastSeq - read - here, 0));
  }

  Future<int> _countAfter(Transaction txn, String chatId, int seq) async =>
      _int(await txn.rawQuery(
        'SELECT COUNT(*) AS n FROM messages WHERE chat_id = ? AND seq > ?',
        [chatId, seq],
      )) ??
      0;

  Future<int> _countWaiting(
    Transaction txn,
    String chatId,
    String selfId, {
    required int after,
  }) async =>
      _int(await txn.rawQuery(
        'SELECT COUNT(*) AS n FROM messages'
        ' WHERE chat_id = ? AND seq > ? AND deleted = 0 AND sender_id <> ?',
        [chatId, after, selfId],
      )) ??
      0;

  /// Every row of every table that is a person's, for a test that counts what is
  /// left.
  @visibleForTesting
  Future<Map<String, int>> countRows() async => {
        for (final table in _personal)
          table: _int(await _db.rawQuery('SELECT COUNT(*) AS n FROM $table')) ?? 0,
      };
}
