// A server for the tests: an http.Client and a Wire that answer from memory.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/network.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/wire.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const me = 'me';
const them = 'them';

typedef Json = Map<String, dynamic>;

/// A folder of its own for the databases of one test file. The database runs in
/// the same isolate, so that a test's own clock moves everything.
void useTestDatabases() {
  late Directory folder;
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    folder = await Directory.systemTemp.createTemp('sakina_data_test');
    await databaseFactory.setDatabasesPath(folder.path);
  });
  tearDownAll(() => folder.delete(recursive: true));
}

final _running = <TestPhone>[];

/// A test with phones in it, which are switched off before it ends.
void dataTest(String description, Future<void> Function(WidgetTester tester) body) {
  testWidgets(description, (tester) async {
    try {
      await body(tester);
    } finally {
      for (final phone in _running) {
        await phone.stop();
      }
      _running.clear();
    }
  });
}

int _names = 0;

/// A name no other test has used.
String newDatabase() => 'test_${_names++}.db';

Json user(String id, {String? name, String? username, String? avatarKey}) => {
      'id': id,
      'display_name': name ?? 'Name of $id',
      'username': username,
      'avatar_key': avatarKey,
      'kind': 'human',
    };

Json message(
  int seq, {
  String chat = 'c1',
  String from = them,
  String? clientId,
  String? text,
  int? changeSeq,
  bool deleted = false,
  bool edited = false,
}) =>
    {
      'id': 'id-$chat-$seq',
      'client_id': clientId ?? 'k-$chat-$seq',
      'chat_id': chat,
      'sender_id': from,
      'seq': seq,
      'payload': {'type': 'text', 'text': text ?? 'text $seq'},
      'created_at': 1754553600000 + seq * 1000,
      'edited_at': edited ? 1754563600000 : null,
      'deleted_at': deleted ? 1754563600000 : null,
      if (changeSeq != null) 'change_seq': changeSeq,
    };

Json chat(
  String id, {
  String kind = 'direct',
  String? title,
  int lastSeq = 0,
  int read = 0,
  int? unread,
  int? othersRead,
  int changeSeq = 0,
  int hideSeq = 0,
  bool muted = false,
  bool pinned = false,
  bool archived = false,
  Json? last,
  List<Json>? members,
}) =>
    {
      'id': id,
      'kind': kind,
      'title': title,
      'avatar_key': null,
      'last_seq': lastSeq,
      'read_up_to_seq': read,
      'members': members ?? [user(me), user(them)],
      'member_count': 2,
      'role': 'member',
      'can_post': true,
      'username': null,
      'description': null,
      'last_message': last,
      'unread': unread ?? 0,
      'others_read_up_to_seq': othersRead,
      'change_seq': changeSeq,
      'hide_seq': hideSeq,
      'muted': muted,
      'pinned': pinned,
      'archived': archived,
    };

http.Response answer(Object? body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

http.Response refusal(int status, String code, [Json more = const {}]) =>
    answer({'error': {'code': code, 'message': 'the words of the server', ...more}}, status);

class FakeWire implements Wire {
  FakeWire(this._server);

  final FakeServer _server;
  final _frames = StreamController<String>();
  bool closed = false;

  @override
  Stream<String> get frames => _frames.stream;

  @override
  int? get closeCode => null;

  @override
  void send(String text) => _server._hear(this, jsonDecode(text) as Json);

  /// Something for the phone.
  void say(String kind, Json data) {
    if (!closed) _frames.add(jsonEncode({'t': kind, 'd': data}));
  }

  /// The connection ends, whoever ends it.
  void drop() {
    if (closed) return;
    closed = true;
    unawaited(_frames.close());
  }

  @override
  Future<void> close() async => drop();
}

class FakeServer {
  /// What `ready` and `GET /v1/chats` list.
  List<Json> chats = [];

  /// Every request and every frame, in the order they came.
  final requests = <http.Request>[];
  final heard = <Json>[];
  final wires = <FakeWire>[];

  /// How often a phone tried to open a connection.
  int knocks = 0;

  /// No connection can be opened, and no request made.
  bool unreachable = false;

  /// Connections are neither opened nor refused, and requests not answered.
  bool silent = false;

  /// Answers instead of the server. Null leaves it to the server.
  FutureOr<http.Response?> Function(http.Request request)? onRequest;

  /// Hears a frame instead of the server. False leaves it to the server.
  bool Function(FakeWire wire, String kind, Json data)? onFrame;

  /// The history of each chat, oldest first.
  final history = <String, List<Json>>{};

  late final http.Client client = MockClient((request) async {
    requests.add(request);
    if (unreachable) throw const SocketException('no route');
    if (silent) return Completer<http.Response>().future;
    final own = await onRequest?.call(request);
    if (own != null) return own;

    final path = request.url.path;
    if (path == '/v1/chats') return answer({'chats': chats});
    if (path == '/v1/me') {
      return answer({'user': user(me), 'devices': <Json>[], 'identities': <Json>[]});
    }
    final asked = RegExp(r'^/v1/chats/([^/]+)/messages$').firstMatch(path);
    if (asked != null && request.method == 'GET') {
      final before = int.tryParse(request.url.queryParameters['before_seq'] ?? '');
      final after = int.tryParse(request.url.queryParameters['after_seq'] ?? '');
      final limit = int.parse(request.url.queryParameters['limit'] ?? '50');
      if (after != null) {
        final all = [
          for (final m in history[asked[1]] ?? const <Json>[])
            if ((m['seq'] as int) > after) m,
        ];
        return answer({
          'chat_id': asked[1],
          'messages': all.take(limit).toList(),
          'has_more': all.length > limit,
        });
      }
      final all = [
        for (final m in history[asked[1]] ?? const <Json>[])
          if (before == null || (m['seq'] as int) < before) m,
      ];
      final page = all.length > limit ? all.sublist(all.length - limit) : all;
      return answer({
        'chat_id': asked[1],
        'messages': page,
        'has_more': all.length > limit,
      });
    }
    return http.Response('', 204);
  });

  Future<Wire> open(Uri address) async {
    knocks += 1;
    if (unreachable) throw const SocketException('no route');
    if (silent) return Completer<Wire>().future;
    final wire = FakeWire(this);
    wires.add(wire);
    return wire;
  }

  FakeWire get wire => wires.last;

  void _hear(FakeWire wire, Json frame) {
    heard.add(frame);
    final kind = frame['t'] as String;
    final data = Json.from(frame['d'] as Map);
    if (onFrame?.call(wire, kind, data) ?? false) return;
    switch (kind) {
      case 'hello':
        wire.say('ready', {
          'user': user(me),
          'server_time': 1754553600000,
          'chats': chats,
        });
      case 'ping':
        wire.say('pong', {});
      case 'sync':
        for (final cursor in data['cursors'] as List) {
          final asked = Json.from(cursor as Map);
          wire.say('sync', {
            'chat_id': asked['chat_id'],
            'messages': [
              for (final m in history[asked['chat_id']] ?? const <Json>[])
                if ((m['seq'] as int) > (asked['last_seq'] as int)) m,
            ],
            'has_more': false,
            'changes': <Json>[],
            'change_seq': asked['change_seq'],
            'hide_seq': asked['hide_seq'],
            'more_changes': false,
          });
        }
      case 'send':
        final all = history[data['chat_id']] ??= [];
        final seq = _nextSeq(data['chat_id'] as String);
        all.add(message(
          seq,
          chat: data['chat_id'] as String,
          from: me,
          clientId: data['client_id'] as String,
          text: (data['payload'] as Map)['text'] as String?,
        ));
        wire.say('sent', {
          'client_id': data['client_id'],
          'chat_id': data['chat_id'],
          'id': 'id-${data['chat_id']}-$seq',
          'seq': seq,
          'created_at': 1754553600000 + seq * 1000,
        });
    }
  }

  int _nextSeq(String chatId) {
    final all = history[chatId]!;
    if (all.isNotEmpty) return (all.last['seq'] as int) + 1;
    for (final chat in chats) {
      if (chat['id'] == chatId) return (chat['last_seq'] as int) + 1;
    }
    return 1;
  }

  /// The frames of one kind that the phone sent, without their envelope.
  List<Json> frames(String kind) => [
        for (final frame in heard)
          if (frame['t'] == kind) Json.from(frame['d'] as Map),
      ];

  List<http.Request> asked(String method, String path) => [
        for (final request in requests)
          if (request.method == method && request.url.path == path) request,
      ];
}

class _Longest implements Random {
  @override
  int nextInt(int max) => max - 1;
  @override
  double nextDouble() => 1;
  @override
  bool nextBool() => true;
}

/// The data half of a signed-in phone, connected to a [FakeServer].
class TestPhone {
  TestPhone._(this.server, this.store, this.api, this.socket, this.repository);

  static Future<TestPhone> start(
    WidgetTester tester,
    FakeServer server, {
    String? database,
    String self = me,
    bool connect = true,
    PhoneNetwork? network,
    Arrival? arrival,
    Future<void> Function(LocalStore store)? before,
  }) async {
    final store = (await tester.runAsync(
      () => LocalStore.open(name: database ?? newDatabase()),
    ))!;
    await before?.call(store);
    final api = ApiClient(baseUrl: 'https://test', client: server.client)
      ..accessToken = 'access'
      ..refreshToken = 'refresh';
    // The random part of a wait is always the whole of it.
    final chance = _Longest();
    final socket = SocketClient(wsUrl: 'wss://test/ws', open: server.open, chance: chance);
    final repository = ChatRepository(
      api: api,
      store: store,
      socket: socket,
      selfId: self,
      network: network,
      arrival: arrival,
      chance: chance,
    );
    final phone = TestPhone._(server, store, api, socket, repository);
    _running.add(phone);
    await repository.bootstrap();
    if (connect) {
      await socket.connect(token: 'access', deviceId: 'device');
      await settle(tester);
    }
    return phone;
  }

  final FakeServer server;
  final LocalStore store;
  final ApiClient api;
  final SocketClient socket;
  final ChatRepository repository;
  bool _stopped = false;

  Future<void> stop() async {
    if (_stopped) return;
    _stopped = true;
    repository.dispose();
    await socket.dispose();
  }

  ChatSummary chat(String id) => repository.chats.singleWhere((c) => c.id == id);
  Message sent(String chatId) =>
      repository.messagesFor(chatId).lastWhere((m) => m.senderId == repository.selfId);

  /// The numbers of what is drawn in a chat.
  List<int?> seqs(String chatId) => [
        for (final m in repository.messagesFor(chatId))
          if (!m.deleted) m.seq,
      ];
}

/// Lets everything that is under way happen, then moves the clock by [time] and
/// lets what comes of that happen too.
Future<void> settle(WidgetTester tester, [Duration time = Duration.zero]) async {
  for (var i = 0; i < 6; i++) {
    await tester.pump();
  }
  if (time > Duration.zero) {
    await tester.pump(time);
    for (var i = 0; i < 6; i++) {
      await tester.pump();
    }
  }
}

List<int> range(int from, int to) => [for (var i = from; i <= to; i++) i];
