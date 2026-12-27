/// Pictures of screens in the theme, to be looked at. Run by hand:
///
///     SAKINA_PICTURES=/some/folder flutter test test/look/pictures_test.dart
///
/// Without the variable nothing is run. Nothing is compared and nothing is
/// written into the repository. The screens are the app's own over the demo's
/// server in memory.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/main_demo.dart' as demo;
import 'package:sakina/src/demo/demo_app.dart';
import 'package:sakina/src/demo/demo_words.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/local_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'support.dart';

final _folder = Platform.environment['SAKINA_PICTURES'];
const _size = Size(375, 780);

Future<void> _pumpFor(WidgetTester tester, Duration time) async {
  for (var passed = Duration.zero;
      passed < time;
      passed += const Duration(milliseconds: 100)) {
    // Lets the disk answer, which a test's own clock does not move.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _picture(WidgetTester tester, String name) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(
      Offset.zero & view.flutterView.physicalSize,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$_folder/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> _tour(
  WidgetTester tester, {
  required String name,
  required Brightness brightness,
  String language = 'tg',
  Size size = _size,
  double text = 1,
}) async {
  await tester.runAsync(loadFonts);
  debugDisableShadows = false;
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = size * 2;
  addTearDown(tester.view.reset);
  tester.platformDispatcher
    ..localesTestValue = [Locale(language)]
    ..platformBrightnessTestValue = brightness
    ..textScaleFactorTestValue = text;
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final words = L10n(Locale(language));
  final endonym = {'ru': 'Русский', 'tg': 'Тоҷикӣ', 'en': 'English'};

  await tester.runAsync(() => LocalStore.open(name: demoDatabaseName));
  await demo.main();
  await _pumpFor(tester, const Duration(seconds: 1));
  // On a low screen with large text the button is below the fold.
  await tester.ensureVisible(find.text(demoWords['understood']![language]!));
  await _pumpFor(tester, const Duration(seconds: 1));
  await tester.tap(find.text(demoWords['understood']![language]!));
  await _pumpFor(tester, const Duration(seconds: 1));
  await tester.ensureVisible(find.text(endonym[language]!));
  await _pumpFor(tester, const Duration(seconds: 1));
  await tester.tap(find.text(endonym[language]!));
  await _pumpFor(tester, const Duration(seconds: 1));
  await tester.enterText(find.byType(TextField), 'owner@example.com');
  await tester.pump();
  await _pumpFor(tester, const Duration(seconds: 1));
  await _picture(tester, '$name-form');
  await tester.ensureVisible(find.byType(FilledButton));
  await tester.tap(find.byType(FilledButton));
  await _pumpFor(tester, const Duration(seconds: 1));
  await tester.ensureVisible(find.byType(FilledButton));
  await tester.tap(find.byType(FilledButton));
  await _pumpFor(tester, const Duration(seconds: 4));
  await _picture(tester, '$name-chats');

  await tester.tap(find.text(demoWords['frames']![language]!));
  await _pumpFor(tester, const Duration(seconds: 2));
  await _picture(tester, '$name-frames');
  await tester.binding.handlePopRoute();
  await _pumpFor(tester, const Duration(seconds: 2));

  await tester.tap(find.byKey(ValueKey(demoChatIds['ocha']!)));
  await _pumpFor(tester, const Duration(seconds: 3));
  await _picture(tester, '$name-chat');
  await tester.binding.handlePopRoute();
  await _pumpFor(tester, const Duration(seconds: 2));

  await tester.tap(find.byTooltip(words.t('conversations.new_chat')));
  await _pumpFor(tester, const Duration(seconds: 2));
  await _picture(tester, '$name-new');
  await tester.binding.handlePopRoute();
  await _pumpFor(tester, const Duration(seconds: 2));

  await tester.tap(find.text(words.t('kit.tab.profile')).last);
  await _pumpFor(tester, const Duration(seconds: 2));
  await _picture(tester, '$name-profile');

  final out = find.text(words.t('you.sign_out'));
  await tester.scrollUntilVisible(out, 200,
      scrollable: find.byType(Scrollable).last);
  await tester.tap(out);
  await _pumpFor(tester, const Duration(seconds: 2));
  await _picture(tester, '$name-dialog');

  await tester.pumpWidget(const SizedBox());
  await _pumpFor(tester, const Duration(seconds: 30));
  debugDisableShadows = true;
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

  final skip = _folder == null;

  testWidgets('night', (tester) async {
    await _tour(tester, name: 'night', brightness: Brightness.dark);
  }, skip: skip);

  testWidgets('day', (tester) async {
    await _tour(tester, name: 'day', brightness: Brightness.light);
  }, skip: skip);

  testWidgets('narrow, large text', (tester) async {
    await _tour(
      tester,
      name: 'narrow',
      brightness: Brightness.light,
      size: const Size(320, 640),
      text: 1.5,
    );
  }, skip: skip);

  testWidgets('iphone', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await _tour(
      tester,
      name: 'iphone',
      brightness: Brightness.dark,
      language: 'ru',
    );
    debugDefaultTargetPlatformOverride = null;
  }, skip: skip);
}
