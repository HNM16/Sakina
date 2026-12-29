// What a phone does with what the server tells it: the list, the messages, the
// outbox, read marks, typing, changes and deletions.
import 'dart:async';

import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/ui/person.dart';

import 'support.dart';

/// A server with one chat in it that holds [messages] messages from the other
/// person, all of them read.
FakeServer withOneChat({int messages = 4}) {
  final server = FakeServer()
    ..history['c1'] = [for (final n in range(1, messages)) message(n)];
  server.chats = [
    chat('c1', lastSeq: messages, read: messages, last: server.history['c1']!.last),
  ];
  return server;
}

/// Keeps frames of [kind] from being answered.
void hold(FakeServer server, String kind) =>
    server.onFrame = (wire, heard, data) => heard == kind;

void main() {
  useTestDatabases();

  group('Sending', () {
    dataTest('a message is on screen at once and gets its number from the ack',
        (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      await settle(tester);

      hold(server, 'send');
      await phone.repository.sendText('c1', '  Салом ');
      await settle(tester);
      expect(phone.sent('c1').state, MessageState.pending);
      expect(phone.sent('c1').text, 'Салом');
      expect(phone.seqs('c1'), [1, 2, 3, 4, null]);

      final asked = server.frames('send').single;
      server.wire.say('sent', {
        'client_id': asked['client_id'],
        'chat_id': 'c1',
        'id': 'id-5',
        'seq': 5,
        'created_at': 1754553605000,
      });
      await settle(tester);
      expect(phone.sent('c1').state, MessageState.sent);
      expect(phone.seqs('c1'), [1, 2, 3, 4, 5]);
      expect(phone.chat('c1').lastSeq, 5);
      expect(phone.chat('c1').unread, 0);
      expect(await phone.repository.unsentCount(), 0);
    });

    dataTest('messages written without a connection go out in their order, chat by chat',
        (tester) async {
      final server = FakeServer()..chats = [chat('c1'), chat('c2')];
      final phone = await TestPhone.start(tester, server);
      server.unreachable = true;
      server.wire.drop();
      await settle(tester);

      for (final (chatId, words) in [
        ('c1', 'one'),
        ('c2', 'two'),
        ('c1', 'three'),
        ('c2', 'four'),
      ]) {
        await phone.repository.sendText(chatId, words);
      }
      await settle(tester, const Duration(seconds: 3));
      expect(server.frames('send'), isEmpty);
      expect(await phone.repository.unsentCount(), 4);

      server.unreachable = false;
      await settle(tester, const Duration(seconds: 30));
      await settle(tester);
      expect(
        [for (final send in server.frames('send')) (send['payload'] as Map)['text']],
        ['one', 'three', 'two', 'four'],
      );
      expect(await phone.repository.unsentCount(), 0);
    });

    dataTest('one message is on its way at a time', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      hold(server, 'send');
      await phone.repository.sendText('c1', 'one');
      await phone.repository.sendText('c1', 'two');
      await settle(tester);
      expect(server.frames('send'), hasLength(1));

      server.wire.say('sent', {
        'client_id': server.frames('send').single['client_id'],
        'chat_id': 'c1',
        'id': 'id-5',
        'seq': 5,
        'created_at': 1754553605000,
      });
      await settle(tester);
      expect(server.frames('send'), hasLength(2));
    });

    dataTest('an error that names a message marks that one failed, and the next goes out',
        (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      server.onFrame = (wire, kind, data) {
        if (kind != 'send' || (data['payload'] as Map)['text'] != 'one') return false;
        wire.say('error', {
          'code': 'forbidden',
          'message': 'words of the server',
          'ref': data['client_id'],
        });
        return true;
      };
      await phone.repository.sendText('c1', 'one');
      await phone.repository.sendText('c1', 'two');
      await settle(tester);

      final own = phone.repository.messagesFor('c1').where((m) => m.senderId == me);
      expect(
        {for (final m in own) m.text: m.state},
        {'one': MessageState.failed, 'two': MessageState.sent},
      );
    });

    dataTest('why a message was refused is known until it is sent again', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      server.onFrame = (wire, kind, data) {
        if (kind != 'send') return false;
        wire.say('error',
            {'code': 'forbidden', 'message': 'only admins can post', 'ref': data['client_id']});
        return true;
      };
      await phone.repository.sendText('c1', 'one');
      await settle(tester);
      final id = phone.sent('c1').clientId;
      expect(phone.repository.refusalOf(id)?.code, 'forbidden');
      server.onFrame = null;
      await phone.repository.retrySend('c1', id);
      await settle(tester);
      expect(phone.sent('c1').state, MessageState.sent);
      expect(phone.repository.refusalOf(id), isNull);
    });

    dataTest('while the server is in trouble a message waits, and goes again by itself',
        (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      var troubles = 2;
      server.onFrame = (wire, kind, data) {
        if (kind != 'send' || troubles-- <= 0) return false;
        wire.say('error', {'code': 'internal', 'message': '', 'ref': data['client_id']});
        return true;
      };
      await phone.repository.sendText('c1', 'one');
      await settle(tester);
      expect(phone.sent('c1').state, MessageState.pending);
      await settle(tester, const Duration(seconds: 2));
      expect(phone.sent('c1').state, MessageState.pending);
      await settle(tester, const Duration(seconds: 4));
      expect(phone.sent('c1').state, MessageState.sent);
      expect({for (final send in server.frames('send')) send['client_id']}, hasLength(1));
    });

    dataTest('one that is in trouble for long lets the next ones by, and goes later',
        (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      var trouble = true;
      server.onFrame = (wire, kind, data) {
        if (kind != 'send' || !trouble || (data['payload'] as Map)['text'] != 'one') {
          return false;
        }
        wire.say('error', {'code': 'internal', 'message': '', 'ref': data['client_id']});
        return true;
      };
      await phone.repository.sendText('c1', 'one');
      await phone.repository.sendText('c1', 'two');
      for (var i = 0; i < 10; i += 1) {
        await settle(tester, const Duration(seconds: 2));
      }
      Map<String, MessageState> states() => {
            for (final m in phone.repository.messagesFor('c1'))
              if (m.senderId == me) m.text: m.state,
          };
      expect(states(), {'one': MessageState.pending, 'two': MessageState.sent});
      trouble = false;
      for (var i = 0; i < 40; i += 1) {
        await settle(tester, const Duration(seconds: 2));
      }
      expect(states(), {'one': MessageState.sent, 'two': MessageState.sent});
    });

    dataTest('what is written now is the newest, whatever the clock of the phone says',
        (tester) async {
      final server = FakeServer();
      final ahead = DateTime.now().add(const Duration(days: 3)).millisecondsSinceEpoch;
      server.chats = [
        chat('c1', lastSeq: 1, last: {...message(1), 'created_at': ahead - 1000}),
        chat('c2', lastSeq: 1, last: {...message(1, chat: 'c2'), 'created_at': ahead}),
      ];
      final phone = await TestPhone.start(tester, server);
      expect([for (final c in phone.repository.chats) c.id], ['c2', 'c1']);
      server.wire.drop();
      server.unreachable = true;
      await settle(tester);
      await phone.repository.sendText('c1', 'one');
      await settle(tester);
      expect([for (final c in phone.repository.chats) c.id], ['c1', 'c2']);
    });

    dataTest('a failed message stays until it is sent again, under the same id',
        (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      server.onFrame = (wire, kind, data) {
        if (kind != 'send') return false;
        wire.say('error', {'code': 'forbidden', 'message': '', 'ref': data['client_id']});
        return true;
      };
      final id = (await phone.repository.sendText('c1', 'Салом'))!;
      await settle(tester);
      expect(phone.sent('c1').state, MessageState.failed);

      // A new connection does not send it by itself.
      server.onFrame = null;
      server.wire.drop();
      await settle(tester, const Duration(seconds: 2));
      expect(phone.repository.connection, SocketStatus.connected);
      expect(server.frames('send'), hasLength(1));

      await phone.repository.retrySend('c1', id);
      await settle(tester);
      expect(phone.sent('c1').state, MessageState.sent);
      expect([for (final send in server.frames('send')) send['client_id']], [id, id]);
      expect(phone.repository.messagesFor('c1').where((m) => m.senderId == me), hasLength(1));
    });

    dataTest('a failed message can be taken away', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      server.onFrame = (wire, kind, data) {
        if (kind != 'send') return false;
        wire.say('error', {'code': 'forbidden', 'message': '', 'ref': data['client_id']});
        return true;
      };
      final id = (await phone.repository.sendText('c1', 'Салом'))!;
      await settle(tester);
      expect(await phone.repository.unsentCount(), 1);

      await phone.repository.discard('c1', id);
      await settle(tester);
      expect(phone.seqs('c1'), [1, 2, 3, 4]);
      expect(await phone.repository.unsentCount(), 0);
      expect(phone.chat('c1').lastMessage?.seq, 4);
    });

    dataTest('one that had left when it was taken away is asked for, as all others have it',
        (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      hold(server, 'send');
      final id = (await phone.repository.sendText('c1', 'Салом'))!;
      await settle(tester);
      await phone.repository.discard('c1', id);
      await settle(tester);
      expect(phone.seqs('c1'), [1, 2, 3, 4]);

      // It was with the server by then.
      final there = message(5, from: me, text: 'Салом', clientId: id);
      server.history['c1']!.add(there);
      server.wire.say('sent', {
        'client_id': id,
        'chat_id': 'c1',
        'id': there['id'],
        'seq': 5,
        'created_at': there['created_at'],
      });
      await settle(tester, const Duration(seconds: 2));
      expect(phone.seqs('c1'), [1, 2, 3, 4, 5]);
      expect(phone.sent('c1').clientId, id);
      expect(server.frames('send'), hasLength(1));
      expect(await phone.repository.unsentCount(), 0);
    });

    dataTest('a recording that waits is counted with what did not leave', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      expect(await phone.repository.unsentCount(), 0);
      await phone.repository.keepRecordings([
        Recording(
          chatId: 'c1',
          file: 'r1-0.m4a',
          durationMs: 19000,
          loudness: const [3, 9],
          at: DateTime(2026, 12, 27, 9),
        ),
      ]);
      expect(await phone.repository.unsentCount(), 1);
      expect([for (final chat in await phone.repository.chatsWithUnsent()) chat.id], ['c1']);
      await phone.repository.keepRecordings(const []);
      expect(await phone.repository.unsentCount(), 0);
      expect(await phone.repository.chatsWithUnsent(), isEmpty);
    });

    dataTest('rate_limited waits as long as the server says and sends again', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      var refusals = 1;
      server.onFrame = (wire, kind, data) {
        if (kind != 'send' || refusals == 0) return false;
        refusals -= 1;
        wire.say('error', {
          'code': 'rate_limited',
          'message': '',
          'ref': data['client_id'],
          'retry_after': 7,
        });
        return true;
      };
      await phone.repository.sendText('c1', 'Салом');
      await settle(tester, const Duration(seconds: 6));
      expect(server.frames('send'), hasLength(1));
      expect(phone.sent('c1').state, MessageState.pending);

      await settle(tester, const Duration(seconds: 2));
      expect(server.frames('send'), hasLength(2));
      expect(phone.sent('c1').state, MessageState.sent);
    });

    dataTest('rate_limited without a time waits 2, 4 and 8 seconds', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      server.onFrame = (wire, kind, data) {
        if (kind != 'send') return false;
        wire.say('error', {'code': 'rate_limited', 'message': '', 'ref': data['client_id']});
        return true;
      };
      await phone.repository.sendText('c1', 'Салом');
      await settle(tester);
      final after = <int>[];
      var heard = 1;
      for (var second = 1; second <= 15; second++) {
        await settle(tester, const Duration(seconds: 1));
        if (server.frames('send').length > heard) {
          heard = server.frames('send').length;
          after.add(second);
        }
      }
      expect(after, [2, 6, 14]);
      expect(phone.sent('c1').state, MessageState.pending);
    });

    dataTest('a connection that says nothing at all is opened anew', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      server.onFrame = (wire, kind, data) => wire == server.wires.first;
      final id = await phone.repository.sendText('c1', 'Салом');
      await settle(tester, const Duration(seconds: 11));
      await settle(tester, const Duration(seconds: 6));
      await settle(tester, const Duration(seconds: 2));
      expect(server.wires, hasLength(2));
      expect([for (final send in server.frames('send')) send['client_id']], [id, id]);
      expect(phone.sent('c1').state, MessageState.sent);
    });

    dataTest('a message that gets no answer lets the others by', (tester) async {
      final server = FakeServer()..chats = [chat('c1'), chat('c2')];
      final phone = await TestPhone.start(tester, server);
      server.onFrame = (wire, kind, data) =>
          kind == 'send' && (data['payload'] as Map)['text'] == 'one';
      await phone.repository.sendText('c1', 'one');
      await phone.repository.sendText('c1', 'two');
      await phone.repository.sendText('c2', 'three');
      List<Object?> gone() =>
          [for (final send in server.frames('send')) (send['payload'] as Map)['text']];

      await settle(tester, const Duration(seconds: 4));
      expect(gone(), ['one', 'three'], reason: 'the other chat after three seconds');
      await settle(tester, const Duration(seconds: 7));
      expect(gone(), ['one', 'three', 'two'], reason: 'the same chat after ten');
      expect(server.wires, hasLength(1));
      expect(await phone.repository.unsentCount(), 1);

      server.onFrame = null;
      server.wire.drop();
      await settle(tester, const Duration(seconds: 2));
      expect(gone(), ['one', 'three', 'two', 'one']);
      expect(await phone.repository.unsentCount(), 0);
    });
  });

  group('A live message', () {
    dataTest('raises the last number and the count of unread', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      expect(phone.chat('c1').unread, 0);

      server.wire
        ..say('message', message(5, text: 'Салом'))
        ..say('message', message(6, text: 'Чӣ хел?'));
      await settle(tester);
      expect(phone.chat('c1').lastSeq, 6);
      expect(phone.chat('c1').unread, 2);
      expect(phone.chat('c1').lastMessage?.text, 'Чӣ хел?');

      // The same one again, as a reconnect may bring it.
      server.wire.say('message', message(6, text: 'Чӣ хел?'));
      await settle(tester);
      expect(phone.chat('c1').unread, 2);
    });

    dataTest('from this person on another phone is not unread', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server.wire.say('message', message(5, from: me));
      await settle(tester);
      expect(phone.chat('c1').lastSeq, 5);
      expect(phone.chat('c1').unread, 0);
    });

    dataTest('brings its chat to the top', (tester) async {
      final server = FakeServer()
        ..chats = [
          chat('a', lastSeq: 9, read: 9, last: message(9, chat: 'a')),
          chat('b', lastSeq: 1, read: 1, last: message(1, chat: 'b')),
        ];
      final phone = await TestPhone.start(tester, server);
      expect([for (final c in phone.repository.chats) c.id], ['a', 'b']);
      server.wire.say('message', {
        ...message(2, chat: 'b'),
        'created_at': 1754559999000,
      });
      await settle(tester);
      expect([for (final c in phone.repository.chats) c.id], ['b', 'a']);
    });

    dataTest('of a burst is told to the screen once in a frame', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      await settle(tester);
      var told = 0;
      phone.repository.addListener(() => told += 1);
      for (final n in range(5, 24)) {
        server.wire.say('message', message(n));
      }
      await settle(tester);
      expect(phone.seqs('c1'), range(1, 24));
      expect(phone.chat('c1').unread, 20);
      expect(told, lessThan(4));
    });

    dataTest('of a chat this phone does not know asks for the list', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server.chats = [
        ...server.chats,
        chat('c2', lastSeq: 1, unread: 1, last: message(1, chat: 'c2')),
      ];
      server.wire.say('message', message(1, chat: 'c2'));
      await settle(tester, const Duration(seconds: 2));
      expect(phone.chat('c2').unread, 1);
    });
  });

  group('Reading', () {
    dataTest('is said to the server when it moves, once', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server.wire
        ..say('message', message(5))
        ..say('message', message(6));
      await settle(tester);

      phone.repository
        ..markRead('c1', 5)
        ..markRead('c1', 5);
      await settle(tester);
      expect(phone.chat('c1').unread, 1);
      phone.repository.markRead('c1', 6);
      await settle(tester);
      expect(phone.chat('c1').unread, 0);
      phone.repository.markRead('c1', 4);
      await settle(tester);
      expect(server.frames('read'), [
        {'chat_id': 'c1', 'up_to_seq': 5},
        {'chat_id': 'c1', 'up_to_seq': 6},
      ]);
    });

    dataTest('without a connection is said at the next one', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server.wire.say('message', message(5));
      await settle(tester);
      server.chats = [chat('c1', lastSeq: 5, read: 4, unread: 1, last: message(5))];
      server.unreachable = true;
      server.wire.drop();
      await settle(tester);
      phone.repository.markRead('c1', 5);
      await settle(tester);
      expect(server.frames('read'), isEmpty);
      expect(phone.chat('c1').unread, 0);

      server.unreachable = false;
      await settle(tester, const Duration(seconds: 30));
      expect(server.frames('read'), [
        {'chat_id': 'c1', 'up_to_seq': 5},
      ]);
      expect(phone.chat('c1').unread, 0);
    });

    dataTest('on another phone of this person moves the same mark here', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server.wire
        ..say('message', message(5))
        ..say('message', message(6));
      await settle(tester);
      server.wire.say('read', {'chat_id': 'c1', 'user_id': me, 'up_to_seq': 6});
      await settle(tester);
      expect(phone.chat('c1').unread, 0);
      expect(phone.chat('c1').readUpToSeq, 6);
      expect(phone.chat('c1').othersReadUpToSeq, 0);
    });

    dataTest('by somebody else moves their mark and never back', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.sendText('c1', 'Салом');
      await settle(tester);
      server.wire.say('read', {'chat_id': 'c1', 'user_id': them, 'up_to_seq': 5});
      await settle(tester);
      expect(phone.chat('c1').othersReadUpToSeq, 5);
      server.wire.say('read', {'chat_id': 'c1', 'user_id': them, 'up_to_seq': 3});
      await settle(tester);
      expect(phone.chat('c1').othersReadUpToSeq, 5);
      expect(phone.chat('c1').readUpToSeq, 4);
    });
  });

  group('Typing', () {
    void typing(FakeServer server, {String who = them}) =>
        server.wire.say('typing', {'chat_id': 'c1', 'user_id': who});

    dataTest('ends by itself within five seconds and says so', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      typing(server);
      await settle(tester);
      expect(phone.repository.typingIn('c1'), [them]);

      var told = 0;
      phone.repository.addListener(() => told += 1);
      await settle(tester, const Duration(seconds: 5));
      expect(phone.repository.typingIn('c1'), isEmpty);
      expect(told, 1);
    });

    dataTest('goes on while it is said again', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      typing(server);
      await settle(tester, const Duration(seconds: 3));
      typing(server);
      await settle(tester, const Duration(seconds: 3));
      expect(phone.repository.typingIn('c1'), [them]);
      await settle(tester, const Duration(seconds: 2));
      expect(phone.repository.typingIn('c1'), isEmpty);
    });

    dataTest('ends at once with a message from that person', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      typing(server);
      await settle(tester);
      server.wire.say('message', message(5));
      await settle(tester);
      expect(phone.repository.typingIn('c1'), isEmpty);
    });

    dataTest('of this person on another phone is not shown', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      typing(server, who: me);
      await settle(tester);
      expect(phone.repository.typingIn('c1'), isEmpty);
    });

    dataTest('is told to the server once in three seconds, and anew after a message',
        (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.sendText('c1', 'Салом');
      await settle(tester);
      phone.repository
        ..notifyTyping('c1')
        ..notifyTyping('c1')
        ..notifyTyping('c1');
      await settle(tester);
      expect(server.frames('typing'), hasLength(1));
      await phone.repository.sendText('c1', 'Салом');
      phone.repository.notifyTyping('c1');
      await settle(tester);
      expect(server.frames('typing'), hasLength(2));
    });

    dataTest('is told to nobody this person has never answered', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      expect(phone.repository.chats.single.answered, isFalse);
      phone.repository.notifyTyping('c1');
      await settle(tester);
      expect(server.frames('typing'), isEmpty);

      await phone.repository.sendText('c1', 'Салом');
      await settle(tester);
      phone.repository.notifyTyping('c1');
      await settle(tester);
      expect(phone.repository.chats.single.answered, isTrue);
      expect(server.frames('typing'), hasLength(1));
    });

    dataTest('is told to a group this person has not written in', (tester) async {
      final server = withOneChat()
        ..chats = [chat('g', kind: 'group', title: 'Оила', lastSeq: 1, last: message(1, chat: 'g'))];
      final phone = await TestPhone.start(tester, server);
      phone.repository.notifyTyping('g');
      await settle(tester);
      expect(server.frames('typing'), hasLength(1));
    });
  });

  group('Catching up', () {
    dataTest('asks from the four numbers kept, and again while there is more',
        (tester) async {
      final server = withOneChat();
      server.chats = [
        chat('c1', lastSeq: 4, read: 4, changeSeq: 7, hideSeq: 2, last: message(4)),
      ];
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      await settle(tester);

      var answers = 0;
      server.onFrame = (wire, kind, data) {
        if (kind != 'sync') return false;
        answers += 1;
        wire.say('sync', {
          'chat_id': 'c1',
          'messages': answers == 1 ? [message(5)] : <Json>[],
          'has_more': false,
          'changes': [
            if (answers == 1) message(2, text: 'new words', edited: true, changeSeq: 8),
            if (answers == 2) message(3, deleted: true, changeSeq: 9),
          ],
          'change_seq': answers == 1 ? 8 : 9,
          'hide_seq': 2,
          'more_changes': answers == 1,
        });
        return true;
      };
      server.heard.clear();
      await phone.repository.resync();
      await settle(tester, const Duration(milliseconds: 200));

      final cursors = [
        for (final sync in server.frames('sync')) (sync['cursors'] as List).single,
      ];
      expect(cursors, [
        {'chat_id': 'c1', 'last_seq': 4, 'change_seq': 7, 'hide_seq': 2},
        {'chat_id': 'c1', 'last_seq': 5, 'change_seq': 8, 'hide_seq': 2},
      ]);
      expect(phone.seqs('c1'), [1, 2, 4, 5]);
      expect(phone.repository.messageAt('c1', 2)?.text, 'new words');
    });

    dataTest('too far behind takes the newest page and goes on from there', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      await settle(tester);

      // Four hundred messages later.
      server.history['c1'] = [for (final n in range(1, 400)) message(n)];
      server.onFrame = (wire, kind, data) {
        if (kind != 'sync') return false;
        final from = ((data['cursors'] as List).single as Map)['last_seq'] as int;
        final after = [for (final n in range(from + 1, 400)) n];
        wire.say('sync', {
          'chat_id': 'c1',
          'messages': after.length > 200 ? <Json>[] : [for (final n in after) message(n)],
          'has_more': after.length > 200,
          'changes': <Json>[],
          'change_seq': 0,
          'hide_seq': 0,
          'more_changes': false,
        });
        return true;
      };
      await phone.repository.catchUp();
      await settle(tester, const Duration(seconds: 1));
      expect(phone.seqs('c1'), range(301, 400));

      await phone.repository.loadOlderMessages('c1');
      await settle(tester);
      expect(phone.seqs('c1'), range(251, 400));
    });

    dataTest('a number that was skipped is asked for', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      await settle(tester);
      server
        ..history['c1'] = [for (final n in range(1, 7)) message(n)]
        ..heard.clear();
      server.wire.say('message', message(7));
      await settle(tester, const Duration(seconds: 2));
      expect(((server.frames('sync').single['cursors'] as List).single as Map)['last_seq'], 4);
      await settle(tester);
      expect(phone.seqs('c1'), range(1, 7));
      expect(phone.chat('c1').unread, 3);
    });
  });

  group('Changes', () {
    dataTest('new words from a frame, in the chat and in the list', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      server.wire.say('changed', {
        'message': message(4, text: 'other words', edited: true, changeSeq: 1),
      });
      await settle(tester);
      final changed = phone.repository.messageAt('c1', 4)!;
      expect(changed.text, 'other words');
      expect(changed.editedAt, isNotNull);
      expect(phone.chat('c1').lastMessage?.text, 'other words');
      expect(phone.chat('c1').changeSeq, 1);
    });

    dataTest('an older copy does not take the place of a newer one', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      server.wire
        ..say('changed', {
          'message': message(4, text: 'second', edited: true, changeSeq: 2),
        })
        ..say('changed', {
          'message': message(4, text: 'first', edited: true, changeSeq: 1),
        });
      await settle(tester);
      expect(phone.repository.messageAt('c1', 4)?.text, 'second');
    });

    dataTest('a deleted message is not drawn, and a quote knows of it', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      server.wire
        ..say('changed', {'message': message(4, deleted: true, changeSeq: 1)})
        // An older copy of it, from a page that was on its way.
        ..say('message', message(4));
      await settle(tester);
      expect(phone.seqs('c1'), [1, 2, 3]);
      expect(phone.repository.wasDeleted('c1', 4), isTrue);
      expect(phone.repository.wasDeleted('c1', 3), isFalse);
      expect(phone.chat('c1').lastMessage?.seq, 3);
    });

    dataTest('a deleted unread message is no longer counted', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server.wire
        ..say('message', message(5))
        ..say('message', message(6));
      await settle(tester);
      expect(phone.chat('c1').unread, 2);
      server.wire.say('changed', {'message': message(5, deleted: true, changeSeq: 1)});
      await settle(tester);
      expect(phone.chat('c1').unread, 1);
    });

    dataTest('a change of a message that is not here yet asks for what is missing',
        (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server
        ..history['c1'] = [for (final n in range(1, 5)) message(n)]
        ..heard.clear();
      server.wire.say('changed', {
        'message': message(5, text: 'late', edited: true, changeSeq: 1),
      });
      await settle(tester, const Duration(milliseconds: 200));
      expect((server.frames('sync').single['cursors'] as List).single, {
        'chat_id': 'c1',
        'last_seq': 4,
        'change_seq': 0,
        'hide_seq': 0,
      });
      expect(phone.chat('c1').changeSeq, 0);
    });

    dataTest('own words are changed over HTTP and shown', (tester) async {
      final server = withOneChat();
      server.history['c1']!.add(message(5, from: me, text: 'before'));
      server.chats = [
        chat('c1', lastSeq: 5, read: 5, last: server.history['c1']!.last),
      ];
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      await settle(tester);
      server.onRequest = (request) => request.method == 'PATCH'
          ? answer({
              'message': message(5, from: me, text: 'after', edited: true, changeSeq: 1),
            })
          : null;
      await phone.repository.editText('c1', 5, 'after');
      await settle(tester);
      expect(server.asked('PATCH', '/v1/chats/c1/messages/5').single.body, '{"text":"after"}');
      expect(phone.repository.messageAt('c1', 5)?.text, 'after');
    });

    dataTest('a message is deleted for oneself or for everybody', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      await settle(tester);
      server.onRequest = (request) {
        if (request.method != 'DELETE') return null;
        final own = request.url.queryParameters['for'] == 'me';
        return answer({
          'message': message(own ? 4 : 3, deleted: true, changeSeq: own ? 0 : 1),
          if (own) 'hide_seq': 1,
        });
      };
      await phone.repository.deleteMessage('c1', 4, forEveryone: false);
      await phone.repository.deleteMessage('c1', 3, forEveryone: true);
      await settle(tester);
      expect(phone.seqs('c1'), [1, 2]);
      expect(phone.chat('c1').hideSeq, 1);
      expect(phone.chat('c1').changeSeq, 1);
    });
  });

  group('A room', () {
    dataTest('that was removed goes from the list with its messages', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      await settle(tester);
      server.wire.say('chat_removed', {'chat_id': 'c1'});
      await settle(tester);
      expect(phone.repository.chats, isEmpty);
      expect(phone.repository.messagesFor('c1'), isEmpty);
      final rows = await phone.store.countRows();
      expect(rows['chats'], 0);
      expect(rows['messages'], 0);
    });

    dataTest('that is not in the next list goes too', (tester) async {
      final server = FakeServer()
        ..chats = [chat('c1'), chat('c2', lastSeq: 1, last: message(1, chat: 'c2'))];
      final phone = await TestPhone.start(tester, server);
      expect(phone.repository.chats, hasLength(2));
      server
        ..chats = [chat('c1')]
        ..wire.drop();
      await settle(tester, const Duration(seconds: 2));
      expect([for (final c in phone.repository.chats) c.id], ['c1']);
      expect((await phone.store.countRows())['messages'], 0);
    });

    dataTest('keeps the settings that the server answers with', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server.onRequest = (request) => request.url.path == '/v1/chats/c1/settings'
          ? answer(chat('c1', lastSeq: 4, read: 4, muted: true, pinned: true))
          : null;
      await phone.repository.changeSettings('c1', muted: true, pinned: true);
      await settle(tester);
      expect(phone.chat('c1').muted, isTrue);
      expect(phone.chat('c1').pinned, isTrue);
      expect(phone.chat('c1').archived, isFalse);
      expect(
        server.asked('PATCH', '/v1/chats/c1/settings').single.body,
        '{"muted":true,"pinned":true}',
      );
    });

    dataTest('comes out of the archive with a new message, unless it is muted',
        (tester) async {
      final server = FakeServer()
        ..chats = [
          chat('loud', lastSeq: 3, read: 3, archived: true),
          chat('muted', lastSeq: 3, read: 3, archived: true, muted: true),
        ];
      final phone = await TestPhone.start(tester, server);
      expect(phone.chat('loud').archived, isTrue);
      server.wire
        ..say('message', message(4, chat: 'loud'))
        ..say('message', message(4, chat: 'muted'));
      await settle(tester);
      expect(phone.chat('loud').archived, isFalse);
      expect(phone.chat('muted').archived, isTrue);
    });
  });

  group('People', () {
    dataTest('keep their name here after they left', (tester) async {
      final server = FakeServer()
        ..chats = [
          chat('g', kind: 'group', title: 'Оила', members: [
            user(me),
            user(them, name: 'Нозанин'),
            user('third', name: '', username: 'farrukh'),
          ]),
        ];
      final database = newDatabase();
      final phone = await TestPhone.start(tester, server, database: database);
      expect(phone.repository.nameOf(them), 'Нозанин');
      expect(phone.repository.nameOf('third'), '@farrukh');
      expect(phone.repository.nameOf('nobody'), isNull);

      server.wire.say('chat', chat('g', kind: 'group', title: 'Оила', members: [user(me)]));
      await settle(tester);
      expect(phone.chat('g').members, hasLength(1));
      expect(phone.repository.nameOf(them), 'Нозанин');

      // And after the app was started anew without a network.
      await phone.stop();
      final later = await TestPhone.start(
        tester,
        FakeServer()..unreachable = true,
        database: database,
        connect: false,
      );
      expect(later.repository.nameOf(them), 'Нозанин');
    });

    dataTest('who change their name have it everywhere', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server.wire.say('user', user(them, name: 'Зарина'));
      await settle(tester);
      expect(phone.repository.nameOf(them), 'Зарина');
      expect(
        chatTitle(
          const L10n(Locale('ru')),
          phone.chat('c1'),
          selfId: me,
          nameOf: phone.repository.nameOf,
        ),
        'Зарина',
      );
    });

    dataTest('and this person themself, whose own page is read again', (tester) async {
      final server = withOneChat();
      await TestPhone.start(tester, server);
      server.wire.say('user', user(me, name: 'Ман'));
      await settle(tester);
      expect(server.asked('GET', '/v1/me'), hasLength(1));
    });
  });

  group('The first list', () {
    dataTest('is waited for on an empty phone until the first sync ended', (tester) async {
      final server = FakeServer()..silent = true;
      final phone = await TestPhone.start(tester, server, connect: false);
      expect(phone.repository.loading, isTrue);
      unawaited(phone.socket.connect(token: 'access', deviceId: 'device'));
      await settle(tester, const Duration(seconds: 5));
      expect(phone.repository.loading, isTrue);
      expect(phone.repository.firstLoadFailed, isFalse);
      expect(phone.repository.chats, isEmpty);
    });

    dataTest('that is empty is known to be empty', (tester) async {
      final phone = await TestPhone.start(tester, FakeServer());
      expect(phone.repository.loading, isFalse);
      expect(phone.repository.firstLoadFailed, isFalse);
      expect(phone.repository.chats, isEmpty);
    });

    dataTest('that could not come says so, and comes when asked for again', (tester) async {
      final server = withOneChat()..unreachable = true;
      final phone = await TestPhone.start(tester, server);
      expect(phone.repository.loading, isFalse);
      expect(phone.repository.firstLoadFailed, isTrue);

      server.unreachable = false;
      await phone.repository.resync();
      await settle(tester);
      expect(phone.repository.loading, isFalse);
      expect(phone.repository.firstLoadFailed, isFalse);
      expect(phone.repository.chats, hasLength(1));
    });

    dataTest('is there at once on a phone that has it', (tester) async {
      final database = newDatabase();
      final first = await TestPhone.start(tester, withOneChat(), database: database);
      await first.stop();
      final phone = await TestPhone.start(
        tester,
        FakeServer()..unreachable = true,
        database: database,
      );
      expect(phone.repository.loading, isFalse);
      expect(phone.repository.firstLoadFailed, isFalse);
      expect(phone.repository.chats, hasLength(1));
    });
  });

  group('The history of a chat', () {
    dataTest('counts as fetched only when it came', (tester) async {
      final server = withOneChat(messages: 60);
      final phone = await TestPhone.start(tester, server);
      expect(phone.repository.historyState('c1'), HistoryState.idle);
      server.onRequest = (request) =>
          request.url.path.endsWith('/messages') ? refusal(500, 'internal') : null;

      unawaited(phone.repository.openChat('c1'));
      expect(phone.repository.historyState('c1'), HistoryState.loading);
      await settle(tester);
      expect(phone.repository.historyState('c1'), HistoryState.failed);

      server.onRequest = null;
      await phone.repository.retryHistory('c1');
      await settle(tester);
      expect(phone.repository.historyState('c1'), HistoryState.ready);
      expect(phone.seqs('c1'), range(11, 60));
      expect(phone.repository.hasMoreHistory('c1'), isTrue);
    });

    dataTest('that failed comes with the next connection', (tester) async {
      final server = withOneChat();
      final phone = await TestPhone.start(tester, server);
      server.unreachable = true;
      server.wire.drop();
      await settle(tester);
      await phone.repository.openChat('c1');
      await settle(tester);
      expect(phone.repository.historyState('c1'), HistoryState.failed);
      expect(phone.seqs('c1'), [4], reason: 'what the phone has stays on screen');

      server.unreachable = false;
      await settle(tester, const Duration(seconds: 30));
      expect(phone.repository.historyState('c1'), HistoryState.ready);
      expect(phone.seqs('c1'), [1, 2, 3, 4]);
    });

    dataTest('opens with everything on the phone, also when a message came first',
        (tester) async {
      final database = newDatabase();
      final first = await TestPhone.start(tester, withOneChat(), database: database);
      await first.repository.openChat('c1');
      await settle(tester);
      await first.stop();

      final server = withOneChat();
      final phone = await TestPhone.start(tester, server, database: database);
      server.wire.say('message', message(5));
      await settle(tester);
      server.unreachable = true;
      await phone.repository.openChat('c1');
      await settle(tester);
      expect(phone.seqs('c1'), [1, 2, 3, 4, 5]);
    });

    dataTest('goes back page by page to the first message', (tester) async {
      final server = withOneChat(messages: 130);
      final phone = await TestPhone.start(tester, server);
      await phone.repository.openChat('c1');
      await settle(tester);
      expect(phone.seqs('c1'), range(81, 130));
      for (var i = 0; i < 4 && phone.repository.hasMoreHistory('c1'); i++) {
        await phone.repository.loadOlderMessages('c1');
        await settle(tester);
      }
      expect(phone.seqs('c1'), range(1, 130));
      expect(phone.repository.hasMoreHistory('c1'), isFalse);
    });
  });

  dataTest('update_required ends the reconnects and is known', (tester) async {
    final server = withOneChat();
    final phone = await TestPhone.start(tester, server);
    expect(phone.repository.mustUpdate, isFalse);
    server.onFrame = (wire, kind, data) {
      if (kind != 'hello') return false;
      wire
        ..say('error', {'code': 'update_required', 'message': ''})
        ..drop();
      return true;
    };
    server.wire.drop();
    await settle(tester, const Duration(seconds: 2));
    expect(phone.repository.mustUpdate, isTrue);
    final knocks = server.knocks;
    await phone.repository.catchUp();
    await phone.repository.sendText('c1', 'Салом');
    await settle(tester, const Duration(minutes: 5));
    expect(server.knocks, knocks);
    expect(phone.repository.chats, hasLength(1));
  });

  dataTest('a sign-in elsewhere and a closed report are passed on', (tester) async {
    final server = withOneChat();
    final phone = await TestPhone.start(tester, server);
    final heard = <Json>[];
    final listening = phone.repository.notices.listen(heard.add);
    server.wire
      ..say('new_sign_in', {'device_name': 'Redmi A3', 'at': 1})
      ..say('report_closed', {'id': 'r1'});
    await settle(tester);
    expect([for (final notice in heard) notice['t']], ['new_sign_in', 'report_closed']);
    unawaited(listening.cancel());
  });

  dataTest('a frame of another shape is put aside and the next one is taken', (tester) async {
    final server = withOneChat();
    final phone = await TestPhone.start(tester, server);
    server.wire
      ..say('message', {'chat_id': 'c1'})
      ..say('read', {'chat_id': 'c1'})
      ..say('something_new', {})
      ..say('message', message(5));
    await settle(tester);
    expect(phone.chat('c1').lastSeq, 5);
  });
}
