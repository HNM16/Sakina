import 'dart:async';

import 'package:flutter/material.dart';

import 'src/api_client.dart';
import 'src/app_config.dart';
import 'src/chat_repository.dart';
import 'src/l10n.dart';
import 'src/local_store.dart';
import 'src/media_service.dart';
import 'src/models.dart';
import 'src/motion.dart';
import 'src/phone.dart';
import 'src/photo_store.dart';
import 'src/push_service.dart';
import 'src/session.dart';
import 'src/socket_client.dart';
import 'src/text_size.dart';
import 'src/ui/auth/auth_screen.dart';
import 'src/ui/sections/section.dart';
import 'src/ui/shell.dart';
import 'src/ui/themes/themes.dart';

Future<void> main() => runSakina(AppConfig.fromEnvironment());

/// Starts the app.
///
/// What is on the phone is read before the first frame, and nothing else is
/// waited for: a signed-in person sees their chats at once, with a network or
/// without one, and anybody else the sign-in page.
Future<void> runSakina(AppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();

  final session = await Session.load(vault: config.vault);
  final store = await LocalStore.open(name: config.databaseName);
  unawaited(Phone.keepOutOfBackups(store.folder));

  var known = const <ChatSummary>[];
  if (session.isAuthenticated) {
    await store.claim(session.userId!);
    known = await store.loadChats();
  }

  final app = SakinaApp(config: config, session: session, store: store, known: known);
  runApp(config.around?.call(app) ?? app);
}

class SakinaApp extends StatefulWidget {
  const SakinaApp({
    super.key,
    required this.config,
    required this.session,
    required this.store,
    this.known = const [],
  });

  final AppConfig config;
  final Session session;
  final LocalStore store;

  /// The chat list as it was on the phone when the app started.
  final List<ChatSummary> known;

  @override
  State<SakinaApp> createState() => _SakinaAppState();
}

class _SakinaAppState extends State<SakinaApp> {
  late final ApiClient _api = ApiClient(
    baseUrl: widget.config.apiUrl,
    client: widget.config.httpClient,
    about: Phone.about,
    locale: _language,
  );
  late final MediaService _media = MediaService(_api);
  late final PhotoStore _photos = PhotoStore(_api);

  /// The one navigator. Every page lies over the shell and its tab bar.
  final _navigator = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;

  SocketClient? _socket;
  ChatRepository? _repository;
  PushService? _push;

  /// Why the last sign-in is over, when the server ended it.
  ApiException? _ended;

  /// null means "follow the phone", which resolves to Russian for a phone set
  /// to anything we do not speak. See src/l10n.dart.
  Locale? _locale;

  /// The chosen theme's id, or null to follow the phone. See src/ui/themes/.
  String? _themeId;

  @override
  void initState() {
    super.initState();
    final saved = widget.session.language;
    if (saved != null) _locale = Locale(saved);
    _themeId = widget.session.theme;

    // Back in front, a connection that waits is tried now.
    _lifecycle = AppLifecycleListener(onResume: () {
      _socket?.wake();
      unawaited(_sayGoodbye());
    });

    if (widget.session.isAuthenticated) _begin(widget.known);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_startPush());
      unawaited(_sayGoodbye());
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_push?.dispose());
    unawaited(_socket?.dispose());
    _repository?.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------- settings

  /// The language this phone is spoken to in: the chosen one, else the first of
  /// the phone's own that we speak, else Russian.
  String _language() {
    final chosen = widget.session.language;
    if (chosen != null) return chosen;
    final ours = {for (final locale in L10n.supportedLocales) locale.languageCode};
    for (final locale in WidgetsBinding.instance.platformDispatcher.locales) {
      if (ours.contains(locale.languageCode)) return locale.languageCode;
    }
    return L10n.supportedLocales.first.languageCode;
  }

  Future<void> _setTheme(String? id) async {
    await widget.session.setTheme(id);
    if (!mounted) return;
    setState(() => _themeId = id);
  }

  Future<void> _setLanguage(String? code) async {
    await widget.session.setLanguage(code);
    if (!mounted) return;
    setState(() => _locale = code == null ? null : Locale(code));
    // The server writes notifications in the language it was last told: with
    // `hello`, and with the push token.
    _socket?.reopen();
    unawaited(_push?.languageChanged());
  }

  Future<void> _setTextSize(double? value) async {
    await widget.session.setTextSize(value);
    if (mounted) setState(() {});
  }

  // -------------------------------------------------------------------- signed in

  /// Teaches the API client how to keep itself signed in.
  void _armTokenRotation() {
    _api
      ..accessToken = widget.session.accessToken
      ..refreshToken = widget.session.refreshToken
      // The server rotates the refresh token on every use, so persisting the new
      // pair is not bookkeeping — a pair that is not saved works exactly once.
      ..onTokensRotated = (tokens) async {
        await widget.session.updateTokens(
          accessToken: tokens.accessToken,
          refreshToken: tokens.refreshToken,
        );
        await _socket?.updateToken(tokens.accessToken);
      }
      ..onSessionExpired = _sessionEnded;
  }

  /// Sets everything a signed-in person needs going. Waits for nothing: the
  /// screen is there with what is on the phone, and the rest comes behind it.
  void _begin([List<ChatSummary> known = const []]) {
    _armTokenRotation();

    final socket = SocketClient(
      wsUrl: widget.config.wsUrl,
      open: widget.config.openWire,
      locale: _language,
    );
    // When the gateway refuses the token, ask the API client to rotate. A
    // successful rotation hands the socket its new token through
    // onTokensRotated.
    socket.onUnauthorized = () async {
      await _api.rotateTokensNow();
    };

    final repository = ChatRepository(
      api: _api,
      store: widget.store,
      socket: socket,
      selfId: widget.session.userId!,
      known: known,
      onMyself: _onMyself,
      onEmail: _onEmail,
      media: _media,
    );

    _socket = socket;
    _repository = repository;
    _ended = null;

    unawaited(repository.bootstrap());
    unawaited(socket.connect(
      token: widget.session.accessToken!,
      deviceId: widget.session.deviceId,
    ));
  }

  Future<void> _onSignedIn() async {
    // What the person before left is gone by the time this one comes in.
    await _takenDown;
    await widget.store.claim(widget.session.userId!);
    if (!mounted) return;
    setState(_begin);
    unawaited(_startPush());
  }

  void _onMyself(PublicUser me) {
    if (me.displayName == widget.session.displayName) return;
    unawaited(widget.session.setDisplayName(me.displayName).then((_) {
      if (mounted) setState(() {});
    }));
  }

  void _onEmail(String email) {
    if (email == widget.session.email) return;
    unawaited(widget.session.setEmail(email).then((_) {
      if (mounted) setState(() {});
    }));
  }

  Future<bool>? _pushPrepared;

  /// After the first frame and once somebody is signed in, not on the splash. A
  /// permission prompt makes far more sense once someone can see what it is they
  /// would be notified about.
  ///
  /// Push is optional at build time: without a Firebase config the app still
  /// runs, it just never notifies.
  Future<void> _startPush() async {
    final repository = _repository;
    if (!widget.config.push || repository == null || _push != null) return;
    if (!await (_pushPrepared ??= PushService.prepare())) return;
    if (!mounted || !identical(repository, _repository) || _push != null) return;

    final push = _push = PushService(
      api: _api,
      // A push only says which chat changed; the repository does the rest.
      onMessageForChat: (_) => unawaited(repository.catchUp()),
      language: _language,
    );
    try {
      await push.start(widget.session.deviceId);
    } catch (err) {
      debugPrint('push did not start (${err.runtimeType})');
    }
  }

  // ------------------------------------------------------------------ signed out

  bool _leaving = false;
  Future<void>? _takenDown;

  /// The person signs out.
  Future<void> _signOut() async {
    if (_leaving || _repository == null) return;
    _leaving = true;
    try {
      await _attempt(_api.clearPushToken);
      // Kept until the server has heard it.
      await _attempt(() => widget.session.keepGoodbye(widget.session.refreshToken));
      await _attempt(_sayGoodbye);
      await (_takenDown = _takeDown(keepUnsent: false));
    } finally {
      _leaving = false;
    }
  }

  bool _saying = false;

  /// Tells the server of a sign-out it has not heard of: at once when there is a
  /// connection, else the next time the app is opened or comes to the front.
  /// Somebody who signs in meanwhile takes the place of the old sign-in, and
  /// then there is nothing left to say.
  Future<void> _sayGoodbye() async {
    if (_saying || (_repository != null && !_leaving)) return;
    _saying = true;
    try {
      final token = await widget.session.goodbye();
      if (token == null) return;
      try {
        await _api.logout(token);
      } on ApiException catch (err) {
        // This sign-in is over already. Any other answer is not about it, and
        // it is said once more later.
        if (err.code != 'unauthorized') rethrow;
      }
      await widget.session.keepGoodbye(null);
    } catch (err) {
      debugPrint('the server was not told of the sign-out (${err.runtimeType})');
    } finally {
      _saying = false;
    }
  }

  /// The server ended the sign-in and said why. What was written and did not get
  /// out stays on the phone for when the same person signs in again.
  Future<void> _sessionEnded(ApiException why) async {
    if (_leaving || _repository == null) return;
    _leaving = true;
    _ended = why;
    try {
      await (_takenDown = _takeDown(keepUnsent: true));
    } finally {
      _leaving = false;
    }
  }

  /// One step of signing out: at most five seconds, and whatever becomes of it
  /// the next one follows.
  Future<void> _attempt(Future<void> Function() step) async {
    try {
      await step().timeout(const Duration(seconds: 5));
    } catch (err) {
      debugPrint('signing out: one step failed (${err.runtimeType})');
    }
  }

  Future<void> _takeDown({required bool keepUnsent}) async {
    final push = _push;
    final socket = _socket;
    final repository = _repository;

    if (push != null) await _attempt(push.dispose);
    if (socket != null) await _attempt(socket.dispose);

    // Back to the first page, and only then another first page.
    _navigator.currentState?.popUntil((route) => route.isFirst);
    _push = null;
    _socket = null;
    _repository = null;
    if (mounted) setState(() {});
    repository?.dispose();

    _api
      ..accessToken = null
      ..refreshToken = null;
    await _attempt(widget.session.clear);
    await _attempt(keepUnsent ? widget.store.keepOnlyUnsent : widget.store.clear);
    await _attempt(_media.clearCache);
    if (!keepUnsent) await _attempt(() => _media.letGoOfOthers());
    await _attempt(_photos.clear);
  }

  // -------------------------------------------------------------------- the screen

  @override
  Widget build(BuildContext context) {
    final repository = _repository;
    final chosenTheme = SakinaThemes.byId(_themeId);
    final introduce = widget.config.introduce;

    final first = SakinaFirstPage(
      under: AuthScreen(
        api: _api,
        session: widget.session,
        onSignedIn: () => unawaited(_onSignedIn()),
        onLanguageChanged: _setLanguage,
        ended: _ended,
      ),
      over: repository == null
          ? null
          : SakinaShell(
              key: ObjectKey(repository),
              scope: SectionScope(
                repository: repository,
                media: _media,
                photos: _photos,
                selfName: widget.session.displayName,
                selfEmail: widget.session.email,
                language: widget.session.language,
                onLanguageChanged: _setLanguage,
                themeId: _themeId,
                onThemeChanged: _setTheme,
                textSize: widget.session.textSize,
                onTextSizeChanged: _setTextSize,
                onSignOut: () => unawaited(_signOut()),
              ),
            ),
    );

    return MaterialApp(
      title: 'Sakina',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigator,
      navigatorObservers: widget.config.observers,
      // A chosen theme is served whatever the phone is set to; no choice hands
      // the decision back to the phone. `themeMode` used to be pinned to dark,
      // which made the light theme unreachable — it was fully written and no
      // user could ever see it.
      theme: (chosenTheme ?? SakinaThemes.systemLight).build(),
      darkTheme: (chosenTheme ?? SakinaThemes.systemDark).build(),
      themeMode: chosenTheme == null
          ? ThemeMode.system
          : (chosenTheme.brightness == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light),
      // Includes the Tajik fallback delegates — Flutter has no `tg` locale of
      // its own. See lib/src/l10n.dart.
      localizationsDelegates: localizationDelegates,
      supportedLocales: L10n.supportedLocales,
      // null hands resolution back to the phone, which falls through to the
      // first supported locale — Russian.
      locale: _locale,
      builder: (context, child) => SakinaReduceMotion(
        child: SakinaTextSize(choice: widget.session.textSize, child: child!),
      ),
      home: introduce == null
          ? first
          : Builder(
              builder: (context) => introduce(context, first, _setLanguage),
            ),
    );
  }
}
