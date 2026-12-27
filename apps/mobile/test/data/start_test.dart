// Starting the app, signing out of it, and coming back.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sakina/main.dart';
import 'package:sakina/src/app_config.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/token_vault.dart';
import 'package:sakina/src/ui/auth/auth_screen.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

const _signedIn = (access: 'access', refresh: 'refresh');

/// One phone with the whole app on it.
class _Phone {
  _Phone(this.tester, this.server, {VaultTokens? tokens}) : vault = MemoryTokenVault(tokens);

  final WidgetTester tester;
  final FakeServer server;
  final MemoryTokenVault vault;
  final String database = newDatabase();
  late final LocalStore store;
  late final Directory cache;

  /// Puts [chats] and [unsent] messages of c1 on the phone, and a file in each
  /// of the two caches.
  Future<void> prepare({
    String? owner,
    List<Json> chats = const [],
    List<String> unsent = const [],
  }) async {
    SharedPreferences.setMockInitialValues({
      'device_id': 'device',
      'language': 'ru',
      if (owner != null) 'user_id': owner,
      if (owner != null) 'display_name': 'Ман',
    });
    await tester.runAsync(() async {
      cache = await Directory.systemTemp.createTemp('sakina_cache');
      for (final folder in ['media', 'photos']) {
        final file = File(p.join(cache.path, folder, 'one.jpg'));
        await file.create(recursive: true);
        await file.writeAsString('a picture');
      }
      // Left open: the app opens the same one.
      store = await LocalStore.open(name: database);
      if (owner != null) await store.claim(owner);
      await store.takeList(
        [for (final chat in chats) ChatSummary.fromJson(chat)],
        selfId: owner ?? me,
      );
      for (final id in unsent) {
        await store.putOutgoing(Message(
          clientId: id,
          chatId: 'c1',
          senderId: owner ?? me,
          payload: {'type': 'text', 'text': id},
          createdAt: DateTime.now(),
          state: MessageState.pending,
        ));
      }
    });
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => cache.path,
    );
    addTearDown(() => cache.delete(recursive: true));
    // The clock of this test, before anything that moves reads it.
    await tester.pumpWidget(const SizedBox());
  }

  Future<void> start({
    Introduce? introduce,
  }) =>
      runSakina(AppConfig(
        apiUrl: 'https://test',
        wsUrl: 'wss://test/ws',
        httpClient: server.client,
        openWire: server.open,
        vault: vault,
        databaseName: database,
        push: false,
        introduce: introduce,
      ));

  /// Also waits for what touches files, which takes real time.
  Future<void> pass([Duration time = Duration.zero]) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump();
    }
    if (time == Duration.zero) return;
    await tester.pump(time);
    await pass();
  }

  SectionScope get scope => tester.widget<SakinaShell>(find.byType(SakinaShell)).scope;
  AuthScreen get auth => tester.widget<AuthScreen>(find.byType(AuthScreen));

  /// What the sign-in page does once the code was right.
  Future<void> signIn(String userId) async {
    final page = auth;
    await page.session.save(
      accessToken: 'access-of-$userId',
      refreshToken: 'refresh-of-$userId',
      user: PublicUser(id: userId, displayName: 'Name of $userId'),
    );
    page.onSignedIn();
    await pass(const Duration(seconds: 1));
  }

  List<String> filesLeft() => [
        for (final entry in cache.listSync(recursive: true))
          if (entry is File) p.basename(entry.path),
      ];

  /// Puts the app away and lets what it had begun come to its end.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
  }
}

void main() {
  useTestDatabases();

  final shell = find.byType(SakinaShell);
  final auth = find.byType(AuthScreen);

  testWidgets('a signed-in person sees their chats in the first frame, with no answer from anybody',
      (tester) async {
    final phone = _Phone(tester, FakeServer()..silent = true, tokens: _signedIn);
    await phone.prepare(
      owner: me,
      chats: [chat('c1', kind: 'group', title: 'Оила', lastSeq: 2, last: message(2))],
    );

    await phone.start();
    await tester.pump();
    expect(shell, findsOneWidget);
    expect(auth, findsNothing);
    expect(phone.scope.repository.chats.single.title, 'Оила');
    expect(find.text('Оила'), findsWidgets);

    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(seconds: 1));
      expect(shell, findsOneWidget);
      expect(auth, findsNothing);
    }
    await phone.close();
  });

  testWidgets('a signed-in person with an empty phone sees that the list is on its way',
      (tester) async {
    final phone = _Phone(tester, FakeServer()..silent = true, tokens: _signedIn);
    await phone.prepare(owner: me);
    await phone.start();
    await tester.pump();
    expect(shell, findsOneWidget);
    expect(phone.scope.repository.loading, isTrue);
    await phone.close();
  });

  testWidgets('anybody else sees the sign-in page and not the shell', (tester) async {
    final phone = _Phone(tester, FakeServer());
    await phone.prepare();
    await phone.start();
    await tester.pump();
    expect(auth, findsOneWidget);
    expect(shell, findsNothing);
    expect(phone.auth.ended, isNull);
    expect(phone.server.knocks, 0);
    await phone.close();
  });

  testWidgets('the very first screen can be wrapped', (tester) async {
    final phone = _Phone(tester, FakeServer());
    await phone.prepare();
    await phone.start(
      introduce: (context, first, _) => Column(
        children: [const Text('a word before'), Expanded(child: first)],
      ),
    );
    await tester.pump();
    expect(find.text('a word before'), findsOneWidget);
    expect(auth, findsOneWidget);
    await phone.close();
  });

  for (final (name, heard, set) in <(String, bool, void Function(FakeServer server))>[
    ('and the server hears of it', true, (_) {}),
    (
      'also when the server refuses',
      true,
      (server) => server.onRequest = (_) => refusal(401, 'unauthorized'),
    ),
    (
      'also when the server wants less of it',
      false,
      (server) => server.onRequest = (_) => refusal(429, 'rate_limited'),
    ),
    (
      'also when the server is in trouble',
      false,
      (server) => server.onRequest = (_) => refusal(500, 'internal'),
    ),
    ('also when there is no connection', false, (server) => server.unreachable = true),
    ('also when nobody answers', false, (server) => server.silent = true),
  ]) {
    testWidgets('signing out empties the phone, $name', (tester) async {
      final phone = _Phone(tester, FakeServer(), tokens: _signedIn);
      final chats = [chat('c1', lastSeq: 2, last: message(2))];
      phone.server.chats = chats;
      await phone.prepare(owner: me, chats: chats);
      await phone.start();
      await phone.pass(const Duration(seconds: 1));
      expect(phone.scope.repository.chats, hasLength(1));

      // Somewhere deeper, on top of the shell.
      unawaited(Navigator.of(tester.element(shell)).push<void>(
        MaterialPageRoute(builder: (_) => const Text('a page above')),
      ));
      await phone.pass(const Duration(seconds: 1));
      expect(find.text('a page above'), findsOneWidget);

      set(phone.server);
      tester
          .widget<SakinaShell>(find.byType(SakinaShell, skipOffstage: false))
          .scope
          .onSignOut();
      // Each of the two requests has five seconds.
      await phone.pass(const Duration(seconds: 5));
      await phone.pass(const Duration(seconds: 5));
      await phone.pass(const Duration(seconds: 1));

      expect(auth, findsOneWidget);
      expect(shell, findsNothing);
      expect(find.text('a page above'), findsNothing);
      expect(phone.auth.ended, isNull);

      final asked = phone.server.asked('POST', '/v1/auth/logout');
      expect(jsonDecode(asked.single.body), {'refresh_token': 'refresh'});
      expect(phone.server.asked('DELETE', '/v1/devices/push-token'), hasLength(1));

      expect(await phone.store.countRows(),
          {'chats': 0, 'messages': 0, 'people': 0, 'facts': 0});
      expect(await phone.vault.read(), isNull);
      expect(await phone.vault.readGoodbye(), heard ? isNull : 'refresh');
      expect(phone.filesLeft(), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'device_id', 'language'});
      await phone.close();
    });
  }

  testWidgets('a sign-out the server did not hear of is said when the app comes back',
      (tester) async {
    final phone = _Phone(tester, FakeServer());
    await phone.prepare();
    await phone.vault.writeGoodbye('old');
    phone.server.unreachable = true;
    await phone.start();
    await phone.pass(const Duration(seconds: 1));
    expect(phone.server.asked('POST', '/v1/auth/logout'), hasLength(1));
    expect(await phone.vault.readGoodbye(), 'old');

    phone.server.unreachable = false;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await phone.pass(const Duration(seconds: 1));
    final asked = phone.server.asked('POST', '/v1/auth/logout');
    expect(asked, hasLength(2));
    expect(jsonDecode(asked.last.body), {'refresh_token': 'old'});
    expect(await phone.vault.readGoodbye(), isNull);
    await phone.close();
  });

  testWidgets('and not when somebody has signed in here since', (tester) async {
    final phone = _Phone(tester, FakeServer()..unreachable = true);
    await phone.prepare();
    await phone.vault.writeGoodbye('old');
    await phone.start();
    await phone.pass(const Duration(seconds: 1));
    phone.server.unreachable = false;
    await phone.signIn(me);
    expect(await phone.vault.readGoodbye(), isNull);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await phone.pass(const Duration(seconds: 1));
    expect(phone.server.asked('POST', '/v1/auth/logout'), hasLength(1));
    await phone.close();
  });

  group('When the server ends the sign-in', () {
    /// A phone with one message that did not get out, whose sign-in was ended
    /// from another one.
    Future<_Phone> endedPhone(WidgetTester tester) async {
      final server = FakeServer()
        ..chats = [chat('c1', lastSeq: 2, last: message(2))]
        ..onRequest = (request) {
          if (request.url.path != '/v1/auth/refresh') return null;
          return refusal(401, 'unauthorized', {
            'reason': 'other_device',
            'at': 1754553600000,
            'device_name': 'Redmi A3',
          });
        }
        ..onFrame = (wire, kind, data) {
          if (kind != 'hello' || data['token'] != 'access') return false;
          wire
            ..say('error', {'code': 'unauthorized', 'message': ''})
            ..drop();
          return true;
        };
      final phone = _Phone(tester, server, tokens: _signedIn);
      await phone.prepare(owner: me, chats: server.chats, unsent: ['waits']);
      await phone.start();
      await tester.pump();
      await phone.pass(const Duration(seconds: 1));
      return phone;
    }

    testWidgets('the sign-in page says why, and what did not get out is kept', (tester) async {
      final phone = await endedPhone(tester);
      expect(auth, findsOneWidget);
      expect(shell, findsNothing);
      expect(phone.auth.ended?.reason, 'other_device');
      expect(phone.auth.ended?.deviceName, 'Redmi A3');
      expect(await phone.vault.read(), isNull);
      expect(phone.filesLeft(), isEmpty);
      final rows = await phone.store.countRows();
      expect(rows['messages'], 1);
      expect(rows['chats'], 0);
      expect(phone.server.asked('POST', '/v1/auth/refresh'), hasLength(1));
      await phone.close();
    });

    testWidgets('it goes out when the same person signs in again', (tester) async {
      final phone = await endedPhone(tester);
      await phone.signIn(me);
      expect(shell, findsOneWidget);
      expect(auth, findsNothing);
      expect([for (final send in phone.server.frames('send')) send['client_id']], ['waits']);
      expect(await phone.scope.repository.unsentCount(), 0);
      await phone.close();
    });

    testWidgets('another person starts with an empty phone', (tester) async {
      final phone = await endedPhone(tester);
      phone.server.chats = [];
      await phone.signIn('somebody');
      expect(shell, findsOneWidget);
      expect(phone.server.frames('send'), isEmpty);
      expect(await phone.scope.repository.unsentCount(), 0);
      expect((await phone.store.countRows())['messages'], 0);
      await phone.close();
    });
  });

  testWidgets('another language is said to the server at once', (tester) async {
    final phone = _Phone(tester, FakeServer(), tokens: _signedIn);
    await phone.prepare(owner: me);
    await phone.start();
    await phone.pass(const Duration(seconds: 1));
    await phone.scope.onLanguageChanged('tg');
    await phone.pass(const Duration(seconds: 1));
    expect([for (final hello in phone.server.frames('hello')) hello['locale']], ['ru', 'tg']);
    await phone.close();
  });

  testWidgets('the text size a person picks is the size of the whole app', (tester) async {
    final phone = _Phone(tester, FakeServer(), tokens: _signedIn);
    await phone.prepare(owner: me);
    await phone.start();
    await phone.pass(const Duration(seconds: 1));
    await phone.scope.onTextSizeChanged(1.4);
    await tester.pump();
    expect(phone.scope.textSize, 1.4);
    expect(MediaQuery.textScalerOf(tester.element(shell)).scale(10), 14);
    await phone.close();
  });

  testWidgets('an app that comes back to the front tries its connection', (tester) async {
    final phone = _Phone(tester, FakeServer()..unreachable = true, tokens: _signedIn);
    await phone.prepare(owner: me);
    await phone.start();
    await phone.pass();
    final knocks = phone.server.knocks;
    expect(knocks, greaterThan(0));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await phone.pass();
    expect(phone.server.knocks, knocks + 1);
    await phone.close();
  });

  testWidgets('a list that could not come is asked for again', (tester) async {
    final phone = _Phone(tester, FakeServer()..unreachable = true, tokens: _signedIn);
    await phone.prepare(owner: me);
    await phone.start();
    await phone.pass();
    final ChatRepository repository = phone.scope.repository;
    expect(repository.firstLoadFailed, isTrue);
    phone.server
      ..unreachable = false
      ..chats = [chat('c1', kind: 'group', title: 'Оила')];
    await repository.resync();
    await phone.pass(const Duration(seconds: 1));
    expect(repository.firstLoadFailed, isFalse);
    expect(find.text('Оила'), findsWidgets);
    await phone.close();
  });
}
