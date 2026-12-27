import 'dart:ui' show Locale;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/push_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final asked = <MethodCall>[];

  setUpAll(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
  });
  tearDownAll(() => debugDefaultTargetPlatformOverride = null);

  setUp(() {
    asked.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      asked.add(call);
      return call.method == 'initialize' ? true : null;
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

  test('the channel is named in the person’s language, and again when it '
      'changes', () async {
    var language = 'ru';
    final push = PushService(
      api: ApiClient(baseUrl: 'https://server.invalid'),
      onMessageForChat: (_) {},
      language: () => language,
    );

    await push.languageChanged();
    await push.languageChanged();
    expect(calls('createNotificationChannel'), hasLength(1));

    language = 'tg';
    push.didChangeAppLifecycleState(AppLifecycleState.paused);
    await Future<void>.delayed(Duration.zero);

    final named = calls('createNotificationChannel');
    expect(named, hasLength(2));
    expect(named.map((c) => c['id']).toSet(), {'sakina_messages'});
    expect(named[0]['name'], words('ru', 'app.push_channel'));
    expect(named[1]['name'], words('tg', 'app.push_channel'));
    expect(named[1]['description'], words('tg', 'app.push_channel_about'));
    expect(named[1]['name'], isNot('app.push_channel'));
    expect(named[1]['name'], isNot(named[0]['name']));
    await push.dispose();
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

  test('a push with data only is shown in the saved language, Russian when '
      'none is saved, and carries nothing from the message', () async {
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
    expect(android['channelName'], words('en', 'app.push_channel'));
    expect(android['icon'], 'ic_notification');
    expect(android['tag'], 'c1');

    shown = await arrive({});
    expect(shown['body'], words('ru', 'push_new_message'));
    expect(shown.toString(), isNot(contains('never to be shown')));
  });

  test('a push with no chat shows nothing', () async {
    SharedPreferences.setMockInitialValues({});
    await firebaseBackgroundHandler(
      const RemoteMessage(data: {'type': 'other'}),
    );
    expect(asked, isEmpty);
  });
}
