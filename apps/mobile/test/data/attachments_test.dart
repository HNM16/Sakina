// A file that is sent: it is a message from the moment it was chosen, it waits
// with its message, and goes out under the account that wrote it.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/settings.dart' show LoadSort;
import 'package:sakina/src/socket_client.dart';

import 'support.dart';

/// The server of the app and the storage beside it.
class _Net extends http.BaseClient {
  _Net(this.server);

  final FakeServer server;

  /// What the storage says to a file. Null keeps it waiting.
  FutureOr<int> Function(http.BaseRequest request) storage = (_) => 200;
  final stored = <List<int>>[];

  /// What the storage gives, by the end of its address.
  final files = <String, List<int>>{};
  final fetched = <String>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.host != 'storage') return server.client.send(request);
    if (request.method == 'GET') {
      final key = request.url.queryParameters['key']!;
      fetched.add(key);
      final bytes = files[key];
      return http.StreamedResponse(
          bytes == null ? const Stream.empty() : Stream.value(bytes), bytes == null ? 404 : 200);
    }
    final trigger = request is http.Abortable ? request.abortTrigger : null;
    final status = await Future.any<int>([
      Future.sync(() => storage(request)),
      if (trigger != null) trigger.then((_) => throw http.RequestAbortedException()),
    ]);
    final bytes = await request.finalize().toBytes();
    if (status < 300) stored.add(bytes);
    return http.StreamedResponse(const Stream.empty(), status);
  }
}

class _Phone {
  _Phone._(this.server, this.net, this.folder, this.store);

  static Future<_Phone> start({String self = me, bool connect = true}) async {
    final server = FakeServer()
      ..chats = [
        chat('c1', lastSeq: 1, last: message(1)),
        chat('c2', lastSeq: 1, last: message(1, chat: 'c2'), members: [user(me), user('other')]),
      ];
    server.onRequest = (request) {
      if (request.url.path == '/v1/media/url') {
        final key = request.url.queryParameters['key']!;
        return answer({'url': '${Uri.https('storage', '/get', {'key': key})}'});
      }
      if (request.url.path != '/v1/media/upload') return null;
      final asked = jsonDecode(request.body) as Json;
      final kind = MediaService.kindFor(asked['mime'] as String);
      return answer({
        'key': 'chat/${asked['chat_id']}/$kind/'
            '${server.asked('POST', '/v1/media/upload').length}.${kind == 'image' ? 'jpg' : 'm4a'}',
        'url': 'https://storage/put',
        'method': 'PUT',
        'headers': <String, String>{},
        'kind': kind,
        'max_size': 1 << 20,
      });
    };
    final folder = await Directory.systemTemp.createTemp('sakina_out_');
    for (final name in ['cache', 'own', 'picked']) {
      await Directory(p.join(folder.path, name)).create();
    }
    final phone = _Phone._(
      server,
      _Net(server),
      folder,
      await LocalStore.open(name: newDatabase()),
    );
    addTearDown(() async {
      await phone.stop();
      await folder.delete(recursive: true);
    });
    await phone.store.claim(self);
    await phone.begin(self: self, connect: connect);
    return phone;
  }

  final FakeServer server;
  final _Net net;
  final Directory folder;
  final LocalStore store;
  late MediaService media;
  late ChatRepository repository;
  late SocketClient socket;

  Future<void> begin({String self = me, bool connect = true}) async {
    _stopped = false;
    final api = ApiClient(baseUrl: 'https://test', client: net)..accessToken = 'access';
    media = MediaService(
      api,
      cacheFolder: () async => Directory(p.join(folder.path, 'cache')),
      ownFolder: () async => Directory(p.join(folder.path, 'own')),
    );
    socket = SocketClient(wsUrl: 'wss://test/ws', open: server.open);
    repository = ChatRepository(
        api: api, store: store, socket: socket, selfId: self, media: media);
    await repository.bootstrap();
    if (connect) await socket.connect(token: 'access', deviceId: 'device');
    await until(() => repository.chats.isNotEmpty || !connect);
    await repository.openChat('c1');
  }

  bool _stopped = false;

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    repository.dispose();
    await socket.dispose();
  }

  Future<PickedMedia> pick([List<int> bytes = const [1, 2, 3]]) async {
    final file = File(p.join(folder.path, 'picked', 'акс.jpg'));
    await file.writeAsBytes(bytes);
    return PickedMedia(
        file: file, name: 'акс.jpg', mime: 'image/jpeg', size: bytes.length);
  }

  Message? get last => lastIn('c1');
  Message? lastIn(String chatId) => repository
      .messagesFor(chatId)
      .where((m) => m.senderId == repository.selfId)
      .lastOrNull;

  List<String> get waiting => [
        for (final entry in Directory(p.join(folder.path, 'own')).listSync(recursive: true))
          if (entry is File) p.basename(entry.path),
      ];

  List<Json> get sends => server.frames('send');
}

Future<void> until(bool Function() done) async {
  for (var i = 0; i < 400; i += 1) {
    if (done()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  fail('it did not come to that');
}

/// Long enough for what must not happen.
Future<void> pass() => Future<void>.delayed(const Duration(milliseconds: 120));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTestDatabases();

  test('is on screen at once with its words and its answer, and goes out', () async {
    final phone = await _Phone.start();
    final taken = Completer<int>();
    phone.net.storage = (_) => taken.future;

    await phone.repository
        .sendAttachment('c1', await phone.pick(), caption: 'дар хона', replyToSeq: 1);
    final waits = phone.last!;
    expect(waits.state, MessageState.pending);
    expect((waits.mediaKind, waits.caption, waits.replyToSeq), ('image', 'дар хона', 1));
    expect(waits.mediaKey, isNull);
    expect(await (await phone.media.waiting(waits.here!))!.readAsBytes(), [1, 2, 3]);
    expect(await phone.repository.unsentCount(), 1);
    await pass();
    expect(phone.sends, isEmpty);

    // Words do not wait for a file.
    await phone.repository.sendPayload('c1', {'type': 'text', 'text': 'салом'});
    await until(() => phone.sends.length == 1);
    expect(phone.sends.single['payload'], {'type': 'text', 'text': 'салом'});

    taken.complete(200);
    await until(() => phone.sends.length == 2);
    expect(phone.net.stored, [
      [1, 2, 3]
    ]);
    expect(phone.sends.last['client_id'], waits.clientId);
    expect(phone.sends.last['payload'], {
      'type': 'media',
      'kind': 'image',
      'key': 'chat/c1/image/1.jpg',
      'mime': 'image/jpeg',
      'size': 3,
      'name': 'акс.jpg',
      'caption': 'дар хона',
      'reply_to_seq': 1,
    });
    await until(() => phone.repository
        .messagesFor('c1')
        .where((m) => m.clientId == waits.clientId)
        .every((m) => m.state == MessageState.sent));
    // It is kept as if it had been downloaded.
    expect(phone.waiting, isEmpty);
    expect(await phone.media.known('chat/c1/image/1.jpg')!.readAsBytes(), [1, 2, 3]);
  });

  for (final (name, answerOnce) in <(String, int Function())>[
    ('the connection is lost on the way', () => throw const SocketException('gone')),
    ('the storage is in trouble', () => 503),
  ]) {
    test('waits when $name, and goes with the next connection', () async {
      final phone = await _Phone.start();
      var tries = 0;
      phone.net.storage = (_) => (tries += 1) == 1 ? answerOnce() : 200;

      await phone.repository.sendAttachment('c1', await phone.pick());
      await until(() => tries == 1);
      await pass();
      expect(phone.last!.state, MessageState.pending);
      expect(phone.waiting, hasLength(1));
      expect(phone.sends, isEmpty);

      phone.server.wire.drop();
      phone.socket.reopen();
      await until(() => phone.sends.length == 1);
      expect(phone.net.stored, hasLength(1));
    });
  }

  test('chosen without a connection it goes out after the app was started again', () async {
    final phone = await _Phone.start(connect: false);
    await phone.repository.sendAttachment('c1', await phone.pick());
    expect(phone.server.asked('POST', '/v1/media/upload'), isEmpty);
    await phone.stop();

    await phone.begin();
    await until(() => phone.sends.length == 1);
    expect(phone.net.stored, [
      [1, 2, 3]
    ]);
  });

  test('one that is refused says why, and can be sent again or taken away', () async {
    final phone = await _Phone.start();
    final ticket = phone.server.onRequest!;
    phone.server.onRequest = (request) => request.url.path == '/v1/media/upload'
        ? refusal(413, 'payload_too_large')
        : null;
    await phone.repository.sendAttachment('c1', await phone.pick());
    await until(() => phone.last!.state == MessageState.failed);
    final id = phone.last!.clientId;
    expect(phone.repository.refusalOf(id)!.code, 'payload_too_large');
    expect(phone.waiting, hasLength(1));

    phone.server.onRequest = ticket;
    await phone.repository.retrySend('c1', id);
    expect(phone.repository.refusalOf(id), isNull);
    await until(() => phone.sends.length == 1);

    phone.server.onRequest = (request) => request.url.path == '/v1/media/upload'
        ? refusal(413, 'payload_too_large')
        : null;
    await phone.repository.sendAttachment('c1', await phone.pick());
    await until(() => phone.last!.state == MessageState.failed);
    await phone.repository.discard('c1', phone.last!.clientId);
    expect(phone.waiting, isEmpty);
    expect(await phone.repository.unsentCount(), 0);
  });

  test('one that cannot go now does not hold up the next', () async {
    final phone = await _Phone.start();
    var tries = 0;
    phone.net.storage = (_) => (tries += 1) == 1 ? throw StateError('odd') : 200;
    await phone.repository.sendAttachment('c1', await phone.pick([1]));
    await phone.repository.sendAttachment('c1', await phone.pick([2]));
    await until(() => phone.sends.length == 1);
    expect(phone.net.stored, [
      [2]
    ]);
    phone.server.wire.drop();
    phone.socket.reopen();
    await until(() => phone.sends.length == 2);
    expect(phone.net.stored.last, [1]);
  });

  test('taken back while it is on its way, it does not go', () async {
    final phone = await _Phone.start();
    var begun = false;
    phone.net.storage = (_) {
      begun = true;
      return Completer<int>().future;
    };
    await phone.repository.sendAttachment('c1', await phone.pick());
    await until(() => begun);
    await phone.repository.discard('c1', phone.last!.clientId);
    phone.net.storage = (_) => 200;
    await pass();
    expect(phone.sends, isEmpty);
    expect(phone.waiting, isEmpty);

    // The next one is not kept waiting by it.
    await phone.repository.sendAttachment('c1', await phone.pick());
    await until(() => phone.sends.length == 1);
  });

  test('two files go in turn, words between them do not wait, and it is known how far one is',
      () async {
    final phone = await _Phone.start();
    final storage = <Completer<int>>[];
    phone.net.storage = (_) => (storage..add(Completer())).last.future;
    final first = await phone.repository.sendAttachment('c1', await phone.pick([1]));
    final second = await phone.repository.sendAttachment('c1', await phone.pick([2]));
    final heard = <double?>[];
    final progress = phone.repository.progressOf(first);
    progress.addListener(() => heard.add(progress.value));
    expect(phone.repository.progressOf(second).value, isNull);
    await until(() => storage.length == 1);
    await phone.repository.sendText('c1', 'дар байни онҳо');
    await until(() => phone.sends.length == 1);
    await pass();
    expect(storage, hasLength(1), reason: 'the second waits for the first');
    expect(progress.value, 0);
    expect(phone.repository.progressOf(second).value, isNull);

    storage[0].complete(200);
    await until(() => storage.length == 2);
    expect(heard, [1, null]);
    expect(phone.repository.progressOf(second).value, 0);
    storage[1].complete(200);
    await until(() => phone.sends.length == 3);
    expect(phone.net.stored, [
      [1],
      [2]
    ]);
    expect([for (final sent in phone.sends) sent['client_id']], [isNot(first), first, second]);
  });

  test('the shape of a photo and the length of a video go along', () async {
    final phone = await _Phone.start();
    var photo = await phone.pick();
    await phone.repository.sendAttachment(
      'c1',
      PickedMedia(
          file: photo.file, name: 'акс.jpg', mime: 'image/jpeg', size: 3, width: 1200, height: 900),
    );
    photo = await phone.pick();
    await phone.repository.sendAttachment(
      'c1',
      PickedMedia(
        file: photo.file,
        name: 'тӯй.mp4',
        mime: 'video/mp4',
        size: 3,
        width: 640,
        height: 360,
        durationMs: 5200,
      ),
    );
    photo = await phone.pick();
    await phone.repository.sendAttachment(
      'c1',
      PickedMedia(file: photo.file, name: 'а.pdf', mime: 'application/pdf', size: 3, width: 1, height: 1),
    );
    await until(() => phone.sends.length == 3);
    final payloads = [for (final sent in phone.sends) sent['payload'] as Json];
    expect([for (final p in payloads) p['kind']], ['image', 'video', 'file']);
    expect([for (final p in payloads) (p['width'], p['height'], p['duration_ms'])],
        [(1200, 900, null), (640, 360, 5200), (null, null, null)]);
    expect(payloads.expand((p) => p.keys), isNot(contains(Message.hereField)));
  });

  test('a voice goes up as a sound file and says how long and how loud it is', () async {
    final phone = await _Phone.start();
    final recording = File(p.join(phone.folder.path, 'picked', 'rec.m4a'));
    await recording.writeAsBytes([7, 7, 7, 7]);
    await phone.repository.saveDraft('c1', 'баъдтар', replyToSeq: 1);
    await phone.repository.sendVoice(
      'c1',
      file: recording,
      durationMs: 3400,
      loudness: [for (var i = 0; i < 640; i++) i == 5 ? 90 : i % 10],
      replyToSeq: 1,
    );
    expect(phone.last!.isVoice, isTrue);
    expect(phone.last!.waveform, hasLength(64));
    // What was typed beside it stays, and answers nothing any more.
    expect(phone.repository.draftOf('c1')!.text, 'баъдтар');
    expect(phone.repository.draftOf('c1')!.replyToSeq, isNull);

    await until(() => phone.sends.length == 1);
    expect(jsonDecode(phone.server.asked('POST', '/v1/media/upload').single.body),
        containsPair('mime', 'audio/mp4'));
    expect(phone.sends.single['payload'], {
      'type': 'voice',
      'key': 'chat/c1/file/1.m4a',
      'duration_ms': 3400,
      'waveform': [31, for (var i = 1; i < 64; i++) 9],
      'size': 4,
      'reply_to_seq': 1,
    });
    // Heard again it comes from this phone.
    await until(() => phone.waiting.isEmpty);
    final file = await phone.media.load('chat/c1/file/1.m4a', sort: LoadSort.voice);
    expect(await file.readAsBytes(), [7, 7, 7, 7]);
    expect(phone.net.fetched, isEmpty);
    expect(await phone.media.onPhone(), containsPair(LoadSort.voice, 4));
  });

  test('loudness is gathered into 64 numbers or fewer, each the loudest of its part', () {
    List<int> gathered(List<int> all) => ChatRepository.gatherLoudness(all, 64);
    expect(gathered([1, 2, 3]), [1, 2, 3]);
    expect(gathered([-4, 200]), [0, 31]);
    expect(gathered([for (var i = 0; i < 6400; i++) i == 100 ? 20 : 1]),
        [for (var i = 0; i < 64; i++) i == 1 ? 20 : 1]);
  });

  group('Sent on', () {
    Json media(int seq, String key, {String? caption}) => {
          ...message(seq),
          'payload': {
            'type': 'media',
            'kind': 'image',
            'key': key,
            'mime': 'image/jpeg',
            'size': 2,
            'name': 'акс.jpg',
            'width': 4,
            'height': 3,
            if (caption != null) 'caption': caption,
            'reply_to_seq': 1,
          },
        };

    Future<_Phone> withFour() async {
      final phone = await _Phone.start();
      final server = phone.server;
      server.history['c1'] = [
        message(1),
        {
          ...message(2, text: 'хабар'),
          'payload': {'type': 'text', 'text': 'хабар', 'reply_to_seq': 1},
        },
        media(3, 'chat/c1/image/here.jpg', caption: 'мо'),
        media(4, 'chat/c1/image/there.jpg'),
        message(5, deleted: true),
      ];
      for (final said in server.history['c1']!.skip(1)) {
        server.wire.say('message', said);
      }
      await until(() => phone.repository.messagesFor('c1').length == 5);
      phone.net.files['chat/c1/image/here.jpg'] = [1, 1];
      await phone.media.load('chat/c1/image/here.jpg', sort: LoadSort.photos);
      phone.net.fetched.clear();
      await phone.repository.openChat('c2');
      return phone;
    }

    test('words anew, a file from the phone or fetched first, each a message of its own', () async {
      final phone = await withFour();
      phone.net.files['chat/c1/image/there.jpg'] = [2, 2];
      final all = phone.repository.messagesFor('c1').skip(1).toList().reversed.toList();
      await phone.repository.forward(all, ['c2', 'c1']);
      await until(() => phone.sends.length == 6);

      expect(phone.net.fetched, ['chat/c1/image/there.jpg']);
      expect(phone.net.stored, [
        [1, 1],
        [2, 2],
        [1, 1],
        [2, 2]
      ]);
      final sent = [
        for (final frame in phone.sends) (frame['chat_id'] as String, frame['payload'] as Json),
      ];
      expect([for (final (chatId, payload) in sent) if (payload['type'] == 'text') (chatId, payload)
          .toString()], [
        ('c2', {'type': 'text', 'text': 'хабар'}).toString(),
        ('c1', {'type': 'text', 'text': 'хабар'}).toString(),
      ]);
      final photos = [for (final (_, payload) in sent) if (payload['type'] == 'media') payload];
      expect([for (final payload in photos) payload['key']], [
        'chat/c2/image/1.jpg',
        'chat/c2/image/2.jpg',
        'chat/c1/image/3.jpg',
        'chat/c1/image/4.jpg',
      ]);
      // Nothing says where it came from, and nothing is an answer any more.
      expect(photos.first, {
        'type': 'media',
        'kind': 'image',
        'key': 'chat/c2/image/1.jpg',
        'mime': 'image/jpeg',
        'size': 2,
        'name': 'акс.jpg',
        'width': 4,
        'height': 3,
        'caption': 'мо',
      });
      // The photo it was taken from is still here.
      expect(await phone.media.known('chat/c1/image/here.jpg')!.readAsBytes(), [1, 1]);
      await until(() => phone.waiting.isEmpty);
    });

    test('one whose file is not to be had fails alone, and can be tried again', () async {
      final phone = await withFour();
      await phone.repository.forward(phone.repository.messagesFor('c1').skip(1).toList(), ['c2']);
      await until(() => phone.sends.length == 2);
      await until(() => phone.lastIn('c2')!.state == MessageState.failed);
      final failed = phone.lastIn('c2')!;
      expect(phone.repository.refusalOf(failed.clientId)!.code, 'download_failed');
      expect(await phone.repository.unsentCount(), 1);

      phone.net.files['chat/c1/image/there.jpg'] = [2, 2];
      await phone.repository.retrySend('c2', failed.clientId);
      await until(() => phone.sends.length == 3);
      expect(phone.sends.last['client_id'], failed.clientId);
      expect(phone.net.stored.last, [2, 2]);
    });

    test('taken back while its file is fetched, nothing of it stays', () async {
      final phone = await withFour();
      await phone.repository.forward([phone.repository.messagesFor('c1')[3]], ['c2']);
      final id = phone.lastIn('c2')!.clientId;
      await phone.repository.discard('c2', id);
      phone.net.files['chat/c1/image/there.jpg'] = [2, 2];
      await pass();
      expect(phone.sends, isEmpty);
      expect(phone.waiting, isEmpty);
      expect(await phone.repository.unsentCount(), 0);
    });
  });

  test('nothing is written for an account that is signed out', () async {
    final phone = await _Phone.start();
    final taken = Completer<int>();
    phone.net.storage = (_) => taken.future;
    await phone.repository.sendAttachment('c1', await phone.pick());
    await until(() => phone.server.asked('POST', '/v1/media/upload').isNotEmpty);
    expect(await phone.repository.unsentCount(), 1);

    final gone = phone.repository;
    await phone.stop();
    await phone.store.clear();
    await phone.media.letGoOfOthers();
    taken.complete(200);
    await pass();
    await gone.sendPayload('c1', {'type': 'text', 'text': 'дер'});
    await gone.sendAttachment('c1', await phone.pick());
    expect((await phone.store.countRows()).values, everyElement(0));
    expect(phone.waiting, isEmpty);

    await phone.store.claim('somebody');
    await phone.begin(self: 'somebody');
    await pass();
    expect(phone.sends, isEmpty);
  });

  test('what waited goes with its message once nobody is signed in', () async {
    final phone = await _Phone.start(connect: false);
    await phone.repository.sendAttachment('c1', await phone.pick());
    expect(phone.waiting, hasLength(1));
    // The server ended the sign-in: what was not sent is kept with its file.
    await phone.store.keepOnlyUnsent();
    await phone.media.clearCache();
    expect(phone.waiting, hasLength(1));

    // The same person comes back in the same run of the app, then somebody else.
    await phone.store.claim(me);
    await phone.media.letGoOfOthers(await phone.store.filesWaiting());
    expect(phone.waiting, hasLength(1));
    await phone.store.claim('somebody');
    await phone.media.letGoOfOthers(await phone.store.filesWaiting());
    expect(phone.waiting, isEmpty);
  });

  test('what waits belongs to whoever wrote it', () async {
    final phone = await _Phone.start(connect: false);
    await phone.repository.sendAttachment('c1', await phone.pick());
    await phone.repository.sendPayload('c1', {'type': 'text', 'text': 'салом'});
    await phone.stop();
    // The same rows in a database that names nobody.
    final rows = await phone.store.pendingMessages();
    await phone.store.clear();
    for (final row in rows) {
      await phone.store.putOutgoing(row);
    }

    await phone.store.claim('somebody');
    await phone.begin(self: 'somebody');
    await pass();
    expect(phone.sends, isEmpty);
    expect(await phone.repository.unsentCount(), 0);
    expect(phone.waiting, isEmpty);
  });

  test('the chats with something unsent, the first one written in first', () async {
    final phone = await _Phone.start();
    phone.server
      ..chats = [chat('c1'), chat('c2')]
      ..onFrame = (wire, kind, data) => kind == 'send';
    phone.server.wire.drop();
    phone.socket.reopen();
    await until(() => phone.repository.chats.length == 2);
    await phone.repository.sendPayload('c2', {'type': 'text', 'text': 'як'});
    await phone.repository.sendPayload('c1', {'type': 'text', 'text': 'ду'});
    await phone.repository.sendPayload('c2', {'type': 'text', 'text': 'се'});
    expect([for (final chat in await phone.repository.chatsWithUnsent()) chat.id],
        ['c2', 'c1']);
  });

  test('the name of the file on this phone is never sent', () async {
    final phone = await _Phone.start();
    await phone.repository.sendAttachment('c1', await phone.pick());
    await until(() => phone.sends.length == 1);
    final said = [
      for (final request in phone.server.requests) request.body,
      jsonEncode(phone.server.heard),
    ].join();
    expect(said, isNot(contains(Message.hereField)));
    expect(said, isNot(contains(phone.folder.path)));
  });
}
