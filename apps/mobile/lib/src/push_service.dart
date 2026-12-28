import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'alerts.dart';
import 'api_client.dart';
import 'chat_repository.dart';
import 'l10n.dart';
import 'models.dart';

/// The three kinds of alert that Android lists in its settings, where a person
/// sets how loud each is. A server that sends an alert names the kind with the
/// [channel] in `android.notification.channel_id`.
enum AlertKind {
  people('sakina_people', 'you.notify.personal', 'push_new_message'),
  groups('sakina_groups', 'you.notify.groups', 'push_new_message_group'),
  channels('sakina_channels', 'you.notify.channels', 'push_new_message');

  const AlertKind(this.channel, this.title, this.body);

  /// Android keeps how loud it is under this name, for as long as the app is
  /// installed.
  final String channel;

  /// The words for its name, and for what its alert says.
  final String title;
  final String body;

  /// The kind of a chat of [chatKind]: 'direct', 'group' or 'channel'.
  static AlertKind of(String? chatKind) => switch (chatKind) {
        'group' => groups,
        'channel' => channels,
        _ => people,
      };
}

/// The one kind there was before the three.
const _oldChannel = 'sakina_messages';

/// The white mark, android/app/src/main/res/drawable/ic_notification.xml.
const _androidIcon = 'ic_notification';

const _initialization = InitializationSettings(
  android: AndroidInitializationSettings(_androidIcon),
  // Permission is asked by a screen, not at the start.
  iOS: DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  ),
);

/// A kind as Android's settings list it, named in [language].
AndroidNotificationChannel _channel(AlertKind kind, String language) {
  final words = L10n(Locale(language));
  return AndroidNotificationChannel(
    kind.channel,
    words.t(kind.title),
    description: words.t('app.push_channel_about'),
    importance: Importance.high,
  );
}

/// The language the app speaks, for what shows an alert without the app having
/// said: the chosen one, else the first of the phone's own that is spoken here,
/// else Russian.
Future<String> alertLanguage() async {
  final saved = (await SharedPreferences.getInstance()).getString('language');
  if (saved != null) return saved;
  final ours = {for (final locale in L10n.supportedLocales) locale.languageCode};
  for (final locale in WidgetsBinding.instance.platformDispatcher.locales) {
    if (ours.contains(locale.languageCode)) return locale.languageCode;
  }
  return L10n.fallbackLanguage;
}

/// The same number for the same chat in every run of the app, which a string's
/// hashCode does not promise.
int _stableId(String chatId) => chatId.codeUnits
    .fold(0, (hash, unit) => (hash * 31 + unit) & 0x3fffffff);

/// The lines of the phone's list of alerts that are Sakina's: one for each
/// chat, known by the chat.
///
/// An alert never carries a name or a text of a message.
class AlertLines {
  final _local = FlutterLocalNotificationsPlugin();

  /// The language the kinds were last named in.
  String? _named;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _local.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  /// [onPress] is told the chat of a line that is pressed while the app lives.
  Future<void> initialize(void Function(String chatId) onPress) async {
    await _local.initialize(
      _initialization,
      onDidReceiveNotificationResponse: (response) {
        final chatId = response.payload;
        if (chatId != null && chatId.isNotEmpty) onPress(chatId);
      },
    );
  }

  /// The chat of the line whose press opened the app.
  Future<String?> openedBy() async {
    final launch = await _local.getNotificationAppLaunchDetails();
    if (!(launch?.didNotificationLaunchApp ?? false)) return null;
    final chatId = launch?.notificationResponse?.payload;
    return chatId == null || chatId.isEmpty ? null : chatId;
  }

  /// Whether the phone lets Sakina show alerts, or null where that cannot be
  /// known.
  Future<bool?> allowed() async {
    final android = _android;
    if (android != null) return android.areNotificationsEnabled();
    return (await _ios?.checkPermissions())?.isEnabled;
  }

  /// Shows the phone's own question, where it has one.
  Future<void> askPermission() async {
    await _android?.requestNotificationsPermission();
    await _ios?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// Makes the three kinds, named in [language], or names them anew.
  Future<void> name(String language) async {
    if (language == _named) return;
    _named = language;
    try {
      final android = _android;
      if (android == null) return;
      await android.deleteNotificationChannel(_oldChannel);
      for (final kind in AlertKind.values) {
        await android.createNotificationChannel(_channel(kind, language));
      }
    } catch (err) {
      _named = null;
      debugPrint('alerts: kinds not named (${err.runtimeType})');
    }
  }

  /// The line of [chatId]: a new message takes the place of the one before it.
  Future<void> show(String chatId, AlertKind kind, String language) async {
    final words = L10n(Locale(language));
    final channel = _channel(kind, language);
    await _local.show(
      _stableId(chatId),
      words.t('arrival.app_name'),
      words.t(kind.body),
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          channelDescription: channel.description,
          icon: _androidIcon,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.message,
          tag: chatId,
        ),
        iOS: DarwinNotificationDetails(threadIdentifier: chatId),
      ),
      payload: chatId,
    );
  }

  /// Takes away the line of [chatId], whoever drew it: this app, or the system
  /// from a message of the server, which numbers its lines 0.
  Future<void> clear(String chatId) async {
    try {
      await _local.cancel(_stableId(chatId), tag: chatId);
      await _local.cancel(0, tag: chatId);
    } catch (err) {
      debugPrint('alerts: a line stayed (${err.runtimeType})');
    }
  }

  /// Takes away the lines that stand for one of [chatIds].
  Future<void> clearOf(Set<String> chatIds) async {
    try {
      for (final line in await _local.getActiveNotifications()) {
        final tag = line.tag;
        if (tag != null && chatIds.contains(tag)) {
          await _local.cancel(line.id ?? 0, tag: tag);
        }
      }
    } catch (err) {
      debugPrint('alerts: the lines were not looked at (${err.runtimeType})');
    }
  }

  Future<void> clearAll() async {
    try {
      await _local.cancelAll();
    } catch (err) {
      debugPrint('alerts: the lines stayed (${err.runtimeType})');
    }
  }
}

/// What has to be told of the chats to keep its lines true: a line goes when
/// its chat is read, here or on another phone.
abstract interface class FollowsChats {
  /// Null: nobody is signed in any more.
  void follow(ChatRepository? chats);
}

/// Watches the chats for what was read, and for what arrived.
class ChatsWatch {
  ChatsWatch(this.lines, {this.arrived});

  final AlertLines lines;

  /// Told of a chat in which somebody else has written something new.
  final void Function(ChatSummary chat)? arrived;

  ChatRepository? _chats;
  final _seen = <String, ({int last, int read})>{};

  /// Whether the chats of the phone were seen once: what is there at the start
  /// is not news.
  bool _primed = false;

  void follow(ChatRepository? chats) {
    if (identical(chats, _chats)) return;
    final before = _chats;
    before?.removeListener(_look);
    _chats = chats;
    _seen.clear();
    _primed = false;
    if (chats == null) {
      if (before != null) unawaited(lines.clearAll());
      return;
    }
    chats.addListener(_look);
    _look();
  }

  /// Stops watching and leaves the lines where they are.
  void stop() {
    _chats?.removeListener(_look);
    _chats = null;
  }

  /// The lines of everything that is read are taken away.
  Future<void> clearRead() async {
    final chats = _chats;
    if (chats == null || !_primed) return;
    await lines.clearOf({
      for (final chat in chats.chats)
        if (chat.unread == 0) chat.id,
    });
  }

  void _look() {
    final chats = _chats;
    if (chats != null && !chats.loading) see(chats.chats);
  }

  /// Compares [now] with what was seen the last time.
  void see(List<ChatSummary> now) {
    final chats = _chats;
    if (chats == null) return;
    for (final chat in now) {
      final before = _seen[chat.id];
      _seen[chat.id] = (last: chat.lastSeq, read: chat.readUpToSeq);
      if (!_primed) continue;
      if (before != null && chat.unread == 0 && chat.readUpToSeq > before.read) {
        unawaited(lines.clear(chat.id));
      } else if (chat.unread > 0 &&
          chat.lastSeq > (before?.last ?? 0) &&
          chat.lastMessage != null &&
          chat.lastMessage!.senderId != chats.selfId) {
        arrived?.call(chat);
      }
    }
    if (!_primed) {
      _primed = true;
      unawaited(clearRead());
    }
  }
}

/// Notifications for when the app is closed.
///
/// The socket only exists while the app is alive. Once Android or iOS suspends
/// it, delivery goes through FCM, which on iOS forwards to APNs: one
/// integration for both.
///
/// **What is inside a message is never in a notification.** The push carries a
/// chat id and a seq; the words on the lock screen are a general line in the
/// person's language, written by the server for the language sent with the
/// token. The app wakes, syncs and reads the message itself.
///
/// The person is asked by a screen, through [ask], and never at the start: until
/// then the state is [AlertsState.notAsked] and nothing is registered.
class PushService extends SakinaAlerts with WidgetsBindingObserver implements FollowsChats {
  PushService({
    required this.api,
    required this.onMessageForChat,
    required this.language,
  });

  final ApiClient api;

  /// Called when a push arrives for a chat, so the repository can sync it.
  final void Function(String chatId) onMessageForChat;

  /// The language the app speaks now: 'ru', 'tg' or 'en'.
  final String Function() language;

  final _lines = AlertLines();
  late final _watch = ChatsWatch(_lines);
  final _subscriptions = <StreamSubscription<Object?>>[];

  /// Turned off in the app. Kept, so that it stays off at the next start.
  static const _kOff = 'alerts_off';

  AlertsState _state = AlertsState.unavailable;
  @override
  AlertsState get state => _state;

  /// The language the server's copy of the token was last given in.
  String? _spoken;
  String? _deviceId;
  String? _token;

  /// The chat of the alert that opened the app, until somebody takes it.
  String? _opened;
  bool _disposed = false;

  /// Told of a tapped alert about a new sign-in, which leads to the devices.
  void Function()? onOpenDevices;
  bool _openedDevices = false;

  /// Whether such an alert opened the app, once.
  bool takeOpenedDevices() {
    final opened = _openedDevices;
    _openedDevices = false;
    return opened;
  }

  @override
  void follow(ChatRepository? chats) => _watch.follow(chats);

  void _setState(AlertsState state) {
    if (_disposed || _state == state) return;
    _state = state;
    notifyListeners();
  }

  /// Whether this build has what alerts need. Asked once: it does not change.
  Future<bool>? _prepared;

  /// False, never a throw, when the build carries no Firebase file: the app runs
  /// as before and is not notified.
  static Future<bool> prepare() async {
    try {
      WidgetsFlutterBinding.ensureInitialized();
      await Firebase.initializeApp();
      // Kept by the plugin, so it also serves when the app is not running.
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
      return true;
    } catch (err) {
      debugPrint('push: not in this build (${err.runtimeType})');
      return false;
    }
  }

  /// Somebody is signed in on this phone. Asks them nothing: when they have
  /// allowed alerts already, the server is told where to send them.
  Future<void> start(String deviceId) async {
    if (!await (_prepared ??= prepare())) return;
    if (_disposed) return;
    _deviceId = deviceId;
    if (_subscriptions.isEmpty) {
      WidgetsBinding.instance.addObserver(this);
      await _lines.initialize(_openChat);
      await _lookForOpener();
      _subscriptions.addAll([
        // Tokens change: after a reinstall, a restore, some system updates.
        FirebaseMessaging.instance.onTokenRefresh.listen((token) {
          if (_state == AlertsState.on) unawaited(_sendToken(token));
        }),
        // With the app open the socket delivers it; this only nudges the sync.
        FirebaseMessaging.onMessage.listen(_nudge),
        FirebaseMessaging.onMessageOpenedApp.listen((message) {
          _nudge(message);
          _tapped(message.data);
        }),
      ]);
    }
    await languageChanged();
    await refresh();
  }

  /// The alert the app was opened with, shown by the system or by us.
  Future<void> _lookForOpener() async {
    final message = await FirebaseMessaging.instance.getInitialMessage();
    final data = message?.data;
    if (data?['type'] == 'new_sign_in') {
      _openedDevices = true;
      return;
    }
    final chatId = data?['chat_id'];
    _opened = chatId is String ? chatId : await _lines.openedBy();
  }

  void _tapped(Map<String, dynamic> data) {
    if (data['type'] == 'new_sign_in') {
      final open = onOpenDevices;
      if (open == null) {
        _openedDevices = true;
      } else {
        open();
      }
      return;
    }
    final chatId = data['chat_id'];
    if (chatId is String && chatId.isNotEmpty) _openChat(chatId);
  }

  void _openChat(String chatId) {
    final open = onOpenChat;
    if (open == null) {
      _opened = chatId;
    } else {
      open(chatId);
    }
  }

  @override
  String? takeOpened() {
    final chatId = _opened;
    _opened = null;
    return chatId;
  }

  @override
  Future<void> refresh() async {
    if (_deviceId == null || _disposed) return;
    final settings = await FirebaseMessaging.instance.getNotificationSettings();
    await _look(settings.authorizationStatus);
  }

  @override
  Future<AlertsState> ask() async {
    if (_deviceId == null || _disposed) return _state;
    final settings = await FirebaseMessaging.instance.requestPermission();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_kAsked, true);
    if (_allows(settings.authorizationStatus)) await preferences.remove(_kOff);
    await _look(settings.authorizationStatus);
    return _state;
  }

  /// The phone was asked to ask. Android 13 says "denied" before that too.
  static const _kAsked = 'alerts_asked';

  static bool _allows(AuthorizationStatus status) =>
      status == AuthorizationStatus.authorized || status == AuthorizationStatus.provisional;

  /// Puts what the phone allows together with what the person chose here.
  Future<void> _look(AuthorizationStatus status) async {
    final preferences = await SharedPreferences.getInstance();
    if (!_allows(status)) {
      final asked = preferences.getBool(_kAsked) ?? false;
      final open = status == AuthorizationStatus.notDetermined ||
          defaultTargetPlatform == TargetPlatform.android && !asked;
      return _setState(open ? AlertsState.notAsked : AlertsState.denied);
    }
    // Allowed once without a question, as before Android 13: what takes that
    // away later is a refusal.
    await preferences.setBool(_kAsked, true);
    if (preferences.getBool(_kOff) ?? false) return _setState(AlertsState.off);
    _setState(AlertsState.on);
    await _register();
  }

  /// Gives the server this phone's address, once in a run.
  Future<void> _register() async {
    if (_token != null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      // On iOS the APNs token can lag behind just after launch; asking for it
      // first gives it the chance to arrive.
      if (Platform.isIOS) await messaging.getAPNSToken();
      final token = await messaging.getToken();
      if (token != null && _state == AlertsState.on) await _sendToken(token);
    } catch (err) {
      debugPrint('push: no token (${err.runtimeType})');
    }
  }

  @override
  Future<void> turnOn() async {
    await (await SharedPreferences.getInstance()).remove(_kOff);
    if (_state == AlertsState.notAsked) {
      await ask();
    } else {
      await refresh();
    }
  }

  /// Throws [ApiException] when the server was not told: alerts would go on.
  @override
  Future<void> turnOff() async {
    if (_deviceId == null) return;
    await api.clearPushToken();
    await (await SharedPreferences.getInstance()).setBool(_kOff, true);
    _token = null;
    _setState(AlertsState.off);
  }

  /// Brings the names of the kinds and the server's copy of the language up to
  /// date. Does nothing when the language is the one already told.
  ///
  /// Runs by itself when the app goes to the back or comes to the front, which
  /// is before any notification can be shown.
  Future<void> languageChanged() async {
    final now = language();
    if (now == _spoken) return;
    _spoken = now;
    await _lines.name(now);
    final token = _token;
    if (token != null) await _sendToken(token);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.resumed) {
      unawaited(languageChanged());
    }
    if (state == AppLifecycleState.resumed) unawaited(_watch.clearRead());
  }

  Future<void> _sendToken(String token) async {
    final deviceId = _deviceId;
    if (deviceId == null) return;
    _token = token;
    try {
      // `fcm` for both platforms. The client adds the language.
      await api.registerPushToken(
        deviceId: deviceId,
        token: token,
        provider: 'fcm',
      );
    } catch (err) {
      debugPrint('push: token not registered (${err.runtimeType})');
    }
  }

  void _nudge(RemoteMessage message) {
    final chatId = message.data['chat_id'];
    if (chatId is String) onMessageForChat(chatId);
  }

  /// Nobody is signed in here any more.
  Future<void> stop() async {
    _token = null;
    _deviceId = null;
    _opened = null;
    _openedDevices = false;
    _spoken = null;
    _watch.follow(null);
    WidgetsBinding.instance.removeObserver(this);
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await _lines.clearAll();
    // The next person on this phone says for themselves.
    await (await SharedPreferences.getInstance()).remove(_kOff);
  }

  @override
  void dispose() {
    _disposed = true;
    _watch.stop();
    WidgetsBinding.instance.removeObserver(this);
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    super.dispose();
  }
}

/// The kind of a chat as the phone has it written down, for when the app is not
/// running: read beside the app's own connection, and closed again.
Future<String?> _keptKind(String chatId) async {
  Database? store;
  try {
    // The name AppConfig gives the store of the real app.
    final path = p.join(await getDatabasesPath(), 'sakina.db');
    if (!await databaseExists(path)) return null;
    store = await openDatabase(path, readOnly: true, singleInstance: false);
    final rows = await store.query('chats', columns: ['kind'], where: 'id = ?', whereArgs: [chatId]);
    return rows.firstOrNull?['kind'] as String?;
  } catch (err) {
    debugPrint('push: the chat was not looked up (${err.runtimeType})');
    return null;
  } finally {
    await store?.close();
  }
}

/// Runs in its own isolate when a push arrives and the app is not in front.
/// It must be a top-level function: the plugin finds it by name.
///
/// A push that carries its own notification has already been shown by the
/// system, so only one without it is shown here: a general line in the saved
/// language, never anything from the message.
@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  final chatId = message.data['chat_id'];
  if (message.notification != null || chatId is! String) return;

  WidgetsFlutterBinding.ensureInitialized();
  final language = await alertLanguage();
  final lines = AlertLines();
  await lines.initialize((_) {});
  await lines.show(chatId, AlertKind.of(await _keptKind(chatId)), language);
}
