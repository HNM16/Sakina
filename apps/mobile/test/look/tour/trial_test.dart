// The trial app as somebody meets it: its notice, the way in with a code that
// is filled in for them, the list, one chat, and the page about movement.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/main_demo.dart' as demo;
import 'package:sakina/src/demo/demo_app.dart';
import 'package:sakina/src/demo/demo_words.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../fonts.dart';
import '../../pictures.dart';
import 'phones.dart';

const _endonym = {'ru': 'Русский', 'tg': 'Тоҷикӣ', 'en': 'English'};

Future<void> _wait(WidgetTester tester, int seconds) async {
  for (var steps = seconds * 10; steps > 0; steps--) {
    // Lets the disk answer, which a test's own clock does not move.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await _wait(tester, 1);
  await tester.tap(what);
  await _wait(tester, 1);
}

void main() {
  late Directory folder;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('sakina_pictures');
    await databaseFactory.setDatabasesPath(folder.path);
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => folder.path,
    );
  });

  tearDown(() => folder.delete(recursive: true));

  for (final phone in phones) {
    testWidgets('the trial app on ${phone.name}', (tester) async {
      String said(String key) => demoWords[key]![phone.language]!;
      Future<void> shot(String state) async {
        await takePicture(tester, '${phone.name}/$state');
        await check(tester, phone, state);
      }

      await tester.runAsync(loadFonts);
      debugDisableShadows = false;
      debugDefaultTargetPlatformOverride = phone.platform;
      final edges = FakeViewPadding(
        top: phone.platform == TargetPlatform.iOS ? 40 : 48,
        bottom: phone.platform == TargetPlatform.iOS ? 0 : 48,
      );
      tester.view
        ..devicePixelRatio = 2
        ..padding = edges
        ..viewPadding = edges
        ..physicalSize = phone.size * 2;
      addTearDown(tester.view.reset);
      tester.platformDispatcher
        ..localesTestValue = [Locale(phone.language)]
        ..platformBrightnessTestValue = phone.night ? Brightness.dark : Brightness.light
        ..textScaleFactorTestValue = phone.text;
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      await tester.runAsync(() => LocalStore.open(name: demoDatabaseName));
      await demo.main();
      await _wait(tester, 1);
      await shot('trial.notice');
      await _tap(tester, find.text(said('understood')));
      await _tap(tester, find.text(_endonym[phone.language]!));
      await tester.enterText(find.byType(TextField), 'owner@example.com');
      await tester.pump();
      await _tap(tester, find.byType(SakinaButton).first);
      await shot('trial.code');
      await _tap(tester, find.byType(SakinaButton).first);
      await _wait(tester, 4);
      await shot('trial.chats');
      await tester.tap(find.byKey(ValueKey(demoChatIds['ocha']!)));
      await _wait(tester, 3);
      await shot('trial.chat');
      await tester.binding.handlePopRoute();
      await _wait(tester, 2);
      await tester.tap(find.byWidgetPredicate(
          (widget) => widget is SakinaPress && widget.label == said('frames')));
      await _wait(tester, 2);
      await shot('trial.movement');

      await tester.pumpWidget(const SizedBox());
      await _wait(tester, 30);
      debugDisableShadows = true;
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
