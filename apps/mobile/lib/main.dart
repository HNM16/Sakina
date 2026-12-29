import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/account_models.dart';
import 'src/alerts.dart';
import 'src/api_client.dart';
import 'src/app_config.dart';
import 'src/chat_repository.dart';
import 'src/data_use.dart';
import 'src/l10n.dart';
import 'src/local_store.dart';
import 'src/media_service.dart';
import 'src/models.dart';
import 'src/motion.dart';
import 'src/network.dart';
import 'src/phone.dart';
import 'src/photo_store.dart';
import 'src/push_service.dart';
import 'src/session.dart';
import 'src/settings.dart';
import 'src/socket_client.dart';
import 'src/still.dart';
import 'src/text_size.dart';
import 'src/ui/auth/auth_screen.dart';
import 'src/ui/auth/name_later.dart';
import 'src/ui/auth/update_screen.dart';
import 'src/ui/keyboard.dart';
import 'src/ui/opening.dart';
import 'src/ui/sections/section.dart';
import 'src/ui/sections/sections.dart';
import 'src/ui/shell.dart';
import 'src/ui/themes/themes.dart';
import 'src/voice/voice_player.dart';

Future<void> main() => runSakina(AppConfig.fromEnvironment());

/// Starts the app. Done when what is on the phone has been read, or could not be.
///
/// Something is on the screen before that: the mark, see [SakinaOpening]. Behind
/// it the phone is read, and nothing else is waited for: a signed-in person sees
/// their chats, with a network or without one, and anybody else the sign-in
/// page.
Future<void> runSakina(AppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();

  final look = await Session.look();
  final start = SakinaStart(() => _readPhone(config));
  final app = SakinaOpening(
    start: start,
    look: OpeningLook(
      theme: look.theme,
      language: look.language,
      textSize: look.textSize,
      knownPerson: look.known,
    ),
    builder: (_, phone) => SakinaApp(
      config: config,
      session: phone.session,
      settings: phone.settings,
      store: phone.store,
      known: phone.known,
      arrival: phone.arrival,
    ),
  );
  runApp(config.around?.call(app) ?? app);
  await start.tried;
}

typedef _OnPhone = ({
  Session session,
  SakinaSettings settings,
  LocalStore store,
  List<ChatSummary> known,
  Arrival? arrival,
});

Future<_OnPhone> _readPhone(AppConfig config) async {
  final session = await Session.load(vault: config.vault);
  final settings = await SakinaSettings.open();
  final store = await LocalStore.open(name: config.databaseName);
  unawaited(Phone.keepOutOfBackups(store.folder));

  var known = const <ChatSummary>[];
  Arrival? arrival;
  if (session.isAuthenticated) {
    if (await store.claim(session.userId!)) await settings.clear();
    known = await store.loadChats();
    arrival = await store.arrival();
  }

  return (
    session: session,
    settings: settings,
    store: store,
    known: known,
    arrival: arrival,
  );
}

class SakinaApp extends StatefulWidget {
  const SakinaApp({
    super.key,
    required this.config,
    required this.session,
    required this.settings,
    required this.store,
    this.known = const [],
    this.arrival,
  });

  final AppConfig config;
  final Session session;
  final SakinaSettings settings;
  final LocalStore store;

  /// The chat list as it was on the phone when the app started.
  final List<ChatSummary> known;

  /// How this person came to Sakina, when it was on this phone.
  final Arrival? arrival;

  @override
  State<SakinaApp> createState() => _SakinaAppState();
}

class _SakinaAppState extends State<SakinaApp> with WidgetsBindingObserver {
  late final PhoneNetwork _network = widget.config.network?.call() ?? PhoneNetwork();
  late final DataUse _use = DataUse(
    store: widget.store,
    settings: widget.settings,
    network: _network,
  );
  late final ApiClient _api = ApiClient(
    baseUrl: widget.config.apiUrl,
    client: widget.config.httpClient,
    about: Phone.about,
    locale: _language,
    onBytes: _use.countWords,
    onPhotoBytes: (bytes) => _use.count(LoadSort.photos, bytes),
  );
  late final MediaService _media = MediaService(
    _api,
    store: widget.store,
    settings: widget.settings,
    onBytes: _use.count,
  );
  late final PhotoStore _photos = PhotoStore(
    _api,
    onBytes: (bytes) => _use.count(LoadSort.photos, bytes),
  );

  /// The alerts of this phone, for as long as the app runs.
  late final SakinaAlerts _alerts = widget.config.alerts?.call() ??
      (widget.config.push
          ? PushService(
              api: _api,
              // A push only says which chat changed; the repository does the rest.
              onMessageForChat: (_) => unawaited(_repository?.catchUp()),
              language: _language,
            )
          : NoAlerts());

  /// The section that is shown. See [SectionScope.tab].
  final _tab = ValueNotifier('chats');

  /// The one navigator. Every page lies over the shell and its tab bar.
  final _navigator = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;
  final _keyboard = KeyboardStaysAway();

  SocketClient? _socket;
  ChatRepository? _repository;
  VoicePlayer? _voices;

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
    _tellThemeToPhone();

    WidgetsBinding.instance.addObserver(this);
    _keyboard.start();
    // Back in front, a connection that waits is tried now.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        _socket?.wake();
        unawaited(_sayGoodbye());
        unawaited(_alerts.refresh());
      },
      onHide: () => unawaited(_putDown()),
    );
    _alerts.onOpenChat = _openChat;
    if (_alerts case final PushService push) push.onOpenDevices = _openDevices;
    unawaited(_use.load());

    // Whoever has not said a name yet is asked for it first.
    if (widget.session.isAuthenticated && widget.session.nameless == null) {
      _begin(widget.known, widget.arrival);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_afterFirstFrame());
      unawaited(_sayGoodbye());
    });
  }

  /// What may still change is written down before the phone may close the app.
  Future<void> _putDown() async {
    final repository = _repository;
    await _use.write();
    await repository?.putDown();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keyboard.stop();
    _lifecycle.dispose();
    _alerts.dispose();
    unawaited(_putDown());
    unawaited(_socket?.dispose());
    _voices?.dispose();
    _repository?.dispose();
    _media.dispose();
    _use.dispose();
    _network.dispose();
    _tab.dispose();
    super.dispose();
  }

  /// The app is too old for the server: Back leaves it, and moves no page that
  /// nobody sees.
  @override
  Future<bool> didPopRoute() async {
    final repository = _repository;
    if (repository == null || !widget.session.tooOld(repository.connection)) {
      return false;
    }
    await SystemNavigator.pop();
    return true;
  }

  // --------------------------------------------------------------- opened from outside

  /// What opened the app, once there is something to open it on: an alert that
  /// was tapped while the app was closed, or the camera, which Android had
  /// closed the app under.
  Future<void> _afterFirstFrame() async {
    // So that the answer is there before a page needs it.
    const SakinaSectionPages().scans;
    await _startAlerts();
    final chatId = _alerts.takeOpened();
    if (chatId != null) _openChat(chatId);
    if (_alerts case final PushService push when push.takeOpenedDevices()) _openDevices();
    if (_repository == null) return;
    final late = await _media.takeLostPhoto();
    if (late != null) _openChat(late.chatId, arrived: late.photo);
  }

  /// A chat over the list, so that Back leads there.
  void _openChat(String chatId, {PickedMedia? arrived}) {
    final repository = _repository;
    final navigator = _navigator.currentContext;
    if (repository == null || navigator == null || !navigator.mounted || _leaving) return;
    final scope = _scope(repository);
    unawaited(scope.pages.chat(navigator, scope, chatId, fresh: true, arrived: arrived));
  }

  /// The devices, over whatever is open: an alert said that one was added.
  void _openDevices() {
    final repository = _repository;
    final navigator = _navigator.currentContext;
    if (repository == null || navigator == null || !navigator.mounted || _leaving) return;
    final scope = _scope(repository);
    unawaited(scope.pages.devices(navigator, scope));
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
    _tellThemeToPhone();
  }

  /// The launch picture is the phone's to draw, before the app runs: it is told
  /// whether to draw it black or white.
  void _tellThemeToPhone() => unawaited(
        Phone.launchIn(SakinaThemes.byId(_themeId)?.brightness),
      );

  Future<void> _setLanguage(String? code) async {
    await widget.session.setLanguage(code);
    if (!mounted) return;
    setState(() => _locale = code == null ? null : Locale(code));
    // The server writes notifications in the language it was last told: with
    // `hello`, and with the push token.
    _socket?.reopen();
    final alerts = _alerts;
    if (alerts is PushService) unawaited(alerts.languageChanged());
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
  void _begin([List<ChatSummary> known = const [], Arrival? arrival]) {
    _armTokenRotation();

    final socket = SocketClient(
      wsUrl: widget.config.wsUrl,
      open: widget.config.openWire,
      locale: _language,
      onBytes: _use.countWords,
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
      photos: _photos,
      network: _network,
      arrival: arrival,
    );

    _socket = socket;
    _repository = repository;
    repository.addListener(
      () => unawaited(widget.session.hearOfVersion(repository.connection)),
    );
    _voices = VoicePlayer(repository: repository, media: _media);
    _ended = null;
    if (_alerts case final FollowsChats follower) follower.follow(repository);

    unawaited(repository.bootstrap());
    unawaited(socket.connect(
      token: widget.session.accessToken!,
      deviceId: widget.session.deviceId,
    ));
    // A name or a photo that was chosen without a connection.
    unawaited(NameLater.send(_api, widget.session));
  }

  Future<void> _onSignedIn({required bool newcomer, PublicUser? invitedBy}) async {
    // What the person before left is gone by the time this one comes in.
    await _takenDown;
    if (await widget.store.claim(widget.session.userId!)) await widget.settings.clear();
    final arrival = Arrival(newcomer: newcomer, invitedBy: invitedBy);
    await widget.store.putArrival(arrival);
    if (!mounted) return;
    _tab.value = 'chats';
    setState(() => _begin(const [], arrival));
    unawaited(_startAlerts());
  }

  void _onMyself(PublicUser me) {
    if (me.displayName == widget.session.displayName) return;
    unawaited(
      widget.session.setDisplayName(me.displayName).then((_) => takeWhenStill(() {})),
    );
  }

  void _onEmail(String email) {
    if (email == widget.session.email) return;
    unawaited(widget.session.setEmail(email).then((_) => takeWhenStill(() {})));
  }

  /// After the first frame and once somebody is signed in. It asks the person
  /// nothing: that is for a screen, with [SakinaAlerts.ask].
  Future<void> _startAlerts() async {
    final alerts = _alerts;
    if (_repository == null) return;
    try {
      if (alerts is PushService) await alerts.start(widget.session.deviceId);
      await alerts.refresh();
    } catch (err) {
      debugPrint('alerts did not start (${err.runtimeType})');
    }
  }

  // ------------------------------------------------------------------ signed out

  bool _leaving = false;
  Future<void>? _takenDown;
  Future<void>? _signingOut;

  /// The person signs out. Done when this phone holds nothing of theirs; the
  /// server is given five seconds in all, and hears later what it did not hear
  /// now.
  Future<void> _signOut() => _signingOut ??= _signOutOnce().whenComplete(() {
        _signingOut = null;
      });

  Future<void> _signOutOnce() async {
    if (_leaving || _repository == null) return;
    _leaving = true;
    try {
      // Kept until the server has heard it.
      await _attempt(() => widget.session.keepGoodbye(widget.session.refreshToken));
      // With the sign-in goes its place in the list of phones to notify.
      await _attempt(_sayGoodbye);
      await (_takenDown = _takeDown(keepUnsent: false));
      await _attempt(widget.settings.clear);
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
    final alerts = _alerts;
    final socket = _socket;
    final repository = _repository;
    final voices = _voices;

    if (alerts is PushService) await _attempt(alerts.stop);
    if (alerts case final FollowsChats follower) follower.follow(null);
    // What was typed stays with what was not sent, for the same person.
    if (keepUnsent) {
      if (voices != null) await _attempt(voices.desk.keep);
      if (repository != null) await _attempt(repository.putDown);
    } else {
      voices?.desk.forgetAll();
    }
    if (socket != null) await _attempt(socket.dispose);

    // Back to the first page, and only then another first page.
    _navigator.currentState?.popUntil((route) => route.isFirst);
    _socket = null;
    _repository = null;
    _voices = null;
    if (mounted) setState(() {});
    voices?.dispose();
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

  SectionScope _scope(ChatRepository repository) => SectionScope(
        repository: repository,
        media: _media,
        photos: _photos,
        pages: const SakinaSectionPages(),
        tab: _tab,
        settings: widget.settings,
        network: _network,
        use: _use,
        alerts: _alerts,
        voices: _voices!,
        deviceId: widget.session.deviceId,
        selfName: widget.session.displayName,
        selfEmail: widget.session.email,
        language: widget.session.language,
        onLanguageChanged: _setLanguage,
        themeId: _themeId,
        onThemeChanged: _setTheme,
        textSize: widget.session.textSize,
        onTextSizeChanged: _setTextSize,
        onSignOut: _signOut,
      );

  @override
  Widget build(BuildContext context) {
    final repository = _repository;
    final chosenTheme = SakinaThemes.byId(_themeId);
    final introduce = widget.config.introduce;

    _first = SakinaFirstPage(
      under: AuthScreen(
        api: _api,
        session: widget.session,
        onSignedIn: ({required newcomer, invitedBy}) =>
            unawaited(_onSignedIn(newcomer: newcomer, invitedBy: invitedBy)),
        onLanguageChanged: _setLanguage,
        ended: _ended,
      ),
      over: repository == null
          ? null
          : SakinaShell(key: ObjectKey(repository), scope: _scope(repository)),
    );

    return MaterialApp(
      title: 'Sakina',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigator,
      navigatorObservers: [_keyboard, ...widget.config.observers],
      // A chosen theme is served whatever the phone is set to; no choice hands
      // the decision back to the phone. `themeMode` used to be pinned to dark,
      // which made the light theme unreachable — it was fully written and no
      // user could ever see it.
      theme: SakinaThemes.of(chosenTheme ?? SakinaThemes.systemLight),
      darkTheme: SakinaThemes.of(chosenTheme ?? SakinaThemes.systemDark),
      // Other colours are there at once. On their way from one to the other every
      // word and every line of the app would be built again in each frame.
      themeAnimationStyle: AnimationStyle.noAnimation,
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
        child: SakinaTextSize(
          choice: widget.session.textSize,
          child: _UnderUpdate(
            repository: repository,
            session: widget.session,
            shopUrl: widget.config.shopUrl,
            child: child!,
          ),
        ),
      ),
      // Not `home`, which would come in a page of Flutter's own: the first page
      // moves as every other does. It is asked for again each time the app is
      // built, and is then the newest.
      onGenerateRoute: (settings) => settings.name == Navigator.defaultRouteName
          ? SakinaPageRoute<void>(
              settings: settings,
              builder: (context) =>
                  introduce?.call(context, _first, _setLanguage) ?? _first,
            )
          : null,
    );
  }

  late Widget _first;
}

/// The whole app, and over it the page for one that is too old. What is beneath
/// stays as it was and cannot be reached.
class _UnderUpdate extends StatelessWidget {
  const _UnderUpdate({
    required this.repository,
    required this.session,
    required this.shopUrl,
    required this.child,
  });

  final ChatRepository? repository;
  final Session session;
  final Uri? shopUrl;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final repository = this.repository;
    if (repository == null) return _over(false);
    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) => _over(session.tooOld(repository.connection)),
    );
  }

  Widget _over(bool outdated) => Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            excluding: outdated,
            child: ExcludeFocus(
              excluding: outdated,
              child: AbsorbPointer(absorbing: outdated, child: child),
            ),
          ),
          if (outdated) Overlay.wrap(child: UpdateScreen(shopUrl: shopUrl)),
        ],
      );
}
