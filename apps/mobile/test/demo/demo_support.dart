/// What the demo tests share: a server with a short second, its socket read
/// frame by frame, and a client that notes what was asked.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/demo/demo_server.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/wire.dart';

final noon = DateTime(2026, 12, 27, 14);

/// One second of the demo.
const second = Duration(milliseconds: 4);

DemoServer demoServer({DemoMemory? memory, Duration pace = second}) =>
    DemoServer(now: () => noon, pace: pace, memory: memory);

class NotingClient extends http.BaseClient {
  NotingClient(this.inner);

  final http.Client inner;
  final asked = <({String method, Uri url, int status, String body})>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final answer = await inner.send(request);
    final bytes = await answer.stream.toBytes();
    asked.add((
      method: request.method,
      url: request.url,
      status: answer.statusCode,
      body: request.url.path.startsWith('/media/') ? '' : utf8.decode(bytes),
    ));
    return http.StreamedResponse(Stream.value(bytes), answer.statusCode,
        contentLength: answer.contentLength, request: request);
  }
}

/// A client of the app's own, signed in to [server].
Future<ApiClient> signedIn(DemoServer server, {http.Client? through}) async {
  final api = ApiClient(baseUrl: 'https://$demoHost', client: through ?? server.client);
  await api.requestOtp('owner@example.com');
  final result = await api.verifyOtp(
    email: 'owner@example.com',
    code: demoCode,
    deviceId: demoId(0x999),
  );
  api
    ..accessToken = result.tokens.accessToken
    ..refreshToken = result.tokens.refreshToken;
  return api;
}

class Socket {
  Socket._(this.wire) {
    _listening = wire.frames.listen((text) {
      seen.add(jsonDecode(text) as Map<String, dynamic>);
      for (final waiter in _waiting.toList()) {
        waiter();
      }
    });
  }

  final Wire wire;
  late final StreamSubscription<String> _listening;
  final seen = <Map<String, dynamic>>[];
  final _waiting = <void Function()>{};

  static Future<Socket> open(DemoServer server, {String token = 'demo-access-1'}) async {
    final socket = Socket._(await server.open(Uri.parse('wss://$demoHost/ws')));
    socket.send('hello', {'v': 1, 'token': token, 'platform': 'android'});
    await socket.next('ready');
    return socket;
  }

  void send(String type, Map<String, Object?> data) =>
      wire.send(jsonEncode({'t': type, 'd': data}));

  /// The first frame of [type] that [where] takes, waiting for it if need be.
  Future<Map<String, dynamic>> next(
    String type, [
    bool Function(Map<String, dynamic> data)? where,
  ]) {
    Map<String, dynamic>? find() {
      for (final frame in seen) {
        final data = frame['d'] as Map<String, dynamic>;
        if (frame['t'] == type && (where == null || where(data))) return data;
      }
      return null;
    }

    final found = find();
    if (found != null) return Future.value(found);
    final done = Completer<Map<String, dynamic>>();
    late final void Function() look;
    look = () {
      final data = find();
      if (data == null) return;
      _waiting.remove(look);
      done.complete(data);
    };
    _waiting.add(look);
    return done.future.timeout(const Duration(seconds: 10),
        onTimeout: () => throw StateError('no "$type" frame; seen: ${types()}'));
  }

  List<String> types() => [for (final frame in seen) frame['t'] as String];

  Future<Map<String, dynamic>> say(String chat, String clientId, String text) {
    send('send', {
      'chat_id': demoChatIds[chat],
      'client_id': clientId,
      'payload': {'type': 'text', 'text': text},
    });
    return Future.any([
      next('sent', (d) => d['client_id'] == clientId),
      next('error', (d) => d['ref'] == clientId),
    ]);
  }

  Future<void> close() async {
    await wire.close();
    await _listening.cancel();
  }
}
