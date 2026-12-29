/// Sakina's server, in memory, on the phone.
///
/// It stands exactly where the network is: an [http.Client] for the API and for
/// files, and a [Wire] for the socket. The session, the store, the repository
/// and every screen above it are the real ones. It answers in the shapes of
/// docs/PROTOCOL.md, waits as a slow network does, and the people in it write
/// back.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;

import '../wire.dart';
import 'demo_pictures.dart';
import 'demo_state.dart';
import 'demo_world.dart';

export 'demo_state.dart' show DemoMemory, DemoMemoryInPlace;

/// The code that signs anybody in.
const demoCode = '111111';

/// The address, or rather the beginning of any, that signs in somebody who has
/// no account yet, and the invitation the server then asks for.
const demoNewcomer = 'new@';
const demoInvitation = 'TEST2345';

/// The host that every address of the demo is under. It never resolves.
const demoHost = 'demo.invalid';

/// What a message that was deleted says to an app that does not know of
/// deletion.
const _deletedText = 'Сообщение удалено';

class _Refusal implements Exception {
  const _Refusal(this.status, this.code, this.message, [this.extra = const {}]);
  final int status;
  final String code;
  final String message;
  final Map<String, Object?> extra;
}

const _forbidden = _Refusal(403, 'forbidden', 'not a member of this chat');
const _notFound = _Refusal(404, 'not_found', 'not found');

_Refusal _bad(String message) => _Refusal(400, 'bad_request', message);

/// Something that happens by itself a while from now.
class _Later {
  _Later(this.delay, this.act);
  final Duration delay;
  final void Function() act;
  Timer? timer;
}

typedef _Answer = ({int status, Object? body});

_Answer _ok(Object? body, [int status = 200]) => (status: status, body: body);
const _Answer _done = (status: 204, body: null);

class DemoServer {
  /// [now] is the clock and [pace] is how long one second of the demo takes, so
  /// that tests run without waiting. [memory] keeps what happened for the next
  /// start.
  DemoServer({
    DateTime Function()? now,
    Duration pace = const Duration(seconds: 1),
    DemoMemory? memory,
  })  : now = now ?? DateTime.now,
        _pace = pace,
        _memory = memory ?? DemoMemoryInPlace() {
    _files = demoWorld(this.now()).files;
  }

  final DateTime Function() now;
  final Duration _pace;
  final DemoMemory _memory;

  /// Runs once after a sign-in, before the phone is told that it is connected.
  Future<void> Function()? onFirstConnect;

  late final Map<String, DemoFile> _files;
  DemoState? _loaded;
  Future<DemoState>? _loading;

  /// Drawings already painted and documents already made, by key. What somebody
  /// sent is with [_memory].
  final Map<String, Uint8List> _bytes = {};

  /// Upload addresses given out: key to the largest size it takes.
  final Map<String, int> _tickets = {};

  bool _offline = false;

  /// Whether there is no way to the server. What is open then breaks off, and
  /// nothing new gets through.
  bool get offline => _offline;
  set offline(bool value) {
    if (_offline == value) return;
    _offline = value;
    if (!value) return;
    for (final wire in _wires.toList()) {
      wire.breakOff();
      _closed(wire);
    }
    _cut.complete();
    _cut = Completer<void>();
  }

  /// Completes when the way to the server is lost.
  Completer<void> _cut = Completer<void>();

  /// Whether the server is reached and says nothing: every question waits until
  /// whoever asked gives up, and nothing comes over the socket.
  bool silent = false;

  final Set<_DemoWire> _wires = {};
  final Set<Timer> _waits = {};
  final List<_Later> _later = [];
  final Random _random = Random(11);

  /// Never the same twice, or a message of this start would take the place of
  /// one from the last.
  final Random _ids = Random();
  final Map<String, Future<void>> _inTurn = {};

  /// The first message to Умед in each start does not go.
  bool _umedRefused = false;
  bool _madinaQueued = false;
  bool _disposed = false;

  late final http.Client client = _DemoClient(this);

  Future<Wire> open(Uri address) async {
    await _wait(_latency());
    if (_offline) throw http.ClientException('the demo is without a network', address);
    final wire = _DemoWire(this);
    _wires.add(wire);
    return wire;
  }

  /// Stops everything that was still to happen.
  void dispose() {
    _disposed = true;
    for (final timer in _waits) {
      timer.cancel();
    }
    _waits.clear();
    for (final task in _later) {
      task.timer?.cancel();
    }
    _later.clear();
    for (final wire in _wires.toList()) {
      wire.end();
    }
    _wires.clear();
  }

  // --- time ------------------------------------------------------------------

  Duration _seconds(num seconds) =>
      Duration(microseconds: (_pace.inMicroseconds * seconds).round());

  /// Every answer takes between a quarter and six tenths of a second.
  Duration _latency() => _seconds(0.25 + _random.nextDouble() * 0.35);

  Future<void> _wait(Duration duration) {
    final done = Completer<void>();
    late final Timer timer;
    timer = Timer(duration, () {
      _waits.remove(timer);
      done.complete();
    });
    _waits.add(timer);
    return done.future;
  }

  /// Somebody writes a little after the app has left the front, so that the
  /// trial app shows what an alert looks like.
  void writesWhileAway() {
    unawaited(_state().then((s) {
      _after(10, () {
        final from = demoPerson('ocha');
        final chat = _directWith(s, from.id);
        final message =
            _append(chat, from.id, {'type': 'text', 'text': from.answers.first});
        _pushChat(s, chat);
        _push('message', message);
      });
    }));
  }

  void _after(num seconds, void Function() act) {
    if (_disposed) return;
    final task = _Later(_seconds(seconds), act);
    _later.add(task);
    if (_wires.isNotEmpty) _arm(task);
  }

  void _arm(_Later task) {
    task.timer = Timer(task.delay, () {
      _later.remove(task);
      task.act();
      _save();
    });
  }

  /// With nobody connected nothing is left running; it goes on at the next
  /// connection.
  void _closed(_DemoWire wire) {
    _wires.remove(wire);
    if (_wires.isNotEmpty) return;
    for (final task in _later) {
      task.timer?.cancel();
      task.timer = null;
    }
  }

  // --- state -----------------------------------------------------------------

  Future<DemoState> _state() {
    final loaded = _loaded;
    if (loaded != null) return Future.value(loaded);
    return _loading ??= () async {
      DemoState? state;
      try {
        final text = await _memory.read();
        if (text != null) {
          state = DemoState.fromJson(jsonDecode(text) as Map<String, dynamic>);
        }
      } catch (err) {
        debugPrint('demo: what was kept could not be read: $err');
      }
      return _loaded ??= state ?? DemoState.fresh(now());
    }();
  }

  void _save() {
    final state = _loaded;
    if (state == null || _disposed) return;
    unawaited(_memory.write(jsonEncode(state.toJson())).catchError(_notKept));
  }

  void _notKept(Object err) => debugPrint('demo: could not keep what happened: $err');

  int get _ms => now().millisecondsSinceEpoch;

  // --- people ----------------------------------------------------------------

  DemoPerson? _person(String? id) {
    for (final person in demoPeople) {
      if (person.id == id) return person;
    }
    return null;
  }

  Map<String, dynamic> _user(DemoState s, String id) {
    final person = _person(id);
    final me = id == demoMe;
    return {
      'id': id,
      'username': me ? s.username : person?.username,
      'display_name': me ? s.name : person?.name ?? '',
      'avatar_key': me ? s.photo : demoPhotoKey(person?.art),
      'kind': 'human',
    };
  }

  Map<String, dynamic> _card(DemoState s, String id) => {
        'id': id,
        'display_name': _user(s, id)['display_name'],
        'username': _user(s, id)['username'],
        'about': id == demoMe ? s.about : null,
        'avatar_key': _user(s, id)['avatar_key'],
        if (s.blocks.containsKey(id)) 'blocked': true,
      };

  /// The other person of a direct chat, or null.
  String? _peer(DemoChat chat) {
    if (chat.kind != 'direct') return null;
    for (final id in chat.members.keys) {
      if (id != demoMe) return id;
    }
    return null;
  }

  // --- chats -----------------------------------------------------------------

  DemoChat _chat(DemoState s, String id) {
    final chat = s.chats[id.toLowerCase()];
    if (chat == null || !chat.joined) throw _forbidden;
    return chat;
  }

  bool _canPost(DemoChat chat) => chat.kind != 'channel' || chat.role != 'member';

  bool _blockedChat(DemoState s, DemoChat chat) => s.blocks.containsKey(_peer(chat));

  /// A message as this phone's owner sees it.
  Map<String, dynamic> _view(DemoChat chat, Map<String, dynamic> message) {
    final hidden = chat.hidden.containsKey(message['seq']);
    if (!hidden || message['deleted_at'] != null) return message;
    return {
      ...message,
      'payload': {'type': 'text', 'text': _deletedText},
      'deleted_at': message['created_at'],
    };
  }

  bool _there(DemoChat chat, Map<String, dynamic> m) =>
      m['deleted_at'] == null && !chat.hidden.containsKey(m['seq']);

  Map<String, dynamic> _summary(DemoState s, DemoChat chat) {
    Map<String, dynamic>? last;
    for (final m in chat.messages.reversed) {
      if (_there(chat, m)) {
        last = m;
        break;
      }
    }
    final unread = chat.messages
        .where((m) =>
            (m['seq'] as int) > chat.readUpTo && m['sender_id'] != demoMe && _there(chat, m))
        .length;
    final archivedSeq = chat.archivedSeq;
    return {
      'id': chat.id,
      'kind': chat.kind,
      'title': chat.title,
      'avatar_key': chat.avatarKey,
      'last_seq': chat.lastSeq,
      'read_up_to_seq': chat.readUpTo,
      'others_read_up_to_seq': chat.kind == 'channel' ? null : chat.othersRead,
      'muted': chat.muted,
      'pinned': chat.pinned,
      'archived': archivedSeq != null && (chat.muted || chat.lastSeq <= archivedSeq),
      'members': [for (final id in chat.members.keys) _user(s, id)],
      'member_count': chat.subscribers ?? chat.members.length,
      'role': chat.role,
      'can_post': _canPost(chat),
      'username': chat.username,
      'description': chat.description,
      'last_message': last,
      'unread': unread,
      'change_seq': chat.changeSeq,
      'hide_seq': chat.hideSeq,
      if (chat.kind == 'group') 'new_members_see_history': chat.openToNew,
      if (_blockedChat(s, chat)) 'blocked': true,
    };
  }

  Map<String, dynamic> _append(
    DemoChat chat,
    String sender,
    Map<String, dynamic> payload, {
    String? clientId,
  }) {
    final seq = ++chat.lastSeq;
    final message = <String, dynamic>{
      'id': _newId(),
      'client_id': clientId ?? _newId(),
      'chat_id': chat.id,
      'sender_id': sender,
      'seq': seq,
      'payload': payload,
      'created_at': _ms,
      'edited_at': null,
      'deleted_at': null,
    };
    chat.messages.add(message);
    return message;
  }

  String _newId() => demoId(0x80000000 + _ids.nextInt(0x7fffffff));

  /// A notice in the thread, sent on as any message is.
  void _notice(DemoChat chat, String event, Map<String, String> meta) {
    final message = _append(chat, demoMe, {'type': 'system', 'event': event, 'meta': meta});
    chat.readUpTo = chat.lastSeq;
    _push('message', message);
  }

  void _pushChat(DemoState s, DemoChat chat) => _push('chat', _summary(s, chat));

  // --- the socket ------------------------------------------------------------

  void _push(String type, Object data) {
    for (final wire in _wires) {
      wire.add({'t': type, 'd': data});
    }
  }

  void _frame(_DemoWire wire, String text) {
    if (silent) return;
    Map<String, dynamic> frame;
    try {
      frame = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      wire.error('bad_frame', 'unparseable frame');
      return;
    }
    final type = frame['t'];
    final d = frame['d'] is Map
        ? Map<String, dynamic>.from(frame['d'] as Map)
        : <String, dynamic>{};

    // One at a time within a chat, so that two messages keep their order.
    final line = type == 'send' ? '${d['chat_id']}' : '$type';
    final before = _inTurn[line] ?? Future<void>.value();
    _inTurn[line] = before.then((_) async {
      final slow = type == 'send' && d['chat_id'] == demoChatIds['brigada'];
      await _wait(slow ? _seconds(3) : _latency());
      final s = await _state();
      try {
        await _handle(s, wire, '$type', d);
      } catch (err) {
        debugPrint('demo: a frame "$type" failed: $err');
        wire.error('internal', 'internal error', d['client_id']);
      }
    });
  }

  Future<void> _handle(
      DemoState s, _DemoWire wire, String type, Map<String, dynamic> d) async {
    if (type == 'hello') return _hello(s, wire, d);
    if (!wire.greeted) return wire.error('unauthorized', 'expected hello');
    switch (type) {
      case 'ping':
        wire.add({'t': 'pong', 'd': <String, dynamic>{}});
      case 'send':
        _send(s, wire, d);
      case 'read':
        final chat = s.chats['${d['chat_id']}'];
        if (chat == null) return;
        chat.readUpTo = max(chat.readUpTo, min((d['up_to_seq'] as num).toInt(), chat.lastSeq));
        _save();
      case 'typing':
        break;
      case 'sync':
        _sync(s, wire, d);
      default:
        wire.error('bad_frame', 'unknown frame');
    }
  }

  Future<void> _hello(DemoState s, _DemoWire wire, Map<String, dynamic> d) async {
    if (((d['v'] as num?) ?? 1) < 1) {
      wire.error('update_required', 'this version of Sakina is too old; update it');
      return wire.close();
    }
    if (!s.signedIn || !'${d['token']}'.startsWith('demo-access-')) {
      wire.error('unauthorized', 'invalid token');
      return wire.close();
    }
    if (s.toSeed && onFirstConnect != null) {
      s.toSeed = false;
      try {
        await onFirstConnect!();
      } catch (err) {
        debugPrint('demo: could not put the unsent messages in the store: $err');
      }
    }
    wire.greeted = true;
    wire.add({
      't': 'ready',
      'd': {
        'user': _user(s, demoMe),
        'server_time': _ms,
        'chats': [
          for (final chat in s.chats.values)
            if (chat.joined) _summary(s, chat),
        ],
      },
    });
    for (final task in _later) {
      if (task.timer == null) _arm(task);
    }
    if (s.madinaWrites && !_madinaQueued) {
      _madinaQueued = true;
      _after(25, () => _madina(s));
    }
    _save();
  }

  void _madina(DemoState s) {
    if (!s.madinaWrites) return;
    s.madinaWrites = false;
    final madina = demoPerson('madina').id;
    if (s.blocks.containsKey(madina)) return;
    final chat = _directWith(s, madina);
    final message = _append(chat, madina, {'type': 'text', 'text': demoMadinaWrites});
    _pushChat(s, chat);
    _push('message', message);
  }

  void _send(DemoState s, _DemoWire wire, Map<String, dynamic> d) {
    final clientId = '${d['client_id']}';
    final chat = s.chats['${d['chat_id']}'];
    void refuse(String code, String message) => wire.error(code, message, clientId);

    if (chat == null || !chat.joined) return refuse('forbidden', 'not a member of this chat');
    void ack(Map<String, dynamic> m) => wire.add({
          't': 'sent',
          'd': {
            'client_id': m['client_id'],
            'chat_id': m['chat_id'],
            'id': m['id'],
            'seq': m['seq'],
            'created_at': m['created_at'],
          },
        });

    for (final m in chat.messages) {
      if (m['client_id'] == clientId) return ack(m);
    }
    if (!_canPost(chat)) return refuse('forbidden', 'only admins can post here');
    if (_blockedChat(s, chat)) return refuse('forbidden', 'this message cannot be sent');

    final payload = d['payload'] is Map
        ? Map<String, dynamic>.from(d['payload'] as Map)
        : <String, dynamic>{};
    final valid = switch (payload['type']) {
      'text' => '${payload['text'] ?? ''}'.trim().isNotEmpty &&
          '${payload['text']}'.length <= 4096,
      'media' || 'voice' => '${payload['key'] ?? ''}'.startsWith('chat/${chat.id}/'),
      _ => false,
    };
    if (!valid) return refuse('bad_frame', 'not a message that can be sent');

    // The message that is shown as still on its way stays on its way.
    if (clientId == demoWaiting.clientId) return;
    final peer = _peer(chat);
    if (peer == demoPerson('umed').id && !_umedRefused) {
      _umedRefused = true;
      return refuse('not_now', 'the first one does not go');
    }

    final message = _append(chat, demoMe, payload, clientId: clientId);
    chat.readUpTo = chat.lastSeq;
    ack(message);
    _save();
    _react(s, chat, message['seq'] as int);
  }

  /// What the others do after a message of mine.
  void _react(DemoState s, DemoChat chat, int seq) {
    String? answerer;
    String reader;
    if (chat.kind == 'direct') {
      final peer = _peer(chat);
      if (peer == null || _person(peer) == null) return;
      answerer = reader = peer;
    } else if (chat.kind == 'group') {
      final others = [
        for (final id in chat.members.keys)
          if (id != demoMe && (_person(id)?.answers.isNotEmpty ?? false)) id,
      ];
      if (others.isEmpty) return;
      // One person answers every second message.
      final count = ++chat.answered;
      reader = others[(count ~/ 2) % others.length];
      if (count.isEven) answerer = others[(count ~/ 2 - 1) % others.length];
    } else {
      return;
    }

    _after(1, () {
      chat.othersRead = max(chat.othersRead, seq);
      _push('read', {'chat_id': chat.id, 'user_id': reader, 'up_to_seq': seq});
    });

    final who = answerer;
    if (who == null) return;
    void typing() => _push('typing', {'chat_id': chat.id, 'user_id': who});
    final thinking = 2 + _random.nextDouble() * 2;
    _after(1.5, typing);
    _after(1.5 + thinking, () {
      if (!chat.joined || (chat.kind == 'direct' && _blockedChat(s, chat))) return;
      final answers = _person(who)!.answers;
      final turn = s.said[who] ?? 0;
      s.said[who] = turn + 1;
      final message =
          _append(chat, who, {'type': 'text', 'text': answers[turn % answers.length]});
      _push('message', message);
    });
  }

  /// How many messages one answer to `sync` has.
  static const _atOnce = 200;

  void _sync(DemoState s, _DemoWire wire, Map<String, dynamic> d) {
    for (final raw in (d['cursors'] as List? ?? const [])) {
      final cursor = Map<String, dynamic>.from(raw as Map);
      final chat = s.chats['${cursor['chat_id']}'];
      if (chat == null || !chat.joined) continue;
      final lastSeq = (cursor['last_seq'] as num?)?.toInt() ?? 0;

      // The phone holds more than is known here: take its count.
      if (lastSeq > chat.lastSeq) {
        chat.lastSeq = lastSeq;
        chat.readUpTo = max(chat.readUpTo, lastSeq);
        wire.add({'t': 'chat', 'd': _summary(s, chat)});
        _save();
      }

      void answer() {
        final changeSeq = (cursor['change_seq'] as num?)?.toInt();
        final hideSeq = (cursor['hide_seq'] as num?)?.toInt();
        final missed = [
          for (final m in chat.messages)
            if ((m['seq'] as int) > lastSeq) m,
        ];
        wire.add({
          't': 'sync',
          'd': {
            'chat_id': chat.id,
            'messages': [
              for (final m in missed.take(_atOnce)) _view(chat, m),
            ],
            'has_more': missed.length > _atOnce,
            if (changeSeq != null || hideSeq != null)
              ..._changes(chat, changeSeq ?? chat.changeSeq, hideSeq ?? chat.hideSeq, lastSeq),
          },
        });
      }

      // The slow room is slow here too.
      if (chat.id == demoChatIds['brigada']) {
        _wait(_seconds(4)).then((_) => answer());
      } else {
        answer();
      }
    }
  }

  Map<String, dynamic> _changes(DemoChat chat, int afterChange, int afterHide, int upTo) {
    int seqOf(Map<String, dynamic> m) => m['seq'] as int;
    final changed = chat.messages
        .where((m) => seqOf(m) <= upTo && ((m['change_seq'] as int?) ?? 0) > afterChange)
        .toList()
      ..sort((a, b) => (a['change_seq'] as int).compareTo(b['change_seq'] as int));
    final hidden = chat.messages.where((m) =>
        seqOf(m) <= upTo &&
        (chat.hidden[seqOf(m)] ?? 0) > afterHide &&
        !changed.contains(m));
    return {
      'changes': [for (final m in [...changed, ...hidden]) _view(chat, m)],
      'change_seq': chat.changeSeq,
      'hide_seq': chat.hideSeq,
      'more_changes': false,
    };
  }

  // --- HTTP ------------------------------------------------------------------

  /// The answer to [request], unless whoever asked gives up or the network goes
  /// before it is there.
  Future<http.StreamedResponse> _request(http.BaseRequest request) {
    final url = request.url;
    if (url.host != demoHost) {
      throw http.ClientException('the demo has no network', url);
    }
    final lost = http.ClientException('the demo is without a network', url);
    final given = Completer<http.StreamedResponse>();
    void end(Object why) {
      if (!given.isCompleted) given.completeError(why);
    }

    if (request case http.Abortable(:final abortTrigger?)) {
      unawaited(abortTrigger.then((_) => end(http.RequestAbortedException(url))));
    }
    if (_offline) {
      unawaited(_wait(_latency()).then((_) => end(lost)));
      return given.future;
    }
    unawaited(_cut.future.then((_) => end(lost)));
    unawaited(_answerTo(request, () => given.isCompleted).then<void>((answer) {
      if (!given.isCompleted && !silent) given.complete(answer);
    }, onError: end));
    return given.future;
  }

  /// [gone] says whether nobody waits for the answer any more.
  Future<http.StreamedResponse> _answerTo(
      http.BaseRequest request, bool Function() gone) async {
    final url = request.url;
    final path = url.pathSegments;
    if (path.length > 1 && path.first == 'media') {
      return _storage(request, path.skip(1).join('/'), gone);
    }

    final sent = await request.finalize().toBytes();

    final slow = request.method == 'GET' &&
        path.length == 4 &&
        path[2] == demoChatIds['brigada'] &&
        path[3] == 'messages';
    await _wait(slow ? _seconds(4) : _latency());
    final s = await _state();

    _Answer answer;
    try {
      final body = sent.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(utf8.decode(sent)) as Map<String, dynamic>;
      final v1 = path.isNotEmpty && path.first == 'v1';
      final rest = v1 ? path.sublist(1) : path;
      final open = rest.length > 1 &&
          rest[0] == 'auth' &&
          const {'otp', 'refresh', 'logout'}.contains(rest[1]);
      if (v1 && !open) {
        final header = request.headers['authorization'] ?? '';
        if (!s.signedIn || !header.startsWith('Bearer demo-access-')) {
          throw const _Refusal(401, 'unauthorized', 'invalid or expired token');
        }
      }
      answer = (v1 ? _route(s, request.method, rest, url.queryParameters, body) : null) ??
          _unknown(request.method, url);
      if (request.method != 'GET') _save();
    } on _Refusal catch (refusal) {
      answer = _ok({
        'error': {...refusal.extra, 'code': refusal.code, 'message': refusal.message},
      }, refusal.status);
    } catch (err) {
      debugPrint('demo: ${request.method} ${url.path} failed: $err');
      answer = _ok({
        'error': {'code': 'bad_request', 'message': 'not understood'},
      }, 400);
    }

    final bytes = answer.body == null
        ? Uint8List(0)
        : utf8.encode(jsonEncode(answer.body));
    return http.StreamedResponse(
      Stream.value(bytes),
      answer.status,
      contentLength: bytes.length,
      headers: const {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
  }

  _Answer _unknown(String method, Uri url) {
    debugPrint('demo: no route for $method ${url.path}');
    return _ok({
      'error': {'code': 'not_found', 'message': 'no route'},
    }, 404);
  }

  _Answer? _route(DemoState s, String method, List<String> path,
      Map<String, String> query, Map<String, dynamic> body) {
    return switch ((method, path)) {
      // Signing in.
      ('POST', ['auth', 'otp', 'request']) => _ok(_codeSent()),
      ('POST', ['auth', 'otp', 'verify']) => _verify(body),
      ('POST', ['auth', 'refresh']) => _refresh(s, body),
      ('POST', ['auth', 'logout']) => _logout(s),
      ('POST', ['auth', 'invites']) => _invite(s),
      ('GET', ['auth', 'invites']) => _invites(s),

      // Me and my devices.
      ('GET', ['me']) => _me(s),
      ('PATCH', ['me']) => _changeMe(s, body),
      ('PUT', ['me', 'photo']) => _setMyPhoto(s, '${body['key']}'),
      ('DELETE', ['me', 'photo']) => _setMyPhoto(s, null),
      ('GET', ['me', 'link']) => _ok({'token': 'demo-link-to-me-${s.linkNumber}'}),
      ('POST', ['me', 'link']) => _ok({'token': 'demo-link-to-me-${++s.linkNumber}'}),
      ('POST' || 'DELETE', ['devices', 'push-token']) => _done,
      ('POST', ['devices', 'code']) => _ok(_codeSent()),
      ('DELETE', ['devices', 'others']) => _signOutOthers(s, body),
      ('DELETE', ['devices', final id]) => _signOut(s, id, body),

      // People.
      ('GET', ['names', final name, 'status']) => _nameStatus(s, name, query['chat_id']),
      ('GET', ['names', final name]) => _findName(s, name),
      ('GET', ['links', final token]) => _findLink(s, token),
      ('GET', ['people', final id]) => _personCard(s, id),
      ('PUT', ['blocks', final id]) => _block(s, id, true),
      ('DELETE', ['blocks', final id]) => _block(s, id, false),
      ('GET', ['blocks']) => _blocked(s, query),
      ('POST', ['reports']) => _report(s, body),
      ('GET', ['reports']) => _ok({'reports': <Object>[]}),

      // Chats.
      ('GET', ['chats']) => _ok({
          'chats': [
            for (final chat in s.chats.values)
              if (chat.joined) _summary(s, chat),
          ],
        }),
      ('POST', ['chats']) => _create(s, body),
      ('POST', ['chats', 'join']) => _join(s, '${body['username']}'),
      ('PATCH', ['chats', final id]) => _update(s, _chat(s, id), body),
      ('PATCH', ['chats', final id, 'settings']) => _settings(s, _chat(s, id), body),
      ('GET', ['chats', final id, 'members']) => _members(s, _chat(s, id), query),
      ('POST', ['chats', final id, 'members']) => _addMembers(s, _chat(s, id), body),
      ('DELETE', ['chats', final id, 'members', final who]) =>
        _removeMember(s, _chat(s, id), who),
      ('POST', ['chats', final id, 'role']) => _role(s, _chat(s, id), body),
      ('POST', ['chats', final id, 'read']) => _read(_chat(s, id), body),
      ('GET', ['chats', final id, 'messages']) => _history(_chat(s, id), query),
      ('PATCH', ['chats', final id, 'messages', final seq]) =>
        _edit(_chat(s, id), int.parse(seq), body),
      ('DELETE', ['chats', final id, 'messages', final seq]) =>
        _delete(_chat(s, id), int.parse(seq), query['for']),
      ('GET', ['chats', final id, 'changes']) => _changesOf(_chat(s, id), query),
      ('PUT', ['chats', final id, 'photo']) => _setChatPhoto(s, _chat(s, id), '${body['key']}'),
      ('DELETE', ['chats', final id, 'photo']) => _setChatPhoto(s, _chat(s, id), null),

      // Files and photos.
      ('POST', ['media', 'upload']) => _mediaTicket(s, body),
      ('GET', ['media', 'url']) => _mediaAddress(s, query),
      ('POST', ['photos']) => _photoTicket(body),
      ('GET', ['photos', 'url']) => _photoAddress(s, query),
      _ => null,
    };
  }

  // --- signing in ------------------------------------------------------------

  Map<String, Object> _codeSent() =>
      {'expires_in': 600, 'resend_after': 30, 'dev_code': demoCode};

  Map<String, Object> _tokens(DemoState s) {
    final n = ++s.tokens;
    return {
      'access_token': 'demo-access-$n',
      'refresh_token': 'demo-refresh-$n',
      'expires_in': 900,
    };
  }

  /// Signing in starts the world anew.
  _Answer _verify(Map<String, dynamic> body) {
    if (body['code'] != demoCode) {
      throw const _Refusal(401, 'unauthorized', 'invalid code');
    }
    final device = Map<String, dynamic>.from(body['device'] as Map);
    final email = '${(body['identity'] as Map)['value']}';
    final old = _loaded;
    final newcomer = email.toLowerCase().startsWith(demoNewcomer);
    if (newcomer) _checkInvitation(body['invite_code']);
    final id = '${device['device_id']}'.toLowerCase();
    final s = newcomer
        ? DemoState.newcomer(now(), email: email, deviceId: id)
        : DemoState.fresh(now(), email: email, deviceId: id);
    final name = '${device['name'] ?? ''}'.trim();
    if (name.isNotEmpty) {
      s.devices.first['name'] = name.length > 40 ? name.substring(0, 40) : name;
    }
    s
      ..tokens = old?.tokens ?? 0
      ..madinaWrites = !newcomer
      ..toSeed = !newcomer;
    _later
      ..forEach((task) => task.timer?.cancel())
      ..clear();
    _madinaQueued = false;
    _bytes.clear();
    unawaited(_memory.letGo().catchError(_notKept));
    _loaded = s;
    final answer = _ok({
      'user': _user(s, demoMe),
      'tokens': _tokens(s),
      'is_new_user': newcomer,
      if (newcomer) 'invited_by': _user(s, demoPerson('zarina').id),
    });
    _save();
    return answer;
  }

  /// Somebody new needs an invitation. Spaces, dashes and small letters in it
  /// are read past.
  void _checkInvitation(Object? typed) {
    final code = '${typed ?? ''}'.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (code == demoInvitation) return;
    throw _Refusal(403, 'forbidden', 'an invite is needed',
        {'invite': code.isEmpty ? 'required' : 'unknown'});
  }

  _Answer _refresh(DemoState s, Map<String, dynamic> body) {
    if (!s.signedIn || !'${body['refresh_token']}'.startsWith('demo-refresh-')) {
      throw _Refusal(401, 'unauthorized', 'invalid or expired refresh token', {
        if (s.endReason != null) 'reason': s.endReason,
        if (s.endReason != null) 'at': s.endedAt,
      });
    }
    return _ok(_tokens(s));
  }

  _Answer _logout(DemoState s) {
    s
      ..signedIn = false
      ..endReason = null
      ..madinaWrites = false;
    return _done;
  }

  _Answer _invite(DemoState s) {
    s
      ..invited = true
      ..invitedAt ??= _ms;
    return _ok({'code': demoInvitation, 'remaining_uses': 5}, 201);
  }

  _Answer _invites(DemoState s) => _ok({
        'invites': [
          if (s.invited)
            {
              'code': demoInvitation,
              'remaining_uses': 5,
              'note': null,
              'created_at': s.invitedAt,
            },
        ],
      });

  // --- me and my devices -----------------------------------------------------

  Map<String, dynamic> _meUser(DemoState s) => {..._user(s, demoMe), 'about': s.about};

  _Answer _me(DemoState s) => _ok({
        'user': _meUser(s),
        'identities': [
          {'kind': 'email', 'value': s.email, 'verified': true},
        ],
        'devices': s.devices,
      });

  static String _oneLine(String value) => value.trim().replaceAll(RegExp(r'\s+'), ' ');

  static final _username = RegExp(r'^[a-z][a-z0-9_]{4,31}$');

  /// `free`, `yours` or `taken`, for me or for the channel [chatId].
  String _statusOf(DemoState s, String name, String? chatId) {
    if (chatId == null) {
      if (s.username == name) return 'yours';
    } else if (s.chats[chatId]?.username == name) {
      return 'yours';
    }
    final taken = (s.username == name) ||
        demoPeople.any((p) => p.id != demoMe && p.username == name) ||
        s.chats.values.any((c) => c.username == name);
    return taken ? 'taken' : 'free';
  }

  String _typedName(Object? typed) {
    final name = '$typed'.toLowerCase();
    if (!_username.hasMatch(name)) {
      throw _bad('5-32 characters: a-z, 0-9 and _, starting with a letter');
    }
    return name;
  }

  _Refusal _takenName(String name) =>
      _Refusal(409, 'conflict', '@$name is already taken');

  _Answer _changeMe(DemoState s, Map<String, dynamic> body) {
    String? name;
    String? username;
    String? about;
    if (body.containsKey('display_name')) {
      name = _oneLine('${body['display_name']}');
      if (name.isEmpty) throw _bad('a name cannot be empty');
      if (name.runes.length > 64) throw _bad('a name is at most 64 characters');
    }
    if (body['about'] is String) {
      about = (body['about'] as String).trim();
      if (about.runes.length > 120) throw _bad('about is at most 120 characters');
    }
    if (body['username'] != null) {
      username = _typedName(body['username']);
      if (_statusOf(s, username, null) == 'taken') throw _takenName(username);
    }
    if (name != null) s.name = name;
    if (body.containsKey('about')) s.about = (about?.isEmpty ?? true) ? null : about;
    if (body.containsKey('username')) s.username = username;
    _push('user', _user(s, demoMe));
    return _ok({'user': _meUser(s)});
  }

  _Answer _setMyPhoto(DemoState s, String? key) {
    if (key != null) _checkPhoto(s, key);
    s.photo = key;
    _push('user', _user(s, demoMe));
    return _ok({'user': _meUser(s)});
  }

  Map<String, dynamic>? _device(DemoState s, String id) {
    for (final device in s.devices) {
      if (device['id'] == id.toLowerCase()) return device;
    }
    return null;
  }

  /// A phone signed in less than a day ago needs a fresh code to sign out one
  /// that was there before it.
  void _needsCode(DemoState s, Iterable<Map<String, dynamic>> targets, Object? code) {
    final mine = _device(s, s.deviceId ?? demoId(0x601));
    if (mine == null) return;
    final signedIn = mine['signed_in_at'] as int;
    if (_ms - signedIn >= Duration.millisecondsPerDay) return;
    final older = targets.any((d) => d != mine && (d['signed_in_at'] as int) < signedIn);
    if (older && code != demoCode) {
      throw const _Refusal(403, 'code_required', 'a code is required');
    }
  }

  _Answer _signOut(DemoState s, String id, Map<String, dynamic> body) {
    final target = _device(s, id);
    if (target == null) throw const _Refusal(404, 'not_found', 'device not found');
    final mine = target['id'] == (s.deviceId ?? demoId(0x601));
    if (!mine) _needsCode(s, [target], body['code']);
    s.devices.remove(target);
    if (mine) {
      s
        ..signedIn = false
        ..endReason = 'you'
        ..endedAt = _ms
        ..madinaWrites = false;
    }
    return _done;
  }

  _Answer _signOutOthers(DemoState s, Map<String, dynamic> body) {
    _needsCode(s, s.devices, body['code']);
    s.devices.removeWhere((d) => d['id'] != (s.deviceId ?? demoId(0x601)));
    return _done;
  }

  // --- people ----------------------------------------------------------------

  _Answer _nameStatus(DemoState s, String typed, String? chatId) {
    final name = _typedName(typed);
    if (chatId != null) {
      final chat = _chat(s, chatId);
      if (chat.kind != 'channel' || chat.role != 'owner') {
        throw const _Refusal(403, 'forbidden', 'only the owner can change the public handle');
      }
    }
    return _ok({'username': name, 'status': _statusOf(s, name, chatId)});
  }

  _Answer _findName(DemoState s, String typed) {
    final name = typed.toLowerCase();
    if (s.username == name) return _ok({'kind': 'person', 'user': _card(s, demoMe)});
    for (final person in demoPeople) {
      if (person.id != demoMe && person.username == name) {
        return _ok({'kind': 'person', 'user': _card(s, person.id)});
      }
    }
    for (final chat in s.chats.values) {
      if (chat.kind == 'channel' && chat.username == name) {
        return _ok({
          'kind': 'channel',
          'chat': {
            'id': chat.id,
            'title': chat.title,
            'username': chat.username,
            'description': chat.description,
            'member_count': chat.subscribers ?? chat.members.length,
            'avatar_key': chat.avatarKey,
          },
        });
      }
    }
    throw _notFound;
  }

  _Answer _findLink(DemoState s, String token) {
    if (token != 'demo-link-to-me-${s.linkNumber}') throw _notFound;
    return _ok({'kind': 'person', 'user': _card(s, demoMe)});
  }

  _Answer _personCard(DemoState s, String id) {
    final shown = id == demoMe ||
        s.blocks.containsKey(id) ||
        s.chats.values.any((c) => c.joined && c.members.containsKey(id));
    if (!shown || _person(id) == null) throw _notFound;
    return _ok(_card(s, id));
  }

  _Answer _block(DemoState s, String id, bool on) {
    if (id == demoMe) throw _bad('that is you');
    if (_person(id) == null) throw _notFound;
    if (on) {
      s.blocks.putIfAbsent(id, () => _ms);
    } else {
      s.blocks.remove(id);
    }
    for (final chat in s.chats.values) {
      if (_peer(chat) == id) _pushChat(s, chat);
    }
    return _done;
  }

  _Answer _blocked(DemoState s, Map<String, String> query) {
    final limit = int.tryParse(query['limit'] ?? '') ?? 100;
    final offset = int.tryParse(query['offset'] ?? '') ?? 0;
    final newest = s.blocks.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return _ok({
      'blocks': [
        for (final entry in newest.skip(offset).take(limit))
          {
            'user': {
              'id': entry.key,
              'display_name': _user(s, entry.key)['display_name'],
              'username': _user(s, entry.key)['username'],
            },
            'blocked_at': entry.value,
          },
      ],
      'total': s.blocks.length,
    });
  }

  _Answer _report(DemoState s, Map<String, dynamic> body) {
    const reasons = {'spam', 'fraud', 'abuse', 'other', 'sexual', 'child_harm'};
    if (!reasons.contains(body['reason']) || body['target'] is! Map) {
      throw _bad('not a report');
    }
    final isNew = s.reports.add('${body['reason']} ${jsonEncode(body['target'])}');
    return _ok({'received': true}, isNew ? 201 : 200);
  }

  // --- chats -----------------------------------------------------------------

  DemoChat _directWith(DemoState s, String peer) {
    for (final chat in s.chats.values) {
      if (_peer(chat) == peer) return chat;
    }
    final key = _person(peer)!.key;
    final wanted = demoChatIds[key];
    final id = wanted != null && !s.chats.containsKey(wanted)
        ? wanted
        : demoId(0x500 + ++s.made);
    return s.chats[id] = DemoChat(
      id: id,
      kind: 'direct',
      members: {demoMe: 'member', peer: 'member'},
    );
  }

  _Answer _create(DemoState s, Map<String, dynamic> body) {
    final kind = body['kind'];
    if (kind == 'direct') {
      final peer = '${body['peer_id']}'.toLowerCase();
      if (peer == demoMe) throw _bad('cannot open a direct chat with yourself');
      if (_person(peer) == null) throw const _Refusal(404, 'not_found', 'peer not found');
      return _ok(_summary(s, _directWith(s, peer)), 201);
    }
    if (kind != 'group' && kind != 'channel') throw _bad('unknown kind of chat');

    final title = _oneLine('${body['title'] ?? ''}');
    if (title.isEmpty) throw _bad('a title cannot be empty');
    String? username;
    if (kind == 'channel' && body['username'] != null) {
      username = _typedName(body['username']);
      if (_statusOf(s, username, null) != 'free') throw _takenName(username);
    }
    final asked = [
      for (final id in (body['member_ids'] as List? ?? const [])) '$id'.toLowerCase(),
    ].where((id) => id != demoMe && _person(id) != null).toSet();
    final refused = [for (final id in asked) if (s.blocks.containsKey(id)) id];
    final added = asked.difference(refused.toSet());
    if (kind == 'group' && added.isEmpty) {
      throw const _Refusal(403, 'forbidden', 'nobody could be added');
    }

    final id = demoId(0x500 + ++s.made);
    final chat = s.chats[id] = DemoChat(
      id: id,
      kind: kind as String,
      title: title,
      username: username,
      description: body['description'] as String?,
      role: 'owner',
      members: {demoMe: 'owner', for (final member in added) member: 'member'},
      subscribers: kind == 'channel' ? added.length + 1 : null,
    );
    _notice(chat, 'chat_created', {'title': title});
    return _ok({..._summary(s, chat), if (refused.isNotEmpty) 'refused': refused}, 201);
  }

  _Answer _join(DemoState s, String typed) {
    final name = typed.toLowerCase().replaceFirst('@', '');
    for (final chat in s.chats.values) {
      if (chat.username != name) continue;
      if (chat.kind != 'channel') {
        throw const _Refusal(403, 'forbidden', 'only channels can be joined by link');
      }
      if (!chat.joined) {
        chat
          ..joined = true
          ..role = 'member'
          ..members[demoMe] = 'member'
          ..subscribers = (chat.subscribers ?? 0) + 1
          ..readUpTo = chat.lastSeq;
        _pushChat(s, chat);
      }
      return _ok(_summary(s, chat));
    }
    throw _Refusal(404, 'not_found', 'no channel called @$name');
  }

  void _admin(DemoChat chat) {
    if (chat.role == 'member') {
      throw const _Refusal(403, 'forbidden', 'only admins can do that');
    }
  }

  _Answer _update(DemoState s, DemoChat chat, Map<String, dynamic> body) {
    _admin(chat);
    if (chat.kind == 'direct') throw _bad('a direct chat has no title to change');
    String? title;
    if (body['title'] != null) {
      title = _oneLine('${body['title']}');
      if (title.isEmpty) throw _bad('a title cannot be empty');
    }
    if (body.containsKey('username')) {
      if (chat.kind != 'channel') throw _bad('only a channel can have a public handle');
      if (chat.role != 'owner') {
        throw const _Refusal(403, 'forbidden', 'only the owner can change the public handle');
      }
      final name = body['username'] == null ? null : _typedName(body['username']);
      if (name != null && _statusOf(s, name, chat.id) == 'taken') throw _takenName(name);
      chat.username = name;
    }
    if (body['new_members_see_history'] case final bool open) {
      if (chat.kind != 'group') throw _bad('a channel is open to whoever joins it');
      if (chat.role != 'owner') {
        throw const _Refusal(403, 'forbidden', 'only the owner can change what new members see');
      }
      chat.openToNew = open;
    }
    if (body.containsKey('description')) {
      final about = '${body['description'] ?? ''}'.trim();
      chat.description = about.isEmpty ? null : about;
    }
    if (title != null) {
      chat.title = title;
      _notice(chat, 'title_changed', {'title': title});
    }
    _pushChat(s, chat);
    return _ok(_summary(s, chat));
  }

  _Answer _settings(DemoState s, DemoChat chat, Map<String, dynamic> body) {
    final muted = body['muted'];
    final pinned = body['pinned'];
    final archived = body['archived'];
    if (muted is! bool? || pinned is! bool? || archived is! bool? ||
        (muted == null && pinned == null && archived == null)) {
      throw _bad('nothing to change');
    }
    if (muted != null) chat.muted = muted;
    if (pinned != null) chat.pinned = pinned;
    if (archived != null) chat.archivedSeq = archived ? chat.lastSeq : null;
    return _ok(_summary(s, chat));
  }

  _Answer _members(DemoState s, DemoChat chat, Map<String, String> query) {
    final limit = int.tryParse(query['limit'] ?? '') ?? 100;
    final offset = int.tryParse(query['offset'] ?? '') ?? 0;
    return _ok({
      'members': [
        for (final entry in chat.members.entries.skip(offset).take(limit))
          {..._user(s, entry.key), 'role': entry.value},
      ],
      'total': chat.subscribers ?? chat.members.length,
    });
  }

  _Answer _addMembers(DemoState s, DemoChat chat, Map<String, dynamic> body) {
    if (chat.kind == 'direct') throw _bad('a direct chat has exactly two people');
    if (chat.kind == 'channel') _admin(chat);
    final added = <String>[];
    final refused = <String>[];
    for (final raw in body['user_ids'] as List) {
      final id = '$raw'.toLowerCase();
      if (_person(id) == null || chat.members.containsKey(id)) continue;
      if (s.blocks.containsKey(id)) {
        refused.add(id);
        continue;
      }
      added.add(id);
      chat.members[id] = 'member';
      if (chat.subscribers != null) chat.subscribers = chat.subscribers! + 1;
    }
    if (added.isNotEmpty) {
      if (chat.kind == 'group') {
        _notice(chat, 'member_added', {'count': '${added.length}', 'first': added.first});
      }
      _pushChat(s, chat);
    }
    return _ok({'added': added, if (refused.isNotEmpty) 'refused': refused});
  }

  _Answer _removeMember(DemoState s, DemoChat chat, String who) {
    final id = who.toLowerCase();
    final leaving = id == demoMe;
    if (!leaving) _admin(chat);
    if (chat.kind == 'direct') throw _bad('a direct chat cannot be left');
    if (!chat.members.containsKey(id)) return _done;
    if (!leaving) {
      final role = chat.members[id];
      if (role == 'owner') {
        throw const _Refusal(403, 'forbidden', 'the owner cannot be removed');
      }
      if (role == 'admin' && chat.role != 'owner') {
        throw const _Refusal(403, 'forbidden', 'only the owner can remove an admin');
      }
    }
    if (chat.kind == 'group') _notice(chat, 'member_removed', {'user_id': id});
    chat.members.remove(id);
    if (chat.subscribers != null) chat.subscribers = chat.subscribers! - 1;
    if (leaving) {
      chat.joined = false;
      _push('chat_removed', {'chat_id': chat.id});
    } else {
      _pushChat(s, chat);
    }
    return _done;
  }

  _Answer _role(DemoState s, DemoChat chat, Map<String, dynamic> body) {
    if (chat.role != 'owner') {
      throw const _Refusal(403, 'forbidden', 'only the owner can change roles');
    }
    final id = '${body['user_id']}'.toLowerCase();
    final role = body['role'];
    if (role != 'admin' && role != 'member') throw _bad('unknown role');
    if (!chat.members.containsKey(id) || id == demoMe) throw _notFound;
    chat.members[id] = role as String;
    _pushChat(s, chat);
    return _done;
  }

  _Answer _read(DemoChat chat, Map<String, dynamic> body) {
    final upTo = (body['up_to_seq'] as num).toInt();
    chat.readUpTo = max(chat.readUpTo, min(upTo, chat.lastSeq));
    return _done;
  }

  _Answer _history(DemoChat chat, Map<String, String> query) {
    final before = int.tryParse(query['before_seq'] ?? '');
    final after = int.tryParse(query['after_seq'] ?? '');
    final limit = min(int.tryParse(query['limit'] ?? '') ?? 50, 200);
    final found = chat.messages.where((m) {
      final seq = m['seq'] as int;
      return (before == null || seq < before) && (after == null || seq > after);
    }).toList();
    final more = found.length > limit;
    final page = !more
        ? found
        : after != null
            ? found.sublist(0, limit)
            : found.sublist(found.length - limit);
    return _ok({
      'chat_id': chat.id,
      'messages': [for (final m in page) _view(chat, m)],
      'has_more': more,
    });
  }

  Map<String, dynamic> _message(DemoChat chat, int seq) {
    for (final m in chat.messages) {
      if (m['seq'] == seq) return m;
    }
    throw _notFound;
  }

  _Answer _edit(DemoChat chat, int seq, Map<String, dynamic> body) {
    final message = _message(chat, seq);
    if (!_there(chat, message)) throw _notFound;
    if (message['sender_id'] != demoMe) {
      throw const _Refusal(403, 'forbidden', 'only your own messages can be changed');
    }
    final payload = Map<String, dynamic>.from(message['payload'] as Map);
    if (payload['type'] != 'text' && payload['type'] != 'media') {
      throw _bad('this message has no words to change');
    }
    if (!_canPost(chat)) throw const _Refusal(403, 'forbidden', 'only admins can post here');
    if (_ms - (message['created_at'] as int) > const Duration(hours: 49).inMilliseconds) {
      throw const _Refusal(403, 'too_late', 'it is too late to change this message');
    }
    final text = '${body['text'] ?? ''}'.trim();
    if (payload['type'] == 'text') {
      if (text.isEmpty) throw _bad('a message cannot be left empty');
      if (text.length > 4096) throw _bad('a message holds 4096 characters');
      payload['text'] = text;
    } else {
      if (text.length > 1024) throw _bad('a caption holds 1024 characters');
      text.isEmpty ? payload.remove('caption') : payload['caption'] = text;
    }
    message
      ..['payload'] = payload
      ..['edited_at'] = _ms
      ..['change_seq'] = ++chat.changeSeq;
    return _ok({'message': message});
  }

  _Answer _delete(DemoChat chat, int seq, String? forWhom) {
    final message = _message(chat, seq);
    if (forWhom == 'me') {
      chat.hidden.putIfAbsent(seq, () => ++chat.hideSeq);
      return _ok({'message': _view(chat, message), 'hide_seq': chat.hideSeq});
    }
    if (forWhom != 'everyone') throw _bad('for whom?');
    if (message['sender_id'] != demoMe) {
      throw const _Refusal(403, 'forbidden', 'only your own messages can be deleted');
    }
    if ((message['payload'] as Map)['type'] == 'system') {
      throw _bad('a notice cannot be deleted');
    }
    if (message['deleted_at'] == null) {
      message
        ..['payload'] = <String, dynamic>{'type': 'text', 'text': _deletedText}
        ..['deleted_at'] = _ms
        ..['change_seq'] = ++chat.changeSeq;
    }
    return _ok({'message': message});
  }

  _Answer _changesOf(DemoChat chat, Map<String, String> query) => _ok({
        'chat_id': chat.id,
        ..._changes(
          chat,
          int.tryParse(query['change_seq'] ?? '') ?? 0,
          int.tryParse(query['hide_seq'] ?? '') ?? 0,
          int.tryParse(query['up_to_seq'] ?? '') ?? chat.lastSeq,
        ),
      });

  // --- files and photos ------------------------------------------------------

  Map<String, Object> _address(String key) => {
        'url': 'https://$demoHost/media/$key?sig=demo',
        'method': 'PUT',
        'headers': {'content-type': 'application/octet-stream'},
      };

  _Answer _mediaTicket(DemoState s, Map<String, dynamic> body) {
    final chat = _chat(s, '${body['chat_id']}');
    if (!_canPost(chat)) throw const _Refusal(403, 'forbidden', 'only admins can post here');
    if (_blockedChat(s, chat)) {
      throw const _Refusal(403, 'forbidden', 'this message cannot be sent');
    }
    final mime = '${body['mime']}';
    final size = (body['size'] as num).toInt();
    if (mime == 'text/html') throw _bad('this type of file cannot be sent');
    final thumbnail = body['thumbnail'] == true;
    final kind = mime.startsWith('image/')
        ? 'image'
        : mime.startsWith('video/')
            ? 'video'
            : 'file';
    final limit = thumbnail
        ? 200 * 1024
        : switch (kind) {
            'image' => 10 * 1024 * 1024,
            'video' => 64 * 1024 * 1024,
            _ => 50 * 1024 * 1024,
          };
    if (size <= 0 || size > limit) throw _bad('the file is too large');
    final name = '${body['name']}';
    final dot = name.lastIndexOf('.');
    final extension = dot < 0 ? 'bin' : name.substring(dot + 1).toLowerCase();
    final key = 'chat/${chat.id}/$kind/${_newId()}.'
        '${extension.replaceAll(RegExp('[^a-z0-9]'), '')}';
    _tickets[key] = size;
    return _ok({
      'key': key,
      ..._address(key),
      'headers': {'content-type': mime},
      'expires_in': 3600,
      'max_size': limit,
      'kind': kind,
    }, 201);
  }

  _Answer _mediaAddress(DemoState s, Map<String, String> query) {
    final chat = _chat(s, query['chat_id'] ?? '');
    final key = query['key'] ?? '';
    if (!key.startsWith('chat/${chat.id}/')) {
      throw const _Refusal(403, 'forbidden', 'that key does not belong to this chat');
    }
    if (!s.uploads.contains(key) && !_files.containsKey(key)) {
      throw const _Refusal(404, 'not_found', 'media not found');
    }
    return _ok({
      'key': key,
      'url': 'https://$demoHost/media/$key?sig=demo',
      'expires_in': 3600,
    });
  }

  _Answer _photoTicket(Map<String, dynamic> body) {
    final large = (body['size'] as num).toInt();
    final small = (body['small_size'] as num).toInt();
    if (large <= 0 || small <= 0 || large > 150 * 1024 || small > 15 * 1024) {
      throw _bad('the photo is too large');
    }
    final key = 'photo/${_newId()}';
    _tickets['$key/large'] = large;
    _tickets['$key/small'] = small;
    return _ok({
      'key': key,
      'large': _address('$key/large'),
      'small': _address('$key/small'),
      'expires_in': 600,
    }, 201);
  }

  void _checkPhoto(DemoState s, String key) {
    if (!s.uploads.contains('$key/large') || !s.uploads.contains('$key/small')) {
      throw _bad('upload both files of the photo first');
    }
  }

  _Answer _setChatPhoto(DemoState s, DemoChat chat, String? key) {
    _admin(chat);
    if (chat.kind == 'direct') throw _bad('a direct chat has no picture of its own');
    if (key != null) _checkPhoto(s, key);
    chat.avatarKey = key;
    _pushChat(s, chat);
    return _ok(_summary(s, chat));
  }

  _Answer _photoAddress(DemoState s, Map<String, String> query) {
    final key = query['key'] ?? '';
    final size = query['size'] == 'small' ? 'small' : 'large';
    final known = demoPhotoKeys.containsKey(key) || s.uploads.contains('$key/$size');
    final shown = key == s.photo ||
        demoPeople.any((p) => demoPhotoKey(p.art) == key) ||
        s.chats.values.any((c) => c.joined && c.avatarKey == key);
    if (!known || !shown) throw const _Refusal(404, 'not_found', 'photo not found');
    return _ok({
      'key': key,
      'size': size,
      'url': 'https://$demoHost/media/$key/$size?sig=demo',
      'expires_in': 3600,
    });
  }

  /// The bytes of [key], painted or made the first time they are asked for.
  Future<Uint8List?> _make(String key) async {
    final held = _bytes[key];
    if (held != null) return held;
    if (_loaded?.uploads.contains(key) ?? false) return _memory.kept(key);

    final cut = key.lastIndexOf('/');
    final art = cut < 0 ? null : demoPhotoKeys[key.substring(0, cut)];
    if (art != null) {
      final side = key.endsWith('/small') ? 160 : 640;
      // Оча's picture among the faces is one loaf, not the two of the photo.
      return _bytes[key] = await demoDrawing(art == 'non' ? 'loaf' : art, side, side);
    }

    final file = _files[key];
    if (file == null) return null;
    final wide = file.art == 'map';
    return _bytes[key] = switch (file.kind) {
      'voice' => demoSound(file.seconds, file.wave),
      'pdf' => demoDocument(file.size),
      'thumb' => await demoDrawing(file.art!, 240, wide ? 135 : 180),
      _ => padPng(await demoDrawing(file.art!, 960, wide ? 540 : 720), file.size),
    };
  }

  /// Takes a file in as it comes, a small one in two seconds and a large one in
  /// eight at most. What nobody waits for is let go of. Null when it is larger
  /// than was said.
  Future<Uint8List?> _takeIn(
      http.BaseRequest request, int max, bool Function() gone) async {
    final taken = BytesBuilder(copy: false);
    final whole = max / (1024 * 1024);
    final lasts = (2 + whole).clamp(2, 8);
    await for (final piece in request.finalize()) {
      if (gone()) return null;
      // Sixteen kilobytes at a time, as a phone hands them over.
      for (var from = 0; from < piece.length; from += 16 * 1024) {
        final part = min(16 * 1024, piece.length - from);
        await _wait(_seconds(lasts * part / max));
        if (gone()) return null;
      }
      taken.add(piece);
      if (taken.length > max) return null;
    }
    return taken.takeBytes();
  }

  /// The file store: the address itself is the permission.
  Future<http.StreamedResponse> _storage(
      http.BaseRequest request, String key, bool Function() gone) async {
    http.StreamedResponse empty(int status) => http.StreamedResponse(
        const Stream.empty(), status,
        contentLength: 0, request: request);

    await _wait(_latency());
    if (request.method == 'PUT') {
      final max = _tickets[key];
      final sent = max == null ? null : await _takeIn(request, max, gone);
      if (sent == null) return empty(403);
      await _memory.keep(key, sent);
      _loaded?.uploads.add(key);
      _save();
      return empty(204);
    }
    final bytes = await _make(key);
    if (bytes == null) return empty(404);
    return http.StreamedResponse(
      _pieces(bytes),
      200,
      contentLength: bytes.length,
      headers: const {'content-type': 'application/octet-stream'},
      request: request,
    );
  }

  /// A file arrives in pieces over about two seconds.
  Stream<List<int>> _pieces(Uint8List bytes) async* {
    const count = 8;
    final step = max(1, (bytes.length / count).ceil());
    for (var from = 0; from < bytes.length; from += step) {
      await _wait(_seconds(2 / count));
      if (_offline) throw http.ClientException('the demo is without a network');
      yield Uint8List.sublistView(bytes, from, min(bytes.length, from + step));
    }
  }
}

class _DemoClient extends http.BaseClient {
  _DemoClient(this._server);

  final DemoServer _server;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _server._request(request);
}

class _DemoWire implements Wire {
  _DemoWire(this._server);

  final DemoServer _server;
  final _out = StreamController<String>();
  bool greeted = false;
  bool _closed = false;
  bool _broken = false;

  @override
  Stream<String> get frames => _out.stream;

  @override
  int? get closeCode => _broken ? 1006 : (_closed ? 1000 : null);

  @override
  void send(String text) {
    if (!_closed) _server._frame(this, text);
  }

  void add(Map<String, Object?> frame) {
    if (!_closed && !_server.silent) _out.add(jsonEncode(frame));
  }

  void error(String code, String message, [Object? ref]) => add({
        't': 'error',
        'd': {'code': code, 'message': message, if (ref != null) 'ref': ref},
      });

  void end() {
    if (_closed) return;
    _closed = true;
    // Not awaited: with nobody listening it would never complete.
    unawaited(_out.close());
  }

  /// The network went from under it.
  void breakOff() {
    _broken = true;
    end();
  }

  @override
  Future<void> close() async {
    end();
    _server._closed(this);
  }
}
