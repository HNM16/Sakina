// What a chat remembers of this phone alone: what was typed, which voices were
// heard, which chats were opened, and whom this person has answered.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/models.dart';

import 'support.dart';

void main() {
  useTestDatabases();

  FakeServer withChats() => FakeServer()
    ..chats = [
      chat('c1', lastSeq: 4, read: 4, last: message(4)),
      chat('c2', lastSeq: 2, last: message(2, chat: 'c2'), members: [user(me), user('other')]),
    ]
    ..history['c1'] = [for (var i = 1; i <= 4; i++) message(i)]
    ..history['c2'] = [message(1, chat: 'c2'), message(2, chat: 'c2')];

  dataTest('what was typed is there at the next start, with the message it answers',
      (tester) async {
    final name = newDatabase();
    final phone = await TestPhone.start(tester, withChats(), database: name);
    await phone.repository.openChat('c1');
    await phone.repository.saveDraft('c1', 'Сал', replyToSeq: 3);
    await phone.repository.saveDraft('c1', 'Салом', replyToSeq: 3);
    expect(phone.repository.draftOf('c1')!.text, 'Салом');
    // At most twice a second it is written down.
    expect(await phone.store.loadDrafts(), isEmpty);
    await settle(tester, const Duration(milliseconds: 500));
    expect((await phone.store.loadDrafts())['c1']!.text, 'Салом');
    await phone.stop();

    final next = await TestPhone.start(tester, withChats(), database: name, connect: false);
    final draft = next.repository.draftOf('c1')!;
    expect((draft.text, draft.replyToSeq), ('Салом', 3));
    expect(next.repository.draftOf('c2'), isNull);

    await next.repository.saveDraft('c1', '');
    expect(next.repository.draftOf('c1'), isNull);
    next.repository.closeChat('c1');
    await settle(tester);
    expect(await next.store.loadDrafts(), isEmpty);
  });

  dataTest('it is written down when the chat closes and when the app is put away',
      (tester) async {
    final phone = await TestPhone.start(tester, withChats());
    await phone.repository.saveDraft('c1', 'як');
    phone.repository.closeChat('c1');
    await settle(tester);
    expect((await phone.store.loadDrafts())['c1']!.text, 'як');
    await phone.repository.saveDraft('c1', 'ду');
    await phone.repository.putDown();
    expect((await phone.store.loadDrafts())['c1']!.text, 'ду');
  });

  dataTest('it is gone when it was sent, and not when the phone could not keep the message',
      (tester) async {
    final phone = await TestPhone.start(tester, withChats());
    await phone.repository.openChat('c1');
    await phone.repository.saveDraft('c1', 'Салом', replyToSeq: 3);
    await phone.repository.sendText('c1', 'Салом', replyToSeq: 3);
    expect(phone.repository.draftOf('c1'), isNull);
    await settle(tester, const Duration(milliseconds: 500));
    expect(await phone.store.loadDrafts(), isEmpty);
    expect(phone.server.frames('send').single['payload'],
        {'type': 'text', 'text': 'Салом', 'reply_to_seq': 3});
  });

  dataTest('a chat that was left takes its draft with it', (tester) async {
    final phone = await TestPhone.start(tester, withChats());
    await phone.repository.saveDraft('c1', 'Салом');
    await phone.repository.putDown();
    phone.server.wire.say('chat_removed', {'chat_id': 'c1'});
    await settle(tester);
    expect(phone.repository.draftOf('c1'), isNull);
    expect(await phone.store.loadDrafts(), isEmpty);
  });

  dataTest('which voices were heard is known here, and told to nobody', (tester) async {
    Json voice(int seq, {String from = them}) => {
          ...message(seq, from: from),
          'payload': {'type': 'voice', 'key': 'v$seq', 'duration_ms': 900, 'waveform': [1, 2], 'size': 9},
        };
    final name = newDatabase();
    final server = withChats()
      ..chats = [chat('c1', lastSeq: 4, read: 4, last: voice(4, from: me))]
      ..history['c1'] = [voice(3), voice(4, from: me)];
    final phone = await TestPhone.start(tester, server, database: name);
    await phone.repository.openChat('c1');
    await settle(tester);
    final [theirs, own] = phone.repository.messagesFor('c1');
    expect(theirs.isVoice, isTrue);
    expect(phone.repository.isHeard(theirs), isFalse);
    expect(phone.repository.isHeard(own), isTrue);

    final said = server.heard.length;
    await phone.repository.markHeard(theirs);
    await settle(tester);
    expect(phone.repository.isHeard(theirs), isTrue);
    expect(server.heard, hasLength(said));
    await phone.stop();

    final next = await TestPhone.start(tester, withChats(), database: name, connect: false);
    expect(next.repository.isHeard(theirs), isTrue);
  });

  dataTest('the chats opened here, the last one first, also at the next start', (tester) async {
    final name = newDatabase();
    final phone = await TestPhone.start(tester, withChats(), database: name);
    expect(phone.repository.recentlyOpened, isEmpty);
    for (final id in ['c1', 'c2', 'c1']) {
      await phone.repository.openChat(id);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 3)));
    }
    await settle(tester);
    expect(phone.repository.recentlyOpened, ['c1', 'c2']);
    await phone.stop();
    final next = await TestPhone.start(tester, withChats(), database: name, connect: false);
    expect(next.repository.recentlyOpened, ['c1', 'c2']);
  });

  dataTest('a stranger is somebody who wrote and was never answered', (tester) async {
    final server = withChats();
    final phone = await TestPhone.start(tester, server);
    expect(phone.repository.isStranger('c2'), isFalse, reason: 'not all of it is here yet');
    await phone.repository.openChat('c2');
    await settle(tester);
    expect(phone.repository.isStranger('c2'), isTrue);
    expect(phone.repository.chats.firstWhere((chat) => chat.id == 'c2').answered, isFalse);

    unawaited(phone.repository.sendText('c2', 'Салом'));
    await settle(tester);
    expect(phone.repository.isStranger('c2'), isFalse);
    expect(phone.repository.chats.firstWhere((chat) => chat.id == 'c2').answered, isTrue);
  });

  dataTest('who can write where', (tester) async {
    final server = withChats();
    server.chats.addAll([
      {...chat('news', kind: 'channel', title: 'Хабар'), 'can_post': false},
      {...chat('c3', members: [user(me), user('gone')]), 'blocked': true},
    ]);
    final phone = await TestPhone.start(tester, server);
    expect(
      {for (final ChatSummary c in phone.repository.chats) c.id: phone.repository.canWrite(c)},
      {'c1': true, 'c2': true, 'news': false, 'c3': false},
    );
    expect(phone.repository.canForwardTo(phone.chat('news')), isFalse);
  });
}
