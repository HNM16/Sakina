/// The demo as somebody meets it: started by `main_demo.dart`, with the real
/// app above the server in memory and a real database under it.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/main_demo.dart' as demo;
import 'package:sakina/src/demo/demo_app.dart';
import 'package:sakina/src/demo/demo_notice.dart';
import 'package:sakina/src/demo/demo_words.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/demo/frame_counter.dart';
import 'package:sakina/src/demo/frames_page.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/indicators.dart';
import 'package:sakina/src/ui/sections/chats/conversation/thread_states.dart';
import 'package:sakina/src/ui/tab_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../fonts.dart';

const _russian = L10n(Locale('ru'));

/// The button of the page with the frames.
final _frames = find.byWidgetPredicate(
    (widget) => widget is SakinaPress && widget.label == demoWords['frames']!['ru']);

/// Notes every client of the real network that anything tries to make.
class _NoNetwork extends HttpOverrides {
  int clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    throw StateError('the demo has no network');
  }
}

/// The app has things that move for ever, so time is stepped rather than
/// settled. Each step also lets the disk answer, which a test's own clock does
/// not move.
Future<void> _pumpFor(WidgetTester tester, Duration time) async {
  for (var passed = Duration.zero;
      passed < time;
      passed += const Duration(milliseconds: 100)) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _start(WidgetTester tester, Size size) async {
  await tester.runAsync(loadFonts);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.localesTestValue = const [Locale('ru', 'RU')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  // The first opening of a database reads the disk, which a test's own clock
  // does not move; the app then finds it open.
  await tester.runAsync(() => LocalStore.open(name: demoDatabaseName));
  await demo.main();
  await _pumpFor(tester, const Duration(seconds: 1));
}

/// Closes the app and lets whatever was on its way arrive, after which the test
/// itself fails if a timer is still waiting.
Future<void> _stop(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await _pumpFor(tester, const Duration(seconds: 30));
}

/// Words in a message, which may be one piece of several.
Finder _said(String words) => find.textContaining(words, findRichText: true);

Finder _row(String chat) => find.byKey(ValueKey(demoChatIds[chat]!));

/// Past the notice and the app's own way in: the language, the address, the
/// code, which the demo fills in.
Future<void> _signIn(WidgetTester tester) async {
  await tester.tap(find.text(demoWords['understood']!['ru']!));
  await _pumpFor(tester, const Duration(seconds: 1));
  await tester.tap(find.text('Русский'));
  await _pumpFor(tester, const Duration(seconds: 1));
  await tester.enterText(find.byType(TextField), 'owner@example.com');
  await tester.pump();
  await tester.tap(find.byType(SakinaButton));
  await _pumpFor(tester, const Duration(seconds: 1));
  expect(find.text('111111'), findsOneWidget, reason: 'the code is filled in');
  await tester.tap(find.byType(SakinaButton));
  await _pumpFor(tester, const Duration(seconds: 4));
}

Future<void> _write(WidgetTester tester, String words) async {
  await tester.enterText(find.byType(TextField), words);
  await tester.pump();
  await tester.tap(find.byTooltip(_russian.t('kit.send')));
}

void main() {
  late Directory folder;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('sakina_demo_test');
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

  testWidgets('the notice, signing in, the eight chats, and Оча answers',
      (tester) async {
    final network = _NoNetwork();
    final before = HttpOverrides.current;
    HttpOverrides.global = network;
    addTearDown(() => HttpOverrides.global = before);

    await _start(tester, const Size(390, 900));
    expect(find.text('Пробная версия'), findsOneWidget);
    await _signIn(tester);
    expect(find.text('Пробная версия'), findsNothing);

    const order = [
      'oila',
      'ocha',
      'mahalla',
      'zarina',
      'brigada',
      'umed',
      'sinf',
      'shahlo',
    ];
    for (final chat in order) {
      expect(_row(chat), findsOneWidget, reason: chat);
    }
    final tops = [for (final chat in order) tester.getTopLeft(_row(chat)).dy];
    expect(tops, [...tops]..sort(), reason: 'the order of the design');

    int unread(String chat) => tester
        .widgetList<UnreadBadge>(
            find.descendant(of: _row(chat), matching: find.byType(UnreadBadge)))
        .fold(0, (sum, badge) => sum + badge.count);
    expect([for (final chat in order) unread(chat)],
        [0, 2, 1, 0, 14, 0, 0, 0]);

    await tester.tap(_row('ocha'));
    await _pumpFor(tester, const Duration(seconds: 2));
    await _write(tester, 'Салом, оча');
    await _pumpFor(tester, const Duration(seconds: 8));
    expect(_said('Салом, оча'), findsWidgets);
    expect(_said(demoPerson('ocha').answers.first), findsWidgets);

    expect(network.clients, 0);
    await _stop(tester);
  });

  testWidgets('the message to Умед fails and goes through when sent again',
      (tester) async {
    await _start(tester, const Size(390, 900));
    await _signIn(tester);
    await tester.tap(_row('umed'));
    await _pumpFor(tester, const Duration(seconds: 2));
    await _write(tester, 'Привет из дома');
    await _pumpFor(tester, const Duration(seconds: 3));
    final again = find.textContaining(_russian.t('app.not_sent_again'));
    expect(again, findsOneWidget);

    await tester.tap(again);
    await _pumpFor(tester, const Duration(seconds: 8));
    expect(again, findsNothing);
    expect(_said('Привет из дома'), findsOneWidget);
    expect(_said(demoPerson('umed').answers.first), findsWidgets);
    await _stop(tester);
  });

  testWidgets('the slow room waits and then shows its messages', (tester) async {
    await _start(tester, const Size(390, 900));
    await _signIn(tester);
    await tester.tap(_row('brigada'));
    await _pumpFor(tester, const Duration(seconds: 2));
    // Only the newest message is on the phone, so the shape of messages stands
    // there until the rest has come.
    final waiting = find.byType(ThreadLoading);
    // All of them are new: it opens at the first.
    const older = 'Ребята, сегодня работаем до семи';
    expect(waiting, findsOneWidget);
    expect(_said(older), findsNothing);
    await _pumpFor(tester, const Duration(seconds: 4));
    expect(waiting, findsNothing);
    expect(_said(older), findsOneWidget);
    await _stop(tester);
  });

  testWidgets('every movement is known by its name while it lasts', (tester) async {
    await _start(tester, const Size(390, 900));
    expect(_frames, findsNothing);
    await _signIn(tester);
    // It lies over nothing: neither over a row nor over a tab.
    final bar = tester.getRect(find.byType(SakinaTabBar));
    final button = tester.getRect(_frames);
    expect(bar.contains(button.topLeft) && bar.contains(button.bottomRight), isTrue);
    for (final tab in ['kit.tab.chats', 'kit.tab.profile']) {
      expect(tester.getRect(find.text(_russian.t(tab)).last).overlaps(button), isFalse);
    }
    final counter = tester.widget<WithFrames>(find.byType(WithFrames)).counter;
    Future<void> step() => tester.pump(const Duration(milliseconds: 60));
    Future<void> settle() => _pumpFor(tester, const Duration(seconds: 2));
    expect(counter.now, isNull);

    await tester.tap(find.text(_russian.t('kit.tab.profile')).last);
    await tester.pump();
    await step();
    expect(counter.now, Movement.sections);
    await settle();
    expect(counter.now, isNull);
    await tester.tap(find.text(_russian.t('kit.tab.chats')).last);
    await settle();

    await tester.tap(_row('ocha'));
    await tester.pump();
    await step();
    expect(counter.now, Movement.open);
    await settle();
    expect(counter.now, isNull);

    await tester.tap(find.byTooltip(_russian.t('kit.attach')));
    await tester.pump();
    await step();
    expect(counter.now, Movement.sheet);
    await settle();
    await tester.binding.handlePopRoute();
    await settle();
    expect(counter.now, isNull);

    final finger = await tester.startGesture(const Offset(5, 400));
    await finger.moveBy(const Offset(60, 0));
    await tester.pump();
    await finger.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(counter.now, Movement.back, reason: 'under the finger');
    await finger.moveBy(const Offset(200, 0));
    await finger.up();
    await tester.pump();
    await step();
    expect(counter.now, Movement.back, reason: 'and on its own way');
    await settle();
    expect(counter.now, isNull);

    await tester.tap(_row('long'));
    await settle();
    await tester.flingFrom(const Offset(195, 300), const Offset(0, 300), 3000);
    await step();
    expect(counter.now, Movement.scroll);
    await settle();

    await tester.binding.handlePopRoute();
    await settle();
    await tester.tap(_frames);
    await tester.pump();
    await step();
    expect(counter.now, isNull, reason: 'the results are not counted');
    await settle();
    expect(find.text(demoWords['frames_scroll']!['ru']!), findsOneWidget);
    await _stop(tester);
  });

  testWidgets('what was written is there after the app is closed', (tester) async {
    await _start(tester, const Size(390, 900));
    await _signIn(tester);
    await tester.tap(_row('ocha'));
    await _pumpFor(tester, const Duration(seconds: 2));
    await _write(tester, 'Пагоҳ меоям');
    await _pumpFor(tester, const Duration(seconds: 8));
    await _stop(tester);

    await _start(tester, const Size(390, 900));
    await _pumpFor(tester, const Duration(seconds: 3));
    expect(find.text('Пробная версия'), findsNothing);
    await tester.tap(_row('ocha'));
    await _pumpFor(tester, const Duration(seconds: 3));
    expect(_said('Пагоҳ меоям'), findsWidgets);
    expect(_said(demoPerson('ocha').answers.first), findsWidgets);
    await _stop(tester);
  });

  testWidgets('the notice comes once', (tester) async {
    await _start(tester, const Size(390, 900));
    await tester.tap(find.text(demoWords['understood']!['ru']!));
    await _pumpFor(tester, const Duration(seconds: 1));
    await _stop(tester);

    await _start(tester, const Size(390, 900));
    expect(find.text('Пробная версия'), findsNothing);
    expect(find.text('Русский'), findsOneWidget, reason: 'the first step of signing in');
    await _stop(tester);
  });

  testWidgets('the language picked on the notice is the language of the app',
      (tester) async {
    await _start(tester, const Size(390, 900));
    await tester.tap(find.text('English'));
    await _pumpFor(tester, const Duration(milliseconds: 200));
    expect(find.text('Trial version'), findsOneWidget);
    await tester.tap(find.text('Got it'));
    await _pumpFor(tester, const Duration(seconds: 1));

    // It is not asked a second time: the address comes next.
    expect(find.text('English'), findsNothing);
    expect(find.text(const L10n(Locale('en')).t('arrival.address.submit')),
        findsOneWidget);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('language'), 'en');
    await _stop(tester);
  });

  testWidgets('every word of the page is there in three languages', (tester) async {
    for (final entry in demoWords.entries) {
      expect(entry.value.keys, ['ru', 'tg', 'en'], reason: entry.key);
      expect(entry.value.values.where((word) => word.trim().isEmpty), isEmpty);
    }
  });

  testWidgets('the notice holds at 320 wide in Tajik with text at 1.5',
      (tester) async {
    // A word that does not fit is an error, which fails the test.
    await _start(tester, const Size(320, 568));
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.tap(find.text('Тоҷикӣ'));
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.text(demoWords['title']!['tg']!), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Read to the end and leave with the keyboard alone.
    final button = find.byType(SakinaButton);
    bool onButton() {
      final focused = FocusManager.instance.primaryFocus?.context;
      return focused != null &&
          find
              .descendant(of: button, matching: find.byWidget(focused.widget))
              .evaluate()
              .isNotEmpty;
    }

    for (var i = 0; i < 10 && !onButton(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(onButton(), isTrue);
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(tester.getRect(button).bottom, lessThanOrEqualTo(568));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _pumpFor(tester, const Duration(seconds: 1));
    expect(find.byType(DemoNotice), findsOneWidget);
    expect(find.text(demoWords['title']!['tg']!), findsNothing);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getBool(demoNoticeKey), isTrue);
    await _stop(tester);
  });
}
