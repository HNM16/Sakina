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
import 'package:sakina/src/socket_client.dart';

import 'support.dart';

/// The server of the app and the storage beside it.
class _Net extends http.BaseClient {
  _Net(this.server);

  final FakeServer server;

  /// What the storage says to a file. Null keeps it waiting.
  FutureOr<int> Function(http.BaseRequest request) storage = (_) => 200;
  final stored = <List<int>>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.host != 'storage') return server.client.send(request);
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
    final server = FakeServer()..chats = [chat('c1', lastSeq: 1, last: message(1))];
    server.onRequest = (request) => request.url.path != '/v1/media/upload'
        ? null
        : answer({
            'key': 'chat/c1/image/${server.asked('POST', '/v1/media/upload').length}.jpg',
            'url': 'https://storage/put',
            'method': 'PUT',
            'headers': <String, String>{},
            'kind': 'image',
            'max_size': 1 << 20,
          });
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

  Future<void> stop() async {
    repository.dispose();
    await socket.dispose();
  }

  Future<PickedMedia> pick([List<int> bytes = const [1, 2, 3]]) async {
    final file = File(p.join(folder.path, 'picked', 'акс.jpg'));
    await file.writeAsBytes(bytes);
    return PickedMedia(
        file: file, name: 'акс.jpg', mime: 'image/jpeg', size: bytes.length);
  }

  Message? get last => repository
      .messagesFor('c1')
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
    expect(await phone.store.countRows(),
        {'chats': 0, 'messages': 0, 'people': 0, 'facts': 0});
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
