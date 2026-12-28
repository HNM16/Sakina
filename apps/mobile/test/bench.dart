/// The whole app over the trial server, for one page at a time.
///
///     testWidgets('...', (tester) async {
///       final bench = await Bench.open(tester, language: 'tg', text: 1.5,
///           size: const Size(320, 568));
///       await bench.show(MyPage(scope: bench.scope));
///       await bench.picture('my-page');
///       await bench.close();
///     });
///
/// Everything under the page is the real thing: the start of the app, its
/// store, its repository and its shell. Somebody is signed in already, the page
/// lies over the shell with the page movement of the phone, and what is answered
/// comes from the server in lib/src/demo. Only what a phone does itself is
/// stood in for.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/main.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/app_config.dart';
import 'package:sakina/src/demo/demo_alerts.dart';
import 'package:sakina/src/demo/demo_pictures.dart';
import 'package:sakina/src/demo/demo_server.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/network.dart';
import 'package:sakina/src/session.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/token_vault.dart';
import 'package:sakina/src/ui/page_route.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/ui/shell.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fonts.dart';
import 'pictures.dart';

class Bench {
  Bench._(this.tester, this.server, this.network, this._folder);

  final WidgetTester tester;

  /// The server this app talks to. Its `silent` makes it one that is reached
  /// and says nothing.
  final DemoServer server;

  /// The network this phone says it is on: Wi-Fi, until somebody says another.
  final PhoneNetwork network;

  final Directory _folder;
  late final Uint8List _small;

  /// What was asked of the phone itself on 'sakina/phone', in order: a text
  /// that was handed to its sheet, an address that was opened, and so on.
  final phone = <MethodCall>[];

  static int _opened = 0;

  /// Starts the app with somebody signed in, and waits until it is connected.
  ///
  /// [newcomer]: somebody whose account was made this moment, without a name
  /// and in no chat. [alerts] stand in for those of the trial app.
  static Future<Bench> open(
    WidgetTester tester, {
    String language = 'ru',
    double text = 1,
    Size size = const Size(375, 780),
    TargetPlatform platform = TargetPlatform.android,
    bool night = false,
    bool newcomer = false,
    SakinaAlerts? alerts,
    DemoServer? server,
  }) async {
    if (_opened == 0) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfiNoIsolate;
    }
    final folder = (await tester.runAsync(() async {
      await loadFonts();
      return Directory.systemTemp.createTemp('sakina_bench');
    }))!;

    // The look of the phone. Shadows are drawn, as on a phone.
    debugDefaultTargetPlatformOverride = platform;
    debugDisableShadows = false;
    final apple = platform == TargetPlatform.iOS;
    final edges = !apple
        ? const (24.0, 24.0)
        : size.shortestSide >= 375 && size.longestSide >= 780
            ? const (47.0, 34.0)
            : const (20.0, 0.0);
    final padding = FakeViewPadding(top: edges.$1 * 2, bottom: edges.$2 * 2);
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = size * 2
      ..padding = padding
      ..viewPadding = padding;
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..localesTestValue = [Locale(language)]
      ..platformBrightnessTestValue = night ? Brightness.dark : Brightness.light
      ..textScaleFactorTestValue = text;
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final bench = Bench._(
      tester,
      server ?? DemoServer(),
      PhoneNetwork.silent(NetworkKind.wifi),
      folder,
    );
    bench
      .._small = (await tester.runAsync(() => demoDrawing('loaf', 96, 96)))!
      .._answerForThePhone(apple: apple);

    await databaseFactory.setDatabasesPath(folder.path);
    SharedPreferences.setMockInitialValues({});
    await bench._start(
      database: 'bench_${_opened++}.db',
      email: newcomer ? '${demoNewcomer}example.com' : 'nekruz@example.com',
      alerts: alerts,
    );
    return bench;
  }

  Future<void> _start({
    required String database,
    required String email,
    SakinaAlerts? alerts,
  }) async {
    final config = AppConfig(
      apiUrl: 'https://$demoHost',
      wsUrl: 'wss://$demoHost/ws',
      httpClient: server.client,
      openWire: server.open,
      vault: _Vault(),
      databaseName: database,
      push: false,
      network: () => network,
      alerts: () => alerts ?? DemoAlerts(),
    );

    final app = await _done(() async {
      final session = await Session.load(vault: config.vault);
      final api = ApiClient(baseUrl: config.apiUrl, client: server.client);
      final signedIn = await api.verifyOtp(
        email: email,
        code: demoCode,
        deviceId: session.deviceId,
        inviteCode: demoInvitation,
      );
      await session.save(
        accessToken: signedIn.tokens.accessToken,
        refreshToken: signedIn.tokens.refreshToken,
        user: signedIn.user,
      );
      final settings = await SakinaSettings.open();
      final store = await LocalStore.open(name: database);
      await store.claim(signedIn.user.id);
      final arrival =
          Arrival(newcomer: signedIn.isNewUser, invitedBy: signedIn.tokens.invitedBy);
      await store.putArrival(arrival);
      return SakinaApp(
        config: config,
        session: session,
        settings: settings,
        store: store,
        arrival: arrival,
      );
    }());
    await tester.pumpWidget(app);
    // Connected, and with the chats of the server.
    await wait(const Duration(seconds: 3));
  }

  /// Everything a page is allowed to know about the app, as the shell has it
  /// at this moment.
  SectionScope get scope =>
      tester.widget<SakinaShell>(find.byType(SakinaShell, skipOffstage: false)).scope;

  /// Puts [page] over the shell and waits until it is in place. What was shown
  /// before it is closed.
  Future<void> show(Widget page) async {
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first)
      ..popUntil((route) => route.isFirst);
    await wait(const Duration(milliseconds: 600));
    // Done when the page is closed again, and nobody waits for that here.
    navigator.push<void>(SakinaPageRoute(builder: (_) => page)).ignore();
    await wait(const Duration(seconds: 1));
  }

  /// Lets [time] go by for the app. The app has things that move for ever, so
  /// time is stepped rather than settled, and each step lets the disk answer.
  Future<void> wait(Duration time) async {
    const step = Duration(milliseconds: 100);
    var left = time;
    do {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      final next = left < step ? left : step;
      await tester.pump(next);
      left -= next;
    } while (left > Duration.zero);
  }

  /// What [work] gives, with time going by for as long as it takes. For
  /// anything asked of the server or the store in a test: `await` alone would
  /// wait for ever.
  Future<T> done<T>(Future<T> work) => _done(work);

  Future<T> _done<T>(Future<T> work) async {
    var over = false;
    final guarded = work.whenComplete(() => over = true);
    // An error is thrown below, where somebody waits for it.
    guarded.then<void>((_) {}, onError: (_) {}).ignore();
    for (var steps = 0; !over; steps++) {
      if (steps > 1000) throw StateError('it was not done within 100 seconds');
      await wait(const Duration(milliseconds: 100));
    }
    return guarded;
  }

  /// Writes what is on the screen to `<name>.png` in the folder SAKINA_PICTURES
  /// names. Without the variable it does nothing.
  Future<void> picture(String name) => takePicture(tester, name);

  /// Takes the network away from the phone, or gives it back.
  Future<void> offline(bool away) async {
    server.offline = away;
    network.heard(away ? 'none' : 'wifi');
    await wait(Duration(milliseconds: away ? 300 : 2000));
  }

  /// A photo as the phone's gallery hands one over, 300 KB large: a drawing of
  /// the trial app, 'non', 'lola', 'kuh' or 'choynak'.
  Future<PickedMedia> photo([String art = 'non']) async {
    final file = (await tester.runAsync(() async {
      final file = File('${_folder.path}/$art-${phone.length}.png');
      return file.writeAsBytes(padPng(await demoDrawing(art, 480, 360), 300 * 1024));
    }))!;
    return PickedMedia(
      file: file,
      name: '$art.png',
      mime: 'image/png',
      size: file.lengthSync(),
    );
  }

  /// Closes the app and waits until nothing of it is left. Every test ends
  /// with it: one that does not fails on what still moves.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await wait(const Duration(seconds: 1));
    server.offline = true;
    await wait(const Duration(seconds: 1));
    server.dispose();
    // Whatever still waits for an answer gives up.
    await wait(const Duration(seconds: 20));
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [_phone, _paths]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
    debugDefaultTargetPlatformOverride = null;
    debugDisableShadows = true;
    await tester.runAsync(() => _folder.delete(recursive: true));
  }

  // ---------------------------------------------------------------- the phone

  static const _phone = MethodChannel('sakina/phone');
  static const _paths = MethodChannel('plugins.flutter.io/path_provider');

  void _answerForThePhone({required bool apple}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      ..setMockMethodCallHandler(_paths, (_) async => _folder.path)
      ..setMockMethodCallHandler(_phone, (call) async {
        final asked = call.arguments;
        if (call.method == 'about') return {'name': apple ? 'iPhone' : 'Redmi A3'};
        phone.add(call);
        return switch (call.method) {
          'openWeb' || 'openFile' => true,
          // A test has nothing to make another picture of this one with: it is
          // taken as it is, and where that is too large a small drawing.
          'cleanJpeg' => switch (File((asked as Map)['path'] as String).readAsBytesSync()) {
              final bytes when bytes.length <= (asked['maxBytes'] as int) => bytes,
              _ => _small,
            },
          'smallerPicture' => {
              'path': File((asked as Map)['path'] as String)
                  .copySync('${_folder.path}/ready-${phone.length}.jpg')
                  .path,
              'width': 480,
              'height': 360,
            },
          'measure' => {'width': 480, 'height': 360},
          _ => null,
        };
      });
  }
}

class _Vault implements TokenVault {
  VaultTokens? _tokens;
  String? _goodbye;

  @override
  Future<VaultTokens?> read() async => _tokens;

  @override
  Future<void> write(VaultTokens tokens) async => _tokens = tokens;

  @override
  Future<void> clear() async => _tokens = null;

  @override
  Future<String?> readGoodbye() async => _goodbye;

  @override
  Future<void> writeGoodbye(String? token) async => _goodbye = token;
}
