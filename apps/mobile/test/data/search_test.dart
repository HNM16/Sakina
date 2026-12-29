// The search on the phone: how words are compared, what is found, and how long
// it takes.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/search_words.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support.dart';

void main() {
  useTestDatabases();

  test('letters are compared as they are typed on a keyboard without the Tajik ones', () {
    expect(foldWords('Ғӣқӯҳҷ'), 'гикухч');
    expect(foldWords('ғӣқӯҳҷ'), 'гикухч');
    expect(foldWords('Ещё Ёлка'), 'еще елка');
    expect(wordsOf('  Салом,   дӯстон! '), hasLength(2));
    expect(wordsOf(' \n '), isEmpty);
  });

  List<int?> seqs(List<Message> messages) => [for (final m in messages) m.seq];

  dataTest('a Tajik word is found from a Russian keyboard, and the other way round',
      (tester) async {
    final server = FakeServer()
      ..chats = [chat('c1', lastSeq: 4, last: message(4))]
      ..history['c1'] = [
        message(1, text: 'Имрӯз ҷумъа аст'),
        message(2, text: 'в кишлаке Чорку'),
        message(3, text: 'Ҳама ҷо ҷумъа, имрӯз', deleted: true),
        message(4, text: 'завтра'),
      ];
    final phone = await TestPhone.start(tester, server);
    await phone.repository.openChat('c1');
    await settle(tester);

    expect(seqs((await phone.repository.search('чумъа')).messages), [1]);
    expect(seqs((await phone.repository.search('ҶУМЪА имруз')).messages), [1]);
    expect(seqs((await phone.repository.search('қишлақе')).messages), [2]);
    expect(seqs((await phone.repository.search('Ҷорқу')).messages), [2]);
    // In the middle of a word, and not when only one of two is there.
    expect(seqs((await phone.repository.search('ишла')).messages), [2]);
    expect((await phone.repository.search('чумъа завтра')).isEmpty, isTrue);
    expect((await phone.repository.search('  ')).isEmpty, isTrue);
    // What a pattern would take for something else is a letter here.
    expect((await phone.repository.search('%')).messages, isEmpty);
    expect((await phone.repository.search('_')).messages, isEmpty);
  });

  dataTest('chats by title, people by name and @name, and messages by caption and file',
      (tester) async {
    final server = FakeServer()
      ..chats = [
        chat('g', kind: 'group', title: 'Оилаи Ҷӯраевҳо', lastSeq: 4, last: message(4, chat: 'g'),
            members: [user(me), user(them, name: 'Нозанин'), user('third', name: 'Ҷамшед', username: 'jamshed_07')]),
        chat('c1', lastSeq: 1, last: message(1),
            members: [user(me), user(them, name: 'Нозанин', username: 'nozanin')]),
      ]
      ..history['g'] = [
        {...message(1, chat: 'g'), 'payload': {'type': 'system', 'event': 'joined', 'title': 'Ҷӯра'}},
        {
          ...message(2, chat: 'g'),
          'payload': {'type': 'media', 'kind': 'image', 'key': 'k', 'mime': 'image/jpeg', 'size': 1, 'name': 'IMG_1.jpg', 'caption': 'Тӯй дар Хуҷанд'},
        },
        {
          ...message(3, chat: 'g'),
          'payload': {'type': 'media', 'kind': 'file', 'key': 'k2', 'mime': 'application/pdf', 'size': 1, 'name': 'Шартнома.pdf'},
        },
        message(4, chat: 'g'),
      ];
    final phone = await TestPhone.start(tester, server);
    await phone.repository.openChat('g');
    await settle(tester);
    final repository = phone.repository;

    var found = await repository.search('чураев');
    expect([for (final c in found.chats) c.id], ['g']);
    expect(found.messages, isEmpty);

    found = await repository.search('нозан');
    expect([for (final c in found.chats) c.id], ['c1']);
    expect(found.people, isEmpty, reason: 'she is in the chat that was found');

    found = await repository.search('чамшед');
    expect(found.chats, isEmpty);
    expect([for (final person in found.people) person.id], ['third']);

    expect([for (final person in (await repository.search('@jam')).people) person.id], ['third']);
    expect((await repository.search('@07')).people, isEmpty);
    expect([for (final person in (await repository.search('07')).people) person.id], ['third']);
    expect((await repository.search('Name of me')).people, isEmpty);

    expect(seqs((await repository.search('хучанд')).messages), [2]);
    expect(seqs((await repository.search('шартнома')).messages), [3]);
    expect((await repository.search('joined')).messages, isEmpty);

    // In one chat only its messages are looked through.
    found = await repository.search('хучанд', chatId: 'g');
    expect((found.chats.length, found.people.length), (0, 0));
    expect(seqs(found.messages), [2]);
    expect((await repository.search('хучанд', chatId: 'c1')).isEmpty, isTrue);
  });

  dataTest('a changed message is found by its new words, a deleted one no more',
      (tester) async {
    final server = FakeServer()
      ..chats = [chat('c1', lastSeq: 2, last: message(2, text: 'помидор'))]
      ..history['c1'] = [message(1, text: 'огурец'), message(2, text: 'помидор')];
    final phone = await TestPhone.start(tester, server);
    await phone.repository.openChat('c1');
    await settle(tester);
    server.wire
      ..say('changed', {'message': message(1, text: 'картошка', changeSeq: 1, edited: true)})
      ..say('changed', {'message': message(2, changeSeq: 2, deleted: true)});
    await settle(tester);
    expect((await phone.repository.search('огурец')).messages, isEmpty);
    expect(seqs((await phone.repository.search('картошка')).messages), [1]);
    expect((await phone.repository.search('помидор')).messages, isEmpty);
  });

  test('fifty at a time, the newest first, and how long 50 000 take', () async {
    final name = newDatabase();
    final store = await LocalStore.open(name: name);
    await store.claim(me);
    await store.takeList([
      for (var c = 0; c < 20; c++) ChatSummary.fromJson(chat('c$c', lastSeq: 2500)),
    ], selfId: me);
    await store.close();
    // Written past the store: only reading is measured.
    const words = ['салом', 'имрӯз', 'завтра', 'бозор', 'приходи', 'хуб', 'ладно', 'кӯдакон'];
    final db = await databaseFactory
        .openDatabase(p.join(await databaseFactory.getDatabasesPath(), name));
    await db.transaction((txn) async {
      final batch = txn.batch();
      for (var i = 0; i < 50000; i++) {
        final text = [for (var w = 0; w < 9; w++) words[(i * 7 + w * w * 3 + i ~/ 11) % 8]].join(' ');
        final said = i == 40 ? '$text дарахт' : text;
        batch.insert('messages', {
          'chat_id': 'c${i % 20}',
          'client_id': 'k$i',
          'sender_id': them,
          'payload_json': jsonEncode({'type': 'text', 'text': said}),
          'created_at': 1754553600000 + i,
          'id': 'id$i',
          'seq': i ~/ 20 + 1,
          'fold': foldWords(said),
        });
      }
      await batch.commit(noResult: true);
    });
    await db.close();

    final opened = await LocalStore.open(name: name);
    Future<(int, Duration)> time(List<String> asked) async {
      final watch = Stopwatch()..start();
      final found = await opened.findMessages(asked);
      return (found.length, watch.elapsed);
    }

    await time(['салом']);
    final (many, often) = await time(['салом']);
    final (one, rare) = await time(['дарахт']);
    final (none, never) = await time(['нетакого']);
    // ignore: avoid_print
    print('50 000 messages: a word in most ${often.inMicroseconds / 1000} ms, '
        'in one of the oldest ${rare.inMicroseconds / 1000} ms, '
        'in none ${never.inMicroseconds / 1000} ms');
    expect((many, one, none), (50, 1, 0));
    final page = await opened.findMessages(['салом']);
    final at = [for (final m in page) m.createdAt.millisecondsSinceEpoch];
    expect(at, [...at]..sort((a, b) => b.compareTo(a)));
    // Far from what it takes, so that a busy machine does not fail it.
    expect(rare, lessThan(const Duration(seconds: 2)));
    await opened.close();
  });
}
