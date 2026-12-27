import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'l10n.dart';

const _channelId = 'sakina_messages';

/// The white mark, android/app/src/main/res/drawable/ic_notification.xml.
const _androidIcon = 'ic_notification';

/// The channel as Android's settings list it, named in [language].
AndroidNotificationChannel _channel(String language) {
  final words = L10n(Locale(language));
  return AndroidNotificationChannel(
    _channelId,
    words.t('app.push_channel'),
    description: words.t('app.push_channel_about'),
    importance: Importance.high,
  );
}

const _initialization = InitializationSettings(
  android: AndroidInitializationSettings(_androidIcon),
  // Asked for through FirebaseMessaging in [PushService.start], not here.
  iOS: DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  ),
);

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
class PushService with WidgetsBindingObserver {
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

  final _local = FlutterLocalNotificationsPlugin();
  final _subscriptions = <StreamSubscription<Object?>>[];

  /// The language the channel was last named in.
  String? _spoken;
  String? _deviceId;
  String? _token;

  /// Call once before [start]. False, never a throw, when the build carries no
  /// Firebase file: the app runs as before and is not notified.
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

  /// Returns false when the person declined notifications: a choice, not an
  /// error. They see messages when they open the app.
  Future<bool> start(String deviceId) async {
    _deviceId = deviceId;
    await _local.initialize(_initialization);
    await languageChanged();
    WidgetsBinding.instance.addObserver(this);

    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final granted =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
    if (!granted) return false;

    // On iOS the APNs token can lag behind just after launch; asking for it
    // first gives it the chance to arrive.
    if (Platform.isIOS) await messaging.getAPNSToken();
    final token = await messaging.getToken();
    if (token != null) await _sendToken(token);

    // Tokens change: after a reinstall, a restore, some system updates.
    _subscriptions.addAll([
      messaging.onTokenRefresh.listen((token) => unawaited(_sendToken(token))),
      // With the app open the socket delivers it; this only nudges the sync.
      FirebaseMessaging.onMessage.listen(_nudge),
      FirebaseMessaging.onMessageOpenedApp.listen(_nudge),
    ]);
    return true;
  }

  /// Brings the channel's name and the server's copy of the language up to
  /// date. Does nothing when the language is the one already told.
  ///
  /// Runs by itself when the app goes to the back or comes to the front, which
  /// is before any notification can be shown.
  Future<void> languageChanged() async {
    final now = language();
    if (now == _spoken) return;
    _spoken = now;
    try {
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_channel(now));
    } catch (err) {
      _spoken = null;
      debugPrint('push: channel not named (${err.runtimeType})');
    }
    final token = _token;
    if (token != null) await _sendToken(token);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.resumed) {
      unawaited(languageChanged());
    }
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

  Future<void> dispose() async {
    WidgetsBinding.instance.removeObserver(this);
    _token = null;
    _deviceId = null;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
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
  final preferences = await SharedPreferences.getInstance();
  final language = preferences.getString('language') ?? L10n.fallbackLanguage;
  final words = L10n(Locale(language));
  final channel = _channel(language);

  final local = FlutterLocalNotificationsPlugin();
  await local.initialize(_initialization);
  await local.show(
    _stableId(chatId),
    words.t('arrival.app_name'),
    words.t('push_new_message'),
    NotificationDetails(
      android: AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        icon: _androidIcon,
        importance: Importance.high,
        priority: Priority.high,
        // One notification to a chat, replaced rather than stacked.
        tag: chatId,
      ),
      iOS: const DarwinNotificationDetails(threadIdentifier: 'sakina'),
    ),
    payload: chatId,
  );
}

/// The same number for the same chat in every run of the app, which a string's
/// hashCode does not promise.
int _stableId(String chatId) => chatId.codeUnits
    .fold(0, (hash, unit) => (hash * 31 + unit) & 0x3fffffff);
