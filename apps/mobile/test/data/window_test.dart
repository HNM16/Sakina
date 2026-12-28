// A chat opened at an old message: the messages round it, both ways from there,
// and back to the newest.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/chat_repository.dart';

import 'support.dart';

void main() {
  useTestDatabases();

  FakeServer withLongChat([int last = 3000]) => FakeServer()
    ..chats = [chat('c1', lastSeq: last, read: last, last: message(last))]
    ..history['c1'] = [for (var i = 1; i <= last; i++) message(i)];

  void unbroken(List<int?> seqs) => expect(
      seqs, range(seqs.first!, seqs.last!), reason: 'in order, no gap, nothing twice');

  dataTest('at a message 2000 back, both ways from there, and back to the newest',
      (tester) async {
    final server = withLongChat();
    final phone = await TestPhone.start(tester, server);
    final repository = phone.repository;
    await repository.openChat('c1', at: 1000);
    await settle(tester);

    expect(phone.seqs('c1'), contains(1000));
    expect(phone.seqs('c1').length, inInclusiveRange(50, 101));
    unbroken(phone.seqs('c1'));
    expect(repository.hasNewerMessages('c1'), isTrue);
    expect(repository.hasMoreHistory('c1'), isTrue);
    expect(repository.historyState('c1'), HistoryState.ready);
    expect(server.requests.where((r) => r.url.path.endsWith('/messages')), hasLength(1));

    final first = phone.seqs('c1').first!;
    await repository.loadOlderMessages('c1');
    await repository.loadOlderMessages('c1');
    expect(phone.seqs('c1').first, lessThanOrEqualTo(first - 50));
    unbroken(phone.seqs('c1'));

    final last = phone.seqs('c1').last!;
    // Two at once, as scrolling does: asked once.
    unawaited(repository.loadNewerMessages('c1'));
    await repository.loadNewerMessages('c1');
    await settle(tester);
    expect(phone.seqs('c1').last, last + 50);
    unbroken(phone.seqs('c1'));

    // The whole way to the newest, by reading on.
    for (var i = 0; i < 100 && repository.hasNewerMessages('c1'); i++) {
      await repository.loadNewerMessages('c1');
    }
    await settle(tester);
    expect(phone.seqs('c1').last, 3000);
    unbroken(phone.seqs('c1'));
    expect(repository.hasNewerMessages('c1'), isFalse);

    server.wire.say('message', message(3001));
    await settle(tester);
    expect(phone.seqs('c1').last, 3001);
  });

  dataTest('goToNewest leaves the old messages', (tester) async {
    final server = withLongChat();
    final phone = await TestPhone.start(tester, server);
    final repository = phone.repository;
    await repository.openChat('c1', at: 1000);
    await settle(tester);
    await repository.goToNewest('c1');
    await settle(tester);
    expect(repository.hasNewerMessages('c1'), isFalse);
    expect(phone.seqs('c1').last, 3000);
    expect(phone.seqs('c1'), isNot(contains(1000)));
    unbroken(phone.seqs('c1'));
    // And up from there without a gap, although the phone holds two pieces.
    for (var i = 0; i < 3; i++) {
      await repository.loadOlderMessages('c1');
    }
    unbroken(phone.seqs('c1'));
  });

  dataTest('from the phone alone when it holds them, and not over a gap', (tester) async {
    final server = withLongChat(400);
    final phone = await TestPhone.start(tester, server);
    final repository = phone.repository;
    await repository.openChat('c1');
    for (var i = 0; i < 8; i++) {
      await repository.loadOlderMessages('c1');
    }
    await settle(tester);
    expect(phone.seqs('c1').first, 1);
    repository.closeChat('c1');

    server.unreachable = true;
    server.wire.drop();
    await settle(tester);
    await repository.openChat('c1', at: 120);
    await settle(tester);
    expect(phone.seqs('c1'), range(70, 170));
    expect(repository.historyState('c1'), HistoryState.ready);
    await repository.loadNewerMessages('c1');
    expect(phone.seqs('c1'), range(70, 220));
  });

  dataTest('what arrives meanwhile is kept and counted, and does not jump in', (tester) async {
    final server = withLongChat();
    final phone = await TestPhone.start(tester, server);
    final repository = phone.repository;
    await repository.openChat('c1', at: 1000);
    await settle(tester);
    final before = phone.seqs('c1');

    server.history['c1']!.addAll([message(3001), message(3002)]);
    server.wire
      ..say('message', message(3001))
      ..say('message', message(3002));
    await settle(tester);
    expect(phone.seqs('c1'), before);
    expect(phone.chat('c1').unread, 2);
    expect(phone.chat('c1').lastMessage!.seq, 3002);

    // A change of one that is on the page does come into it.
    server.wire.say('changed', {'message': message(1000, text: 'нав', changeSeq: 1, edited: true)});
    await settle(tester);
    expect(repository.messageAt('c1', 1000)!.text, 'нав');
    expect(phone.seqs('c1'), before);

    await repository.goToNewest('c1');
    await settle(tester);
    expect(phone.seqs('c1').last, 3002);
    unbroken(phone.seqs('c1'));
  });

  dataTest('what is written there stands with the newest', (tester) async {
    final server = withLongChat();
    final phone = await TestPhone.start(tester, server);
    await phone.repository.openChat('c1', at: 1000);
    await settle(tester);
    await phone.repository.sendText('c1', 'ҷавоб');
    await settle(tester);
    expect(phone.repository.hasNewerMessages('c1'), isFalse);
    expect(phone.repository.messagesFor('c1').last.text, 'ҷавоб');
    expect(phone.seqs('c1').last, 3001);
  });

  dataTest('a message that cannot be had shows the newest, and is tried again', (tester) async {
    final server = withLongChat()..unreachable = false;
    final phone = await TestPhone.start(tester, server);
    await phone.repository.openChat('c1');
    await settle(tester);
    server.unreachable = true;
    await phone.repository.openChat('c1', at: 1000);
    await settle(tester);
    expect(phone.repository.historyState('c1'), HistoryState.failed);
    expect(phone.seqs('c1').last, 3000);

    server.unreachable = false;
    await phone.repository.retryHistory('c1');
    await settle(tester);
    expect(phone.seqs('c1'), contains(1000));

    // Closed there, it opens with the newest again.
    phone.repository.closeChat('c1');
    await phone.repository.openChat('c1');
    await settle(tester);
    expect(phone.seqs('c1').last, 3000);
  });

  dataTest('reading up there does not mark what is below as read', (tester) async {
    final server = withLongChat()
      ..chats = [chat('c1', lastSeq: 3000, read: 900, unread: 2100, last: message(3000))];
    final phone = await TestPhone.start(tester, server);
    await phone.repository.openChat('c1', at: 900);
    await settle(tester);
    expect(server.frames('read'), isEmpty);

    phone.repository.markRead('c1', 930);
    await settle(tester);
    expect([for (final f in server.frames('read')) f['up_to_seq']], [930]);
    expect(phone.chat('c1').readUpToSeq, 930);
    expect(phone.chat('c1').unread, 2070);
  });
}
