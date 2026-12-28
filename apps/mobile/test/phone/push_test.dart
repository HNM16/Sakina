import 'dart:io';
import 'dart:ui' show Locale;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/push_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final asked = <MethodCall>[];

  /// The line whose press opened the app, as the plugin tells of it.
  String? launched;

  setUpAll(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });
  tearDownAll(() => debugDefaultTargetPlatformOverride = null);

  setUp(() {
    asked.clear();
    launched = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      asked.add(call);
      return switch (call.method) {
        'initialize' => true,
        'getNotificationAppLaunchDetails' when launched != null => {
            'notificationLaunchedApp': true,
            'notificationResponse': {'notificationResponseType': 0, 'payload': launched},
          },
        _ => null,
      };
    });
  });

  List<Map<Object?, Object?>> calls(String method) => [
        for (final call in asked)
          if (call.method == method) call.arguments as Map<Object?, Object?>,
      ];

  String words(String language, String key) => L10n(Locale(language)).t(key);

  test('a build with no Firebase file says false and does not throw', () async {
    expect(await PushService.prepare(), isFalse);
  });

  test('there are three kinds, named in the person’s language and again when it '
      'changes, and the one before them is taken away', () async {
    var language = 'ru';
    final push = PushService(
      api: ApiClient(baseUrl: 'https://server.invalid'),
      onMessageForChat: (_) {},
      language: () => language,
    );

    await push.languageChanged();
    await push.languageChanged();
    expect(calls('createNotificationChannel'), hasLength(3));
    expect(
      [for (final call in asked) if (call.method == 'deleteNotificationChannel') call.arguments],
      ['sakina_messages'],
    );

    language = 'tg';
    push.didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future<void>.delayed(Duration.zero);

    final named = calls('createNotificationChannel');
    expect(named, hasLength(6));
    expect({for (final kind in named) kind['id']},
        {'sakina_people', 'sakina_groups', 'sakina_channels'});
    const keys = ['you.notify.personal', 'you.notify.groups', 'you.notify.channels'];
    expect([for (final kind in named) kind['name']], [
      for (final key in keys) words('ru', key),
      for (final key in keys) words('tg', key),
    ]);
    expect(named.last['description'], words('tg', 'app.push_channel_about'));
    push.dispose();
  });

  test('a push the system has already shown is not shown a second time',
      () async {
    SharedPreferences.setMockInitialValues({});
    await firebaseBackgroundHandler(const RemoteMessage(
      notification: RemoteNotification(title: 'Sakina', body: 'New message'),
      data: {'chat_id': 'c1'},
    ));
    expect(calls('show'), isEmpty);
  });

  test('a push with data only is shown in the saved language, else the '
      'phone’s, else Russian, and carries nothing from the message', () async {
    final phone = TestWidgetsFlutterBinding.instance.platformDispatcher;
    addTearDown(phone.clearLocalesTestValue);
    Future<Map<Object?, Object?>> arrive(Map<String, Object> saved) async {
      asked.clear();
      SharedPreferences.resetStatic();
      SharedPreferences.setMockInitialValues(saved);
      await firebaseBackgroundHandler(const RemoteMessage(
        data: {'chat_id': 'c1', 'text': 'never to be shown'},
      ));
      return calls('show').single;
    }

    var shown = await arrive({'language': 'en'});
    expect(shown['title'], words('en', 'arrival.app_name'));
    expect(shown['body'], words('en', 'push_new_message'));
    final android = shown['platformSpecifics']! as Map<Object?, Object?>;
    expect(android['channelId'], 'sakina_people');
    expect(android['channelName'], words('en', 'you.notify.personal'));
    expect(android['icon'], 'ic_notification');
    expect(android['tag'], 'c1');
    expect(shown['payload'], 'c1');
    final id = shown['id'];

    // Nothing chosen in the app: the phone's own language, as the app does.
    phone.localesTestValue = const [Locale('tg')];
    shown = await arrive({});
    expect(shown['body'], words('tg', 'push_new_message'));
    expect(shown['id'], id, reason: 'one line for the chat');
    phone.localesTestValue = const [Locale('de')];
    shown = await arrive({});
    expect(shown['body'], words('ru', 'push_new_message'));
    expect(shown.toString(), isNot(contains('never to be shown')));
  });

  test('a data push takes the kind of its chat from the store', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final folder = await Directory.systemTemp.createTemp('sakina_push');
    addTearDown(() => folder.delete(recursive: true));
    await databaseFactory.setDatabasesPath(folder.path);
    final store = await LocalStore.open();
    addTearDown(store.close);
    await store.takeList(const [
      ChatSummary(id: 'g', kind: 'group', lastSeq: 0, readUpToSeq: 0, members: [], title: 'Семья'),
      ChatSummary(id: 'n', kind: 'channel', lastSeq: 0, readUpToSeq: 0, members: [], title: 'Новости'),
    ], selfId: 'me');
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({'language': 'tg'});

    for (final (chat, channel, body) in [
      ('g', 'sakina_groups', 'push_new_message_group'),
      ('n', 'sakina_channels', 'push_new_message'),
      ('unknown', 'sakina_people', 'push_new_message'),
    ]) {
      asked.clear();
      await firebaseBackgroundHandler(RemoteMessage(data: {'chat_id': chat}));
      final shown = calls('show').single;
      expect((shown['platformSpecifics']! as Map)['channelId'], channel);
      expect(shown['body'], words('tg', body));
      expect(shown.toString(), isNot(contains('Семья')));
    }
  });

  test('a push with no chat shows nothing', () async {
    SharedPreferences.setMockInitialValues({});
    await firebaseBackgroundHandler(
      const RemoteMessage(data: {'type': 'other'}),
    );
    expect(asked, isEmpty);
  });

  // Google's two plugins answer over their own channels; here a list stands in
  // for the phone behind them.
  group('what the phone allows', () {
    const messaging = MethodChannel('plugins.flutter.io/firebase_messaging');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    // The plugin's numbers.
    const undecided = -1, refused = 0, allowed = 1;
    late int phone;
    late int afterAsking;
    late int questions;
    late List<http.Request> told;
    late bool serverAnswers;
    Map<String, Object?>? opener;

    PushService service() {
      final push = PushService(
        api: ApiClient(
          baseUrl: 'https://server.invalid',
          client: MockClient((request) async {
            told.add(request);
            return serverAnswers
                ? http.Response('{"ok":true}', 200)
                : http.Response('{"error":"unavailable"}', 503);
          }),
        ),
        onMessageForChat: (_) {},
        language: () => 'ru',
      );
      addTearDown(push.dispose);
      return push;
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      phone = undecided;
      afterAsking = allowed;
      questions = 0;
      told = [];
      serverAnswers = true;
      opener = null;
      messenger.setMockMessageHandler(
        'dev.flutter.pigeon.firebase_core_platform_interface.FirebaseCoreHostApi.initializeCore',
        (_) async => const _CoreCodec().encodeMessage([
          [const _TheApp()],
        ]),
      );
      messenger.setMockMethodCallHandler(messaging, (call) async {
        switch (call.method) {
          case 'Messaging#getNotificationSettings':
            return {'authorizationStatus': phone};
          case 'Messaging#requestPermission':
            questions++;
            phone = afterAsking;
            return {'authorizationStatus': phone};
          case 'Messaging#getToken':
            return {'token': 'the-token'};
          case 'Messaging#getInitialMessage':
            return opener;
          default:
            return null;
        }
      });
    });

    test('nobody is asked at the start, and the server is told only after '
        'somebody said yes', () async {
      final push = service();
      await push.start('device');
      expect(push.state, AlertsState.notAsked);
      expect(questions, 0);
      expect(told, isEmpty);

      var changes = 0;
      push.addListener(() => changes++);
      expect(await push.ask(), AlertsState.on);
      expect(questions, 1);
      expect(changes, 1);
      expect(told, hasLength(1));
      expect(told.single.body, contains('the-token'));

      await push.refresh();
      expect(told, hasLength(1), reason: 'the server knows');
    });

    test('somebody who said no is told that only the phone changes it, and a '
        'change there is seen on coming back', () async {
      afterAsking = refused;
      final push = service();
      await push.start('device');
      expect(await push.ask(), AlertsState.denied);
      expect(told, isEmpty);

      phone = allowed;
      await push.refresh();
      expect(push.state, AlertsState.on);
      expect(told, hasLength(1));
    });

    test('turned off here they stay off at the next start, and turn on again', () async {
      phone = allowed;
      var push = service();
      await push.start('device');
      expect(push.state, AlertsState.on);

      told.clear();
      await push.turnOff();
      expect(push.state, AlertsState.off);
      expect(told, hasLength(1));

      told.clear();
      push = service();
      await push.start('device');
      expect(push.state, AlertsState.off);
      expect(told, isEmpty);

      await push.turnOn();
      expect(push.state, AlertsState.on);
      expect(told, hasLength(1));
      expect(questions, 0, reason: 'the phone allows it already');
    });

    test('turned off in the phone’s settings after they were on is refused', () async {
      phone = allowed;
      final push = service();
      await push.start('device');
      phone = refused;
      await push.refresh();
      expect(push.state, AlertsState.denied);
    });

    test('they are not said to be off when the server was not told', () async {
      phone = allowed;
      final push = service();
      await push.start('device');
      serverAnswers = false;
      await expectLater(push.turnOff(), throwsA(isA<ApiException>()));
      expect(push.state, AlertsState.on);
    });

    test('the chat of the alert that opened the app is given once', () async {
      opener = {
        'data': {'chat_id': 'chat-1'},
      };
      final push = service();
      await push.start('device');
      expect(push.takeOpened(), 'chat-1');
      expect(push.takeOpened(), isNull);
    });

    test('a line of our own that opened the app gives its chat', () async {
      launched = 'chat-9';
      final push = service();
      await push.start('device');
      expect(push.takeOpened(), 'chat-9');
    });

    test('an alert about a new sign-in leads to the devices', () async {
      opener = {
        'data': {'type': 'new_sign_in', 'device_id': 'x'},
      };
      final push = service();
      await push.start('device');
      expect(push.takeOpened(), isNull);
      expect(push.takeOpenedDevices(), isTrue);
      expect(push.takeOpenedDevices(), isFalse);

      var opened = 0;
      push.onOpenDevices = () => opened++;
      await messenger.handlePlatformMessage(
        messaging.name,
        messaging.codec.encodeMethodCall(const MethodCall('Messaging#onMessageOpenedApp', {
          'data': {'type': 'new_sign_in', 'device_id': 'y'},
        })),
        (_) {},
      );
      await pumpEventQueue();
      expect(opened, 1);
    });

    test('signing out takes the lines of this person away', () async {
      phone = allowed;
      final push = service();
      await push.start('device');
      asked.clear();
      await push.stop();
      expect([for (final call in asked) call.method], contains('cancelAll'));
    });

    test('a tapped alert reaches the app, or waits for it', () async {
      final push = service();
      await push.start('device');
      Future<void> tap(String chatId) => messenger.handlePlatformMessage(
            messaging.name,
            messaging.codec.encodeMethodCall(MethodCall('Messaging#onMessageOpenedApp', {
              'data': {'chat_id': chatId},
            })),
            (_) {},
          );
      await tap('chat-1');
      await pumpEventQueue();
      expect(push.takeOpened(), 'chat-1');

      final opened = <String>[];
      push.onOpenChat = opened.add;
      await tap('chat-2');
      await pumpEventQueue();
      expect(opened, ['chat-2']);
      expect(push.takeOpened(), isNull);
    });
  });
}

/// The one app of Firebase, as its plugin writes it over its channel.
class _TheApp {
  const _TheApp();
}

class _Options {
  const _Options();
}

class _CoreCodec extends StandardMessageCodec {
  const _CoreCodec();

  @override
  void writeValue(WriteBuffer buffer, Object? value) {
    if (value is _TheApp) {
      buffer.putUint8(130);
      writeValue(buffer, ['[DEFAULT]', const _Options(), null, <String, Object?>{}]);
    } else if (value is _Options) {
      buffer.putUint8(129);
      writeValue(buffer, ['key', 'app', 'sender', 'project', ...List<Object?>.filled(10, null)]);
    } else {
      super.writeValue(buffer, value);
    }
  }
}
