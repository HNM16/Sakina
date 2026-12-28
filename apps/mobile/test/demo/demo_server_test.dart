/// The demo's server on its own, against the app's own client.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sakina/src/api_account.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/api_people.dart';
import 'package:sakina/src/demo/demo_alerts.dart';
import 'package:sakina/src/demo/demo_app.dart';
import 'package:sakina/src/demo/demo_server.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/models.dart';

import 'demo_support.dart';

/// Every `call('METHOD', path)` written in [file], the parts that vary left open.
List<({String method, RegExp path})> _callsIn(String file) => [
      for (final found in RegExp(r"call\(\s*'([A-Z]+)',\s*'([^']+)'")
          .allMatches(File(file).readAsStringSync()))
        (
          method: found[1]!,
          path: RegExp(
              '^${found[2]!.replaceAll(RegExp(r'\$\{[^}]*\}|\$\w+'), '[^/]+')}\$'),
        ),
    ];

/// Lets what the server holds for later happen, without minding its refusals.
Future<void> _try(Future<Object?> Function() ask) async {
  try {
    await ask();
  } on ApiException {
    // A refusal in the server's shape is an answer like any other here.
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('routes', () {
    test('every method and path the app asks has a route', () async {
      final server = demoServer(pace: const Duration(microseconds: 100));
      final noting = NotingClient(server.client);
      final api = await signedIn(server, through: noting);

      final oila = demoChatIds['oila']!;
      final ocha = demoPerson('ocha').id;

      await _try(() => api.refresh(api.refreshToken!));
      await _try(() => api.registerPushToken(
          deviceId: demoId(0x999), token: 't', provider: 'fcm'));
      await _try(api.clearPushToken);
      await _try(api.listChats);
      await _try(() => api.createDirectChat(ocha));
      await _try(() => api.createGroup(title: 'Сафар', memberIds: [ocha]));
      await _try(() => api.createChannel(title: 'Хабарҳо', username: 'habarho'));
      await _try(() => api.joinChannel('zarina_kitob'));
      await _try(() => api.addMembers(oila, [demoPerson('umed').id]));
      await _try(() => api.listMembers(oila));
      await _try(() => api.removeMember(oila, demoPerson('umed').id));
      await _try(() => api.setRole(oila, ocha, 'admin'));
      await _try(() => api.updateChat(oila, title: 'Оилаи мо'));
      await _try(() => api.changeSettings(oila, muted: true));
      await _try(() => api.history(oila));
      await _try(() => api.changes(oila, changeSeq: 0, hideSeq: 0));
      await _try(() => api.editMessage(oila, 4, 'Мешавад, меоем'));
      await _try(() => api.deleteMessage(oila, 4, forEveryone: false));
      await _try(() => api.requestUpload(
          chatId: oila, name: 'a.pdf', mime: 'application/pdf', size: 10));
      await _try(() => api.mediaUrl(chatId: oila, key: 'chat/$oila/file/a.pdf'));

      await _try(api.me);
      await _try(() => api.changeMe({'about': 'Ман дар хона'}));
      await _try(api.myLink);
      await _try(api.newLink);
      await _try(api.devices);
      await _try(api.askDeviceCode);
      await _try(() => api.signOutDevice(demoId(0x602), code: demoCode));
      await _try(() => api.signOutOthers(code: demoCode));
      await _try(api.invites);
      await _try(api.newInvite);
      await _try(() => api.setMyPhoto('photo/none'));
      await _try(api.removeMyPhoto);
      await _try(() => api.setChatPhoto(oila, 'photo/none'));
      await _try(() => api.removeChatPhoto(oila));

      await _try(() => api.byName('zarina_kitob'));
      await _try(() => api.nameStatus('nekruz_new'));
      await _try(() => api.person(ocha));
      await _try(() => api.openLink('demo-link-to-me-2'));
      await _try(() => api.block(ocha));
      await _try(api.blocked);
      await _try(() => api.unblock(ocha));
      await _try(() => api.report(ReportDraft(
          reason: ReportReason.spam, target: ReportTarget.person(ocha))));
      await _try(api.reports);

      // The photo upload is made by the phone, so its ticket is asked directly.
      await _try(() => api.call('POST', '/v1/photos', body: {'size': 10, 'small_size': 5}));
      await _try(() => api.call('GET', '/v1/photos/url',
          query: {'key': demoPhotoKey('non')!, 'size': 'small'}));
      await _try(api.logout);

      expect(noting.asked.where((a) => a.body.contains('no route')), isEmpty);
      for (final file in [
        'lib/src/api_client.dart',
        'lib/src/api_account.dart',
        'lib/src/api_people.dart',
      ]) {
        for (final call in _callsIn(file)) {
          expect(
            noting.asked.any(
                (a) => a.method == call.method && call.path.hasMatch(a.url.path)),
            isTrue,
            reason: '$file asks ${call.method} ${call.path.pattern}: add it above',
          );
        }
      }
      server.dispose();
    });

    test('a path that is not known is 404 in the shape of the server', () async {
      final server = demoServer();
      final api = await signedIn(server);
      await expectLater(
        api.call('GET', '/v1/nothing'),
        throwsA(isA<ApiException>()
            .having((e) => e.status, 'status', 404)
            .having((e) => e.code, 'code', 'not_found')),
      );
      server.dispose();
    });

    test('nothing goes to another host', () async {
      final server = demoServer();
      await expectLater(
        server.client.get(Uri.parse('https://example.com/v1/chats')),
        throwsA(isA<http.ClientException>()),
      );
      server.dispose();
    });
  });

  group('signing in', () {
    test('the code comes back as dev_code, and another code is refused', () async {
      final server = demoServer();
      final api = ApiClient(baseUrl: 'https://$demoHost', client: server.client);
      expect((await api.requestOtp('anyone@example.com')).devCode, demoCode);
      await expectLater(
        api.verifyOtp(email: 'anyone@example.com', code: '000000', deviceId: demoId(9)),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)),
      );
      final result = await api.verifyOtp(
          email: 'anyone@example.com', code: demoCode, deviceId: demoId(9));
      expect(result.user.displayName, 'Некруз Раҳимов');
      expect(result.isNewUser, isFalse);
      final rotated = await api.refresh(result.tokens.refreshToken);
      expect(rotated.accessToken, isNot(result.tokens.accessToken));
      server.dispose();
    });

    test('somebody new needs the invitation, and starts with nothing', () async {
      final server = demoServer();
      final api = ApiClient(baseUrl: 'https://$demoHost', client: server.client);
      Future<({PublicUser user, AuthTokens tokens, bool isNewUser})> verify(String? code) =>
          api.verifyOtp(
            email: 'New@example.com',
            code: demoCode,
            deviceId: demoId(9),
            inviteCode: code,
          );
      for (final (typed, answer) in [
        (null, 'required'),
        ('ABCD2345', 'unknown'),
      ]) {
        await expectLater(
          verify(typed),
          throwsA(isA<ApiException>()
              .having((e) => e.code, 'code', 'forbidden')
              .having((e) => e.invite, 'invite', answer)),
        );
      }
      final result = await verify('test-23 45');
      expect(result.isNewUser, isTrue);
      expect(result.user.displayName, isEmpty);
      expect(result.tokens.invitedBy!.id, demoPerson('zarina').id);
      api.accessToken = result.tokens.accessToken;
      expect(await api.listChats(), isEmpty);
      expect((await api.me()).devices, hasLength(1));
      // The channels are there to be joined.
      final channel = await api.joinChannel('guliston_mahalla');
      expect(channel.memberCount, 184);
      server.dispose();
    });

    test('the list is the one of the design', () async {
      final server = demoServer();
      final api = await signedIn(server);
      final chats = await api.listChats();
      expect(chats, hasLength(9), reason: 'the eight, and the long one to scroll');
      int unread(String key) =>
          chats.singleWhere((c) => c.id == demoChatIds[key]).unread;
      expect(
        [unread('ocha'), unread('mahalla'), unread('brigada'), unread('oila')],
        [2, 1, 14, 0],
      );
      expect(chats.where((c) => c.pinned).map((c) => c.id), [demoChatIds['oila']]);
      expect(chats.where((c) => c.muted).map((c) => c.id),
          unorderedEquals([demoChatIds['mahalla'], demoChatIds['sinf']]));
      server.dispose();
    });

    test('signing out and in again starts the world anew', () async {
      final server = demoServer();
      var api = await signedIn(server);
      await api.changeSettings(demoChatIds['oila']!, muted: true);
      await api.logout();
      api = await signedIn(server);
      final oila = (await api.listChats()).singleWhere((c) => c.id == demoChatIds['oila']);
      expect(oila.muted, isFalse);
      server.dispose();
    });
  });

  group('it lives', () {
    test('Оча reads, types and answers', () async {
      final server = demoServer();
      await signedIn(server);
      final socket = await Socket.open(server);

      final ack = await socket.say('ocha', demoId(0x7001), 'Салом, оча');
      expect(ack['seq'], 8);
      await socket.next('read', (d) => d['up_to_seq'] == 8);
      await socket.next('typing', (d) => d['user_id'] == demoPerson('ocha').id);
      final answer = await socket.next('message', (d) => d['seq'] == 9);
      expect(answer['sender_id'], demoPerson('ocha').id);
      expect((answer['payload'] as Map)['text'], demoPerson('ocha').answers.first);
      expect(socket.types().indexOf('sent'), lessThan(socket.types().indexOf('read')));

      await socket.close();
      server.dispose();
    });

    test('the first message to Умед does not go, the second try does', () async {
      final server = demoServer();
      await signedIn(server);
      final socket = await Socket.open(server);
      final id = demoId(0x7002);

      final refused = await socket.say('umed', id, 'Привет');
      expect(refused['ref'], id);
      expect(socket.types(), isNot(contains('sent')));

      socket.seen.clear();
      final ack = await socket.say('umed', id, 'Привет');
      expect(ack['client_id'], id);
      expect(ack['seq'], isNotNull);
      final answer = await socket.next('message');
      expect(answer['sender_id'], demoPerson('umed').id);

      await socket.close();
      server.dispose();
    });

    test('a message sent twice is kept once', () async {
      final server = demoServer();
      final api = await signedIn(server);
      final socket = await Socket.open(server);
      final first = await socket.say('ocha', demoId(0x7003), 'як');
      socket.seen.clear();
      final again = await socket.say('ocha', demoId(0x7003), 'як');
      expect(again['seq'], first['seq']);
      final held = (await api.history(demoChatIds['ocha']!)).messages;
      expect(held.where((m) => m.clientId == demoId(0x7003)), hasLength(1));
      await socket.close();
      server.dispose();
    });

    test('in the slow room history and sending take their time', () async {
      const slow = Duration(milliseconds: 40);
      final server = demoServer(pace: slow);
      final api = await signedIn(server);

      var watch = Stopwatch()..start();
      final page = await api.history(demoChatIds['brigada']!);
      expect(watch.elapsed, greaterThanOrEqualTo(slow * 3.9));
      expect(page.messages, hasLength(14));

      final socket = await Socket.open(server);
      watch = Stopwatch()..start();
      await socket.say('brigada', demoId(0x7004), 'Я на месте');
      expect(watch.elapsed, greaterThanOrEqualTo(slow * 2.9));
      await socket.close();
      server.dispose();
    });

    test('one person of a group answers every second message', () async {
      final server = demoServer();
      final api = await signedIn(server);
      final socket = await Socket.open(server);
      for (var i = 1; i <= 4; i++) {
        await socket.say('oila', demoId(0x7100 + i), 'паём $i');
      }
      await Future<void>.delayed(second * 12);
      final mine = (await api.history(demoChatIds['oila']!)).messages;
      final answers = mine.where((m) => m.seq! > 7 && m.senderId != demoMe);
      expect(answers, hasLength(2));
      await socket.close();
      server.dispose();
    });

    test('nobody writes in the channel that is only read', () async {
      final server = demoServer();
      await signedIn(server);
      final socket = await Socket.open(server);
      final refused = await socket.say('mahalla', demoId(0x7005), 'салом');
      expect(refused['code'], 'forbidden');
      await socket.close();
      server.dispose();
    });

    test('Мадина writes once by herself', () async {
      final server = demoServer();
      await signedIn(server);
      var socket = await Socket.open(server);
      final message = await socket.next('message');
      expect(message['chat_id'], demoChatIds['madina']);
      expect((message['payload'] as Map)['text'], demoMadinaWrites);
      await socket.close();

      socket = await Socket.open(server);
      await Future<void>.delayed(second * 30);
      expect(socket.types(), isNot(contains('message')));
      await socket.close();
      server.dispose();
    });

    test('somebody writes a little after the app has left the front', () async {
      final server = demoServer();
      final alerts = demoConfig(server: server).alerts!() as DemoAlerts;
      await signedIn(server);
      final socket = await Socket.open(server);
      alerts.onAway!();
      final from = demoPerson('ocha');
      final message = await socket.next('message', (data) => data['sender_id'] == from.id);
      expect(message['chat_id'], demoChatIds['ocha']);
      expect((message['payload'] as Map)['text'], from.answers.first);
      await socket.close();
      server.dispose();
    });

    test('what was written is there after a restart', () async {
      final memory = DemoMemoryInPlace();
      var server = demoServer(memory: memory);
      await signedIn(server);
      var socket = await Socket.open(server);
      await socket.say('ocha', demoId(0x7006), 'Пагоҳ меоям');
      await socket.next('message', (d) => d['sender_id'] == demoPerson('ocha').id);
      await socket.close();
      server.dispose();

      server = demoServer(memory: memory);
      socket = await Socket.open(server);
      final api = ApiClient(baseUrl: 'https://$demoHost', client: server.client)
        ..accessToken = 'demo-access-1';
      final texts = [
        for (final m in (await api.history(demoChatIds['ocha']!)).messages)
          m.payload['text'],
      ];
      expect(texts, containsAllInOrder(['Пагоҳ меоям', demoPerson('ocha').answers.first]));
      await socket.close();
      server.dispose();
    });

    test('and a file that was sent, and nothing new takes its number', () async {
      final memory = DemoMemoryInPlace();
      final oila = demoChatIds['oila']!;
      final ids = <String>{};
      late String sent;
      for (var start = 0; start < 3; start += 1) {
        final server = demoServer(memory: memory);
        final api = start == 0
            ? await signedIn(server)
            : (ApiClient(baseUrl: 'https://$demoHost', client: server.client)
              ..accessToken = 'demo-access-1');
        if (start > 0) {
          final url = await api.mediaUrl(chatId: oila, key: sent);
          expect((await server.client.get(Uri.parse(url))).bodyBytes, [1, 2, 3, 4]);
        }
        final ticket = await api.requestUpload(
            chatId: oila, name: 'a.txt', mime: 'text/plain', size: 4);
        expect(ids.add(ticket.key), isTrue, reason: 'start $start');
        if (start == 0) sent = ticket.key;
        await server.client.put(Uri.parse(ticket.url),
            headers: ticket.headers, body: [1, 2, 3, 4]);
        final socket = await Socket.open(server);
        final ack = await socket.say('oila', demoId(0x7100 + start), 'раз');
        expect(ids.add('${ack['id']}'), isTrue, reason: 'start $start');
        await socket.close();
        server.dispose();
      }
    });

    test('a count the phone holds beyond the server is taken up', () async {
      final server = demoServer();
      await signedIn(server);
      final socket = await Socket.open(server);
      socket.send('sync', {
        'cursors': [
          {'chat_id': demoChatIds['ocha'], 'last_seq': 30},
        ],
      });
      final chat = await socket.next('chat', (d) => d['id'] == demoChatIds['ocha']);
      expect(chat['last_seq'], 30);
      final ack = await socket.say('ocha', demoId(0x7007), 'боз');
      expect(ack['seq'], 31);
      await socket.close();
      server.dispose();
    });

    test('an edit and a deletion come with the next sync', () async {
      final server = demoServer();
      final api = await signedIn(server);
      final oila = demoChatIds['oila']!;
      final mine = (await api.history(oila)).messages.lastWhere(
          (m) => m.senderId == demoMe && m.payload['type'] == 'text');
      // The saved messages are days old at most by the fixed clock.
      final edited = await api.editMessage(oila, mine.seq!, 'Дигар матн');
      expect(edited.payload['text'], 'Дигар матн');
      expect(edited.editedAt, isNotNull);

      final res = await api.changes(oila, changeSeq: 0, hideSeq: 0);
      expect(res['change_seq'], 1);
      expect(res['changes'], hasLength(1));

      final gone = await api.takeAwayMessage(oila, mine.seq!, forEveryone: true);
      expect(gone.message.deleted, isTrue);
      server.dispose();
    });
  });

  group('files', () {
    test('a photo comes in pieces, as long as it says, and is a PNG', () async {
      final server = demoServer();
      final api = await signedIn(server);
      final ocha = demoChatIds['ocha']!;
      final photo = (await api.history(ocha)).messages.singleWhere(
          (m) => m.payload['type'] == 'media' && m.payload['kind'] == 'image');

      for (final (key, size) in [
        (photo.payload['key'] as String, photo.payload['size'] as int),
        (photo.payload['thumb_key'] as String, null),
      ]) {
        final url = await api.mediaUrl(chatId: ocha, key: key);
        final answer = await server.client.send(http.Request('GET', Uri.parse(url)));
        final pieces = await answer.stream.toList();
        final bytes = pieces.expand((p) => p).toList();
        expect(pieces.length, greaterThan(4));
        expect(bytes.length, answer.contentLength);
        if (size != null) expect(bytes.length, size);
        expect(bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      }
      server.dispose();
    });

    test('every photo of a person is small enough for the store of photos', () async {
      final server = demoServer(pace: const Duration(microseconds: 100));
      final api = await signedIn(server);
      for (final entry in demoPhotoKeys.entries) {
        for (final (size, limit) in [('large', 200 * 1024), ('small', 200 * 1024)]) {
          final res = await api.call('GET', '/v1/photos/url',
              query: {'key': entry.key, 'size': size});
          final got = await server.client.get(Uri.parse(res['url'] as String));
          expect(got.statusCode, 200);
          expect(got.bodyBytes.length, lessThan(limit), reason: '${entry.value} $size');
        }
      }
      server.dispose();
    });

    test('an upload is kept and comes back', () async {
      final server = demoServer();
      final api = await signedIn(server);
      final oila = demoChatIds['oila']!;
      final ticket = await api.requestUpload(
          chatId: oila, name: 'a.txt', mime: 'text/plain', size: 4);
      final put = await server.client.put(Uri.parse(ticket.url),
          headers: ticket.headers, body: [1, 2, 3, 4]);
      expect(put.statusCode, 204);
      final url = await api.mediaUrl(chatId: oila, key: ticket.key);
      expect((await server.client.get(Uri.parse(url))).bodyBytes, [1, 2, 3, 4]);
      server.dispose();
    });
  });

  group('the way to it', () {
    test('without a network nothing gets through, and what is open breaks off', () async {
      final server = demoServer();
      final api = await signedIn(server);
      final socket = await Socket.open(server);
      final waiting = api.listChats();
      server.offline = true;
      await expectLater(
          waiting, throwsA(isA<ApiException>().having((e) => e.code, 'code', 'network')));
      await expectLater(api.listChats(), throwsA(isA<ApiException>()));
      await expectLater(
          server.open(Uri.parse('wss://$demoHost/ws')), throwsA(isA<http.ClientException>()));
      expect(socket.wire.closeCode, 1006);
      server.offline = false;
      expect(await api.listChats(), isNotEmpty);
      await (await Socket.open(server)).close();
      server.dispose();
    });

    test('a silent server takes everything and answers nothing', () async {
      final server = demoServer();
      final api = await signedIn(server);
      final socket = await Socket.open(server);
      socket.seen.clear();
      server.silent = true;
      socket.send('ping', const {});
      var answered = false;
      unawaited(api.listChats().then((_) => answered = true, onError: (_) => answered = true));
      await Future<void>.delayed(second * 5);
      expect(answered, isFalse);
      expect(socket.seen, isEmpty);
      server.silent = false;
      socket.send('ping', const {});
      await socket.next('pong');
      await socket.close();
      server.dispose();
    });

    test('a file goes up in its own time, and stops when it is given up', () async {
      final server = demoServer();
      final api = await signedIn(server);
      const size = 256 * 1024;
      Future<String> ticket() async => (await api.requestUpload(
              chatId: demoChatIds['oila']!, name: 'a.bin', mime: 'application/zip', size: size))
          .url;
      var taken = 0;
      Stream<List<int>> file() async* {
        for (var i = 0; i < 8; i++) {
          taken++;
          yield List.filled(size ~/ 8, i);
        }
      }

      Future<http.StreamedResponse> put(String url, [Future<void>? giveUp]) async {
        final request =
            http.AbortableStreamedRequest('PUT', Uri.parse(url), abortTrigger: giveUp);
        unawaited(request.sink.addStream(file()).then((_) => request.sink.close()));
        return server.client.send(request);
      }

      final clock = Stopwatch()..start();
      expect((await put(await ticket())).statusCode, 204);
      expect(clock.elapsed, greaterThan(second * 2));

      taken = 0;
      final giveUp = Completer<void>();
      final url = await ticket();
      final given = put(url, giveUp.future);
      await Future<void>.delayed(second);
      giveUp.complete();
      await expectLater(given, throwsA(isA<http.RequestAbortedException>()));
      await Future<void>.delayed(second * 6);
      expect(taken, lessThan(8));
      expect((await server.client.get(Uri.parse(url))).statusCode, 404);
      server.dispose();
    });

    test('somebody who was away long gets what they missed in parts', () async {
      final server = demoServer();
      await signedIn(server);
      final socket = await Socket.open(server);
      final long = demoChatIds['long']!;
      final got = <int>[];
      for (var more = true; more;) {
        socket.seen.clear();
        socket.send('sync', {
          'cursors': [
            {'chat_id': long, 'last_seq': got.lastOrNull ?? 0},
          ],
        });
        final answer = await socket.next('sync', (d) => d['chat_id'] == long);
        got.addAll([for (final m in answer['messages'] as List) (m as Map)['seq'] as int]);
        more = answer['has_more'] as bool;
      }
      expect(got, [for (var seq = 1; seq <= demoLongLength; seq++) seq]);
      await socket.close();
      server.dispose();
    });
  });

  test('a voice is a soft tone, as long and as large as its message says', () async {
    final server = demoServer(pace: const Duration(microseconds: 100));
    final api = await signedIn(server);
    var voices = 0;
    for (final chat in await api.listChats()) {
      for (final message in (await api.history(chat.id)).messages) {
        if (message.payload['type'] != 'voice') continue;
        voices++;
        final url = await api.mediaUrl(chatId: chat.id, key: message.payload['key'] as String);
        final bytes = (await server.client.get(Uri.parse(url))).bodyBytes;
        expect(bytes, hasLength(message.payload['size'] as int));
        final view = ByteData.sublistView(bytes);
        expect(String.fromCharCodes(bytes.take(4)), 'RIFF');
        final rate = view.getUint32(28, Endian.little);
        expect((bytes.length - 44) * 1000 / rate, message.payload['duration_ms']);

        // Soft at its ends, and never loud.
        final samples = bytes.sublist(44);
        expect(samples.first, 128);
        final widest = samples.map((s) => (s - 128).abs()).reduce(max);
        expect(widest, inInclusiveRange(16, 48));
      }
    }
    expect(voices, 3);
    server.dispose();
  });

  test('after dispose no timer is left', () async {
    final timers = <Timer>[];
    final server = await runZoned(
      () async {
        final server = demoServer();
        await signedIn(server);
        final socket = await Socket.open(server);
        // An answer on its way, and Мадина still to write.
        await socket.say('ocha', demoId(0x7008), 'салом');
        server.dispose();
        return server;
      },
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, run) {
          final timer = parent.createTimer(zone, duration, run);
          // Those the server made: the test's own waiting is seconds long.
          if (duration < const Duration(seconds: 5)) timers.add(timer);
          return timer;
        },
      ),
    );
    expect(timers, isNotEmpty);
    expect(timers.where((t) => t.isActive), isEmpty);
    server.dispose();
  });

  test('messages of the world are read by the app model', () async {
    final server = demoServer(pace: const Duration(microseconds: 100));
    final api = await signedIn(server);
    for (final chat in await api.listChats()) {
      final page = await api.history(chat.id);
      expect(page.messages, isA<List<Message>>());
      expect([for (final m in page.messages) m.seq],
          [for (var i = 0; i < page.messages.length; i++) page.messages.first.seq! + i]);
      expect(chat.lastSeq, page.messages.last.seq);
    }
    server.dispose();
  });
}
