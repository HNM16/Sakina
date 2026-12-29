// The line over the chats: which of the two is wrong, the phone's network or
// our server, and since when.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/network.dart';
import 'package:sakina/src/socket_client.dart';

import 'support.dart';

void main() {
  useTestDatabases();

  FakeServer withChat() => FakeServer()
    ..chats = [chat('c1', lastSeq: 1, read: 1, last: message(1))]
    ..history['c1'] = [message(1)];

  dataTest('no network is said at once, and our server only after a try over the new one failed',
      (tester) async {
    final server = withChat();
    final network = PhoneNetwork.silent(NetworkKind.wifi);
    final phone = await TestPhone.start(tester, server, network: network);
    final repository = phone.repository;
    expect(repository.line, LineState.fine);

    server.unreachable = true;
    server.wire.drop();
    network.heard('none');
    await settle(tester);
    expect(repository.line, LineState.noInternet);
    // It stands while the app tries in vain.
    await settle(tester, const Duration(minutes: 1));
    expect(repository.line, LineState.noInternet);

    final knocks = server.knocks;
    network.heard('mobile');
    await settle(tester);
    expect(repository.line, LineState.noInternet, reason: 'nothing was tried yet');
    expect(server.knocks, knocks);
    await settle(tester, const Duration(milliseconds: 1990));
    expect(server.knocks, knocks, reason: 'a second, and the random part of one');
    await settle(tester, const Duration(milliseconds: 20));
    expect(server.knocks, knocks + 1);
    expect(repository.line, LineState.noServer);

    server.unreachable = false;
    await settle(tester, const Duration(minutes: 1));
    expect(repository.connection, SocketStatus.connected);
    expect(repository.line, LineState.fine);
  });

  dataTest('the line goes only when the phone is really connected again', (tester) async {
    final server = withChat();
    final network = PhoneNetwork.silent(NetworkKind.wifi);
    final phone = await TestPhone.start(tester, server, network: network);
    // The socket does not notice that the network went.
    network.heard('none');
    await settle(tester);
    expect(phone.repository.connection, SocketStatus.connected);
    expect(phone.repository.line, LineState.noInternet);

    server.silent = true;
    network.heard('wifi');
    await settle(tester);
    expect(phone.repository.line, LineState.noInternet);
    server.silent = false;
    await settle(tester, const Duration(seconds: 2));
    expect(phone.repository.line, LineState.fine);
  });

  dataTest('another Wi-Fi is tried too', (tester) async {
    final server = withChat();
    final network = PhoneNetwork.silent(NetworkKind.wifi);
    await TestPhone.start(tester, server, network: network);
    final pings = server.frames('ping').length;
    network.heard('wifi');
    await settle(tester, const Duration(seconds: 2));
    expect(server.frames('ping').length, pings + 1);
  });

  dataTest('a phone that says nothing of its network speaks of the internet', (tester) async {
    final server = withChat()..unreachable = true;
    final phone = await TestPhone.start(tester, server, network: PhoneNetwork.silent());
    expect(phone.repository.line, LineState.noInternet);
  });

  dataTest('since when it is so is known, also at the next start', (tester) async {
    final name = newDatabase();
    final server = withChat();
    final phone = await TestPhone.start(tester, server,
        database: name, network: PhoneNetwork.silent(NetworkKind.wifi));
    server.wire.drop();
    server.unreachable = true;
    await settle(tester);
    final at = phone.repository.updatedAt!;
    expect(DateTime.now().difference(at).inMinutes, 0);
    await settle(tester, const Duration(minutes: 5));
    expect(phone.repository.updatedAt, at);
    await phone.stop();

    final next = await TestPhone.start(tester, server, database: name);
    expect(next.repository.updatedAt!.millisecondsSinceEpoch, at.millisecondsSinceEpoch);
  });

  testWidgets('the words of the phone', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final asked = <String>[];
    messenger.setMockMethodCallHandler(const MethodChannel('sakina/network'), (call) async {
      asked.add(call.method);
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(const MethodChannel('sakina/network'), null));

    final network = PhoneNetwork();
    var told = 0;
    network.addListener(() => told += 1);
    await tester.pump();
    expect(asked, ['listen']);
    expect(network.kind, NetworkKind.unknown);

    Future<void> say(String word) => messenger.handlePlatformMessage(
        'sakina/network', const StandardMethodCodec().encodeSuccessEnvelope(word), (_) {});
    for (final (word, kind) in [
      ('wifi', NetworkKind.wifi),
      ('mobile', NetworkKind.mobile),
      ('none', NetworkKind.none),
      ('what', NetworkKind.unknown),
    ]) {
      await say(word);
      expect(network.kind, kind);
    }
    expect(told, 4);
    network.dispose();
  });
}
