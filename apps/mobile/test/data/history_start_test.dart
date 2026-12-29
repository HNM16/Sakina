// A group that starts later for somebody: what a phone holds from before goes.
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

/// A group with [messages] messages, all of which the phone holds.
FakeServer withGroup({int messages = 4}) => FakeServer()
  ..history['c1'] = [
    for (var n = 1; n <= messages; n += 1) message(n, text: n == 2 ? 'jurabek' : 'text $n'),
  ]
  ..chats = [group(last: messages)];

Json group({required int last, int? start, int changeSeq = 0, bool open = false}) => {
      ...chat('c1', kind: 'group', title: 'Family', lastSeq: last, read: last,
          changeSeq: changeSeq, last: message(last)),
      'new_members_see_history': open,
      if (start != null) 'history_after_seq': start,
    };

/// The person was taken out and added again after message 6; 7 is the notice.
void addAgain(FakeServer server) => server
  ..history['c1'] = [message(7)]
  ..chats = [group(last: 7, start: 6, changeSeq: 3)];

void main() {
  useTestDatabases();

  dataTest('a phone that was away removes what is from before it', (tester) async {
    final server = withGroup();
    final phone = await TestPhone.start(tester, server);
    await phone.repository.openChat('c1');
    await settle(tester);
    expect(phone.seqs('c1'), [1, 2, 3, 4]);
    expect((await phone.repository.search('jurabek')).messages, hasLength(1));

    server.wire.drop();
    addAgain(server);
    await settle(tester, const Duration(seconds: 2));

    expect(phone.seqs('c1'), [7]);
    expect((await phone.store.countRows())['messages'], 1);
    expect((await phone.repository.search('jurabek')).messages, isEmpty);
    expect(phone.chat('c1').historyAfterSeq, 6);
    expect(phone.chat('c1').lastMessage?.seq, 7);
    // The counts begin where the server is: nothing from before is asked for.
    expect((server.frames('sync').last['cursors'] as List).single, {
      'chat_id': 'c1',
      'last_seq': 7,
      'change_seq': 3,
      'hide_seq': 0,
    });
  });

  dataTest('also when the chat was not open, and an app that starts again', (tester) async {
    final server = withGroup();
    final name = newDatabase();
    final before = await TestPhone.start(tester, server, database: name);
    await before.repository.openChat('c1');
    await settle(tester);
    await before.stop();

    addAgain(server);
    final phone = await TestPhone.start(tester, server, database: name);
    expect((await phone.store.countRows())['messages'], 1);
    await phone.repository.openChat('c1');
    await settle(tester);
    expect(phone.seqs('c1'), [7]);
  });

  dataTest('what waits to be sent stays', (tester) async {
    final server = withGroup();
    final phone = await TestPhone.start(tester, server);
    await phone.repository.openChat('c1');
    await settle(tester);
    server
      ..unreachable = true
      ..wire.drop();
    await settle(tester);
    await phone.repository.sendText('c1', 'waiting');
    await settle(tester);

    addAgain(server);
    server.unreachable = false;
    await settle(tester, const Duration(seconds: 40));
    expect([for (final m in phone.repository.messagesFor('c1')) m.text], ['text 7', 'waiting']);
  });

  dataTest('without a network, nothing is looked for before the first message one may see',
      (tester) async {
    final server = FakeServer()
      ..history['c1'] = [message(7), message(8)]
      ..chats = [group(last: 8, start: 6)];
    final name = newDatabase();
    final before = await TestPhone.start(tester, server, database: name);
    await before.repository.openChat('c1');
    await settle(tester);
    await before.stop();

    server.unreachable = true;
    final phone = await TestPhone.start(tester, server, database: name, connect: false);
    await phone.repository.openChat('c1');
    await settle(tester);
    expect(phone.seqs('c1'), [7, 8]);
    server.requests.clear();
    await phone.repository.loadOlderMessages('c1');
    await settle(tester);
    expect(phone.repository.hasMoreHistory('c1'), isFalse);
    expect(server.requests, isEmpty);
  });

  dataTest('messages after the start are left alone each time the list comes', (tester) async {
    final server = FakeServer()
      ..history['c1'] = [message(7), message(8)]
      ..chats = [group(last: 8, start: 6)];
    final phone = await TestPhone.start(tester, server);
    await phone.repository.openChat('c1');
    await settle(tester);
    server.wire.say('chat', group(last: 8, start: 6, open: true));
    await settle(tester);
    expect(phone.seqs('c1'), [7, 8]);
    expect(phone.chat('c1').newMembersSeeHistory, isTrue);
  });

  dataTest('the owner chooses what new members see', (tester) async {
    final server = withGroup();
    final phone = await TestPhone.start(tester, server);
    expect(phone.chat('c1').newMembersSeeHistory, isFalse);
    server.onRequest =
        (request) => request.method == 'PATCH' ? answer(group(last: 4, open: true)) : null;
    await phone.repository.people.changeRoom('c1', newMembersSeeHistory: true);
    await settle(tester);
    expect(server.asked('PATCH', '/v1/chats/c1').single.body, '{"new_members_see_history":true}');
    expect(phone.chat('c1').newMembersSeeHistory, isTrue);
    expect(phone.chat('c1').historyAfterSeq, 0);
  });
}
