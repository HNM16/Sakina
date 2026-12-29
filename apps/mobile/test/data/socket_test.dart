// The connection: what it says first, how it waits, and when it stops.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/socket_client.dart';

import 'support.dart';

void socketTest(
  String description,
  Future<void> Function(WidgetTester tester, FakeServer server, SocketClient socket) body,
) {
  testWidgets(description, (tester) async {
    final server = FakeServer();
    final socket =
        SocketClient(wsUrl: 'wss://test/ws', open: server.open, locale: () => 'tg');
    try {
      await body(tester, server, socket);
    } finally {
      await socket.dispose();
    }
  });
}

void main() {
  socketTest('hello comes first, with the version, the token, the phone and the language',
      (tester, server, socket) async {
    final states = <SocketStatus>[];
    final listening = socket.connectionState.listen(states.add);
    await socket.connect(token: 'access', deviceId: 'device');
    await settle(tester);
    expect(server.heard.first, {
      't': 'hello',
      'd': {'v': 1, 'token': 'access', 'device_id': 'device', 'locale': 'tg'},
    });
    expect(states, [SocketStatus.connecting, SocketStatus.connected]);
    unawaited(listening.cancel());
  });

  test('the waits grow from one second to at most thirty', () {
    expect([for (final n in range(0, 7)) SocketClient.waitBefore(n, 0).inMilliseconds],
        [1000, 2000, 4000, 8000, 16000, 23077, 23077, 23077]);
    expect(SocketClient.waitBefore(0, 1), const Duration(milliseconds: 1300));
    expect(SocketClient.waitBefore(50, 1), const Duration(seconds: 30));
  });

  socketTest('tries again and again, and starts over after ready',
      (tester, server, socket) async {
    server.unreachable = true;
    await socket.connect(token: 'access', deviceId: 'device');
    await settle(tester, const Duration(minutes: 2));
    for (var i = 0; i < 12; i++) {
      await settle(tester, const Duration(seconds: 10));
    }
    expect(server.knocks, greaterThan(5));
    server.unreachable = false;
    await settle(tester, const Duration(seconds: 31));
    expect(socket.current, SocketStatus.connected);

    final knocks = server.knocks;
    server.wire.drop();
    await settle(tester);
    expect(socket.current, SocketStatus.disconnected);
    await settle(tester, const Duration(milliseconds: 1400));
    expect(server.knocks, knocks + 1);
    expect(socket.current, SocketStatus.connected);
  });

  socketTest('back in front, a waiting connection is tried at once',
      (tester, server, socket) async {
    server.unreachable = true;
    await socket.connect(token: 'access', deviceId: 'device');
    await settle(tester);
    server.unreachable = false;
    expect(socket.current, SocketStatus.disconnected);
    socket.wake();
    await settle(tester);
    expect(socket.current, SocketStatus.connected);
  });

  socketTest('back in front, an open connection has five seconds to answer',
      (tester, server, socket) async {
    await socket.connect(token: 'access', deviceId: 'device');
    await settle(tester);
    socket.wake();
    await settle(tester, const Duration(seconds: 6));
    expect(server.wires, hasLength(1));

    server.onFrame = (wire, kind, data) => wire == server.wires.first;
    socket.wake();
    await settle(tester, const Duration(seconds: 5));
    expect(socket.current, SocketStatus.disconnected);
    await settle(tester, const Duration(milliseconds: 1400));
    expect(server.wires, hasLength(2));
    expect(socket.current, SocketStatus.connected);
  });

  socketTest('an open connection that says nothing more is replaced by a new one',
      (tester, server, socket) async {
    await socket.connect(token: 'access', deviceId: 'device');
    await settle(tester);
    // Every ping is answered, and the connection stays.
    for (var i = 0; i < 5; i++) {
      await settle(tester, SocketClient.pingEvery);
    }
    expect(server.wires, hasLength(1));

    server.onFrame = (wire, kind, data) => wire == server.wires.first;
    await settle(tester, SocketClient.pingEvery);
    expect(socket.current, SocketStatus.connected);
    await settle(tester, SocketClient.pingEvery);
    expect(socket.current, SocketStatus.disconnected);
    await settle(tester, const Duration(milliseconds: 1400));
    expect(server.wires, hasLength(2));
    expect(socket.current, SocketStatus.connected);
  });

  socketTest('a connection that is never opened is given up after twenty seconds',
      (tester, server, socket) async {
    server.silent = true;
    unawaited(socket.connect(token: 'access', deviceId: 'device'));
    await settle(tester, const Duration(seconds: 19));
    expect(socket.current, SocketStatus.connecting);
    server.silent = false;
    await settle(tester, const Duration(seconds: 1));
    expect(socket.current, SocketStatus.disconnected);
    await settle(tester, const Duration(seconds: 2));
    expect(socket.current, SocketStatus.connected);
  });

  socketTest('a refused token is replaced once and the new one is said',
      (tester, server, socket) async {
    server.onFrame = (wire, kind, data) {
      if (kind != 'hello' || data['token'] == 'fresh') return false;
      wire
        ..say('error', {'code': 'unauthorized', 'message': ''})
        ..drop();
      return true;
    };
    var asked = 0;
    socket.onUnauthorized = () async {
      asked += 1;
      await socket.updateToken('fresh');
    };
    await socket.connect(token: 'old', deviceId: 'device');
    await settle(tester);
    expect(asked, 1);
    expect(socket.current, SocketStatus.connected);
    expect([for (final hello in server.frames('hello')) hello['token']], ['old', 'fresh']);
  });

  socketTest('update_required ends the reconnects', (tester, server, socket) async {
    server.onFrame = (wire, kind, data) {
      wire
        ..say('error', {'code': 'update_required', 'message': ''})
        ..drop();
      return true;
    };
    await socket.connect(token: 'access', deviceId: 'device');
    await settle(tester);
    expect(socket.current, SocketStatus.mustUpdate);
    socket
      ..wake()
      ..reopen();
    await socket.updateToken('fresh');
    await settle(tester, const Duration(minutes: 10));
    expect(server.knocks, 1);
    expect(socket.current, SocketStatus.mustUpdate);
  });

  socketTest('nothing is kept for later', (tester, server, socket) async {
    server.unreachable = true;
    await socket.connect(token: 'access', deviceId: 'device');
    await settle(tester);
    expect(socket.send({'t': 'send', 'd': <String, dynamic>{}}), isFalse);
    server.unreachable = false;
    await settle(tester, const Duration(seconds: 2));
    expect(socket.current, SocketStatus.connected);
    expect(server.frames('send'), isEmpty);
  });
}
