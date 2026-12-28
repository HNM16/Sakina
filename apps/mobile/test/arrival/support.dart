// What the tests of arrival share: a server for sign-in that answers as the real
// one does, a clock that a test moves, and the app's frame round the sign-in.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/session.dart';
import 'package:sakina/src/text_size.dart';
import 'package:sakina/src/token_vault.dart';
import 'package:sakina/src/ui/auth/auth_screen.dart';
import 'package:sakina/src/ui/auth/name_later.dart';
import 'package:sakina/src/ui/auth/sign_in.dart';
import 'package:sakina/src/ui/themes/themes.dart';
import 'package:shared_preferences/shared_preferences.dart';

export '../fonts.dart';

L10n words(String language) => L10n(Locale(language));

http.Response answer(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json'},
    );

/// A refusal as the server words it: [message] is what it says, which a screen
/// never shows.
http.Response refusal(
  String code,
  String message, {
  int status = 400,
  Map<String, Object> more = const {},
}) =>
    answer({
      'error': {'code': code, 'message': message, ...more},
    }, status);

/// The server of a sign-in.
class Server {
  /// Nothing gets through.
  bool offline = false;

  /// Everything gets through, and nothing is answered.
  bool silent = false;
  final _waiting = <Completer<http.Response>>[];

  /// Answers what was left unanswered, so that nothing of a test goes on
  /// waiting after it.
  void giveUp() {
    silent = false;
    for (final one in _waiting) {
      one.complete(refusal('internal', 'gave up', status: 500));
    }
    _waiting.clear();
  }

  /// The network goes away as soon as somebody is signed in.
  bool offlineAfterSignIn = false;

  /// The code is for an account that does not exist yet.
  bool newcomer = false;

  /// The name of the account, where it is not a new one.
  String name = 'Некруз';

  /// A new account needs an invitation.
  bool invitation = false;

  /// Who is said to have invited.
  PublicUser? invitedBy;

  /// What the next asking for a code, and the next check of one, is answered
  /// with instead.
  http.Response? refuseRequest;
  http.Response? refuseVerify;
  http.Response? refuseName;

  String? devCode;
  int resendAfter = 60;

  final asked = <({String what, Map<String, dynamic> body})>[];

  List<Map<String, dynamic>> bodies(String what) =>
      [for (final one in asked) if (one.what == what) one.body];

  int count(String what) => bodies(what).length;

  late final ApiClient api = ApiClient(
    baseUrl: 'http://test',
    client: MockClient(_handle),
  );

  Future<http.Response> _handle(http.Request request) async {
    final what = '${request.method} ${request.url.path}';
    if (offline) throw http.ClientException('no road');
    final body = request.body.isEmpty || !request.body.startsWith('{')
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(jsonDecode(request.body) as Map);
    asked.add((what: what, body: body));
    if (silent) {
      final unanswered = Completer<http.Response>();
      _waiting.add(unanswered);
      return unanswered.future;
    }
    switch (what) {
      case 'POST /v1/auth/otp/request':
        return refuseRequest ??
            answer({
              'resend_after': resendAfter,
              'expires_in': 600,
              if (devCode != null) 'dev_code': devCode,
            });
      case 'POST /v1/auth/otp/verify':
        final refused = refuseVerify;
        if (refused != null) return refused;
        if (invitation && body['invite_code'] == null) {
          return refusal('forbidden', 'an invitation is needed',
              status: 403, more: {'invite': 'required'});
        }
        if (offlineAfterSignIn) offline = true;
        return answer({
          'user': {'id': 'me', 'display_name': newcomer ? '' : name},
          'tokens': {
            'access_token': 'access',
            'refresh_token': 'refresh',
            'expires_in': 900,
          },
          if (invitedBy case final by?)
            'invited_by': {'id': by.id, 'display_name': by.displayName},
          'is_new_user': newcomer,
        });
      case 'POST /v1/auth/refresh':
        return refusal('unauthorized', 'this sign-in is over', status: 401);
      case 'GET /v1/me':
        return answer({
          'user': {'id': 'me', 'display_name': 'nekruz'},
        });
      case 'PATCH /v1/me':
        return refuseName ??
            answer({
              'user': {'id': 'me', 'display_name': body['display_name']},
            });
      default:
        return refusal('not_found', what, status: 404);
    }
  }
}

/// The sign-in as the app shows it, and what came of it.
class Opened {
  Opened(this.tester, this.server, this.session, this.vault);

  final WidgetTester tester;
  final Server server;
  final Session session;
  final MemoryTokenVault vault;
  final done = <({bool newcomer, PublicUser? invitedBy})>[];
}

/// Puts the sign-in on a phone of [size].
///
/// [language]: the one chosen on this phone before, or null for none. [shown]:
/// the language the phone speaks when none was chosen.
Future<Opened> openSignIn(
  WidgetTester tester, {
  Server? server,
  String? language = 'ru',
  String shown = 'ru',
  Size size = const Size(360, 780),
  double textSize = 1,
  TargetPlatform platform = TargetPlatform.android,
  bool night = false,
  ApiException? ended,
  String? email,
  Map<String, Object> kept = const {},

  /// Shown over the sign-in as the app shows the page for one that is too old.
  Widget? over,
}) async {
  SharedPreferences.setMockInitialValues({
    if (language != null) 'language': language,
    ...kept,
  });
  // What the sign-in asks of the phone itself.
  const phone = MethodChannel('sakina/phone');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    phone,
    (call) async => call.method == 'about' ? {'name': 'Redmi A3'} : null,
  );
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(phone, null));
  final vault = MemoryTokenVault();
  final session = await Session.load(vault: vault);
  if (email != null) await session.setEmail(email);
  signInNow = () => tester.binding.clock.now();
  addTearDown(() {
    signInNow = DateTime.now;
    NameLater.forget();
  });
  // The edges a phone keeps for itself, as test/bench.dart has them.
  final edges = platform != TargetPlatform.iOS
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
  final opened = Opened(tester, server ?? Server(), session, vault);
  await tester.pumpWidget(SignInApp(
    opened: opened,
    shown: language ?? shown,
    textSize: textSize,
    platform: platform,
    night: night,
    ended: ended,
    over: over,
  ));
  await settle(tester);
  return opened;
}

class SignInApp extends StatefulWidget {
  const SignInApp({
    super.key,
    required this.opened,
    required this.shown,
    required this.textSize,
    required this.platform,
    required this.night,
    this.ended,
    this.over,
  });

  final Widget? over;
  final Opened opened;
  final String shown;
  final double textSize;
  final TargetPlatform platform;
  final bool night;
  final ApiException? ended;

  @override
  State<SignInApp> createState() => _SignInAppState();
}

class _SignInAppState extends State<SignInApp> {
  late String _shown = widget.shown;

  @override
  Widget build(BuildContext context) {
    final theme = (widget.night ? SakinaThemes.systemDark : SakinaThemes.systemLight)
        .build()
        .copyWith(platform: widget.platform);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      locale: Locale(_shown),
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: localizationDelegates,
      builder: (context, child) => SakinaReduceMotion(
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(widget.textSize)),
          child: SakinaTextSize(
            choice: null,
            child: widget.over == null
                ? child!
                : Stack(
                    fit: StackFit.expand,
                    children: [child!, Overlay.wrap(child: widget.over!)],
                  ),
          ),
        ),
      ),
      home: AuthScreen(
        api: widget.opened.server.api,
        session: widget.opened.session,
        ended: widget.ended,
        onSignedIn: ({required newcomer, invitedBy}) => widget.opened.done
            .add((newcomer: newcomer, invitedBy: invitedBy)),
        onLanguageChanged: (code) async {
          await widget.opened.session.setLanguage(code);
          if (mounted) setState(() => _shown = code ?? widget.shown);
        },
      ),
    );
  }
}

/// The app is started again with what is on the phone.
Future<Opened> startAgain(Opened app) async {
  final tester = app.tester;
  await tester.pumpWidget(const SizedBox());
  NameLater.forget();
  final session = (await tester.runAsync(() => Session.load(vault: app.vault)))!;
  final opened = Opened(tester, app.server, session, app.vault);
  await tester.pumpWidget(SignInApp(
    opened: opened,
    shown: session.language ?? 'ru',
    textSize: 1,
    platform: TargetPlatform.android,
    night: false,
  ));
  await settle(tester);
  return opened;
}

/// Lets a page come in. Things on these pages move for ever, so time is stepped.
Future<void> settle(WidgetTester tester, [int steps = 8]) async {
  for (var i = 0; i < steps; i += 1) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The keyboard, so high, in the sizes of the view of [openSignIn]. As on a
/// phone, the keyboard takes the edge under it.
void keyboard(WidgetTester tester, double height) {
  final edges = tester.view.viewPadding;
  tester.view
    ..viewInsets = FakeViewPadding(bottom: height * 2)
    ..padding = FakeViewPadding(
      top: edges.top,
      bottom: math.max(0, edges.bottom - height * 2),
    );
}

/// The words of the field that is being written in.
String typed(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

/// Presses the button or the row that says [label].
Future<void> press(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await settle(tester);
}

/// To the page of the code.
Future<void> toCode(Opened app, {String email = 'nozanin@example.tj'}) async {
  final tester = app.tester;
  final l10n = words(app.session.language ?? 'ru');
  await tester.enterText(find.byType(TextField), email);
  await press(tester, l10n.t('arrival.address.submit'));
}

/// Six figures, which send themselves, and the light that follows a right code.
Future<void> writeCode(Opened app, [String digits = '123456']) async {
  await app.tester.enterText(find.byType(TextField), digits);
  await settle(app.tester, 12);
}

/// What the phone's photo gallery and camera hand over.
void phoneGives(WidgetTester tester, String? path) {
  const channel = MethodChannel('plugins.flutter.io/image_picker');
  tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async => path);
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));
}
