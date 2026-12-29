import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../alerts.dart';
import '../chat_repository.dart';
import '../models.dart';
import '../push_service.dart';

/// The alerts of the trial app. No server can send it one, so it shows its own
/// when a message comes while the app is not in front: with the same words,
/// kinds, lines and press as the real app.
class DemoAlerts extends SakinaAlerts with WidgetsBindingObserver implements FollowsChats {
  DemoAlerts({this.onAway, AlertLines? lines}) : _lines = lines ?? AlertLines();

  /// Told when the app has left the front with alerts on, for the trial server
  /// to write something a little later.
  final void Function()? onAway;

  final AlertLines _lines;
  late final _watch = ChatsWatch(_lines, arrived: _arrived);

  static const _kOff = 'demo_alerts_off';
  static const _kAsked = 'demo_alerts_asked';

  AlertsState _state = AlertsState.unavailable;
  @override
  AlertsState get state => _state;

  String? _opened;
  Future<bool>? _ready;
  bool _disposed = false;
  ChatRepository? _chats;

  /// Looks into the store while nobody looks at the app. The repository tells
  /// of news with the next frame, and a hidden app draws none.
  Timer? _looking;

  /// Set once the app has left the front, until it is back: on its way back it
  /// passes through the states it left by.
  bool _left = false;
  static const _every = Duration(seconds: 2);

  Future<bool> _prepare() => _ready ??= () async {
        try {
          WidgetsFlutterBinding.ensureInitialized();
          await _lines.initialize(_press);
          _opened ??= await _lines.openedBy();
          WidgetsBinding.instance.addObserver(this);
          return true;
        } catch (err) {
          // A phone without the plugin, or a test without one.
          debugPrint('alerts: not on this phone (${err.runtimeType})');
          return false;
        }
      }();

  void _setState(AlertsState state) {
    if (_disposed || _state == state) return;
    _state = state;
    notifyListeners();
  }

  void _press(String chatId) {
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
    if (_disposed || !await _prepare()) return;
    final allowed = await _lines.allowed();
    if (allowed == null) return _setState(AlertsState.unavailable);
    final preferences = await SharedPreferences.getInstance();
    if (!allowed) {
      final asked = preferences.getBool(_kAsked) ?? false;
      return _setState(asked ? AlertsState.denied : AlertsState.notAsked);
    }
    // Allowed once without a question, as before Android 13: what takes that
    // away later is a refusal.
    await preferences.setBool(_kAsked, true);
    if (preferences.getBool(_kOff) ?? false) return _setState(AlertsState.off);
    await _lines.name(await alertLanguage());
    _setState(AlertsState.on);
  }

  @override
  Future<AlertsState> ask() async {
    if (_disposed || !await _prepare()) return _state;
    await _lines.askPermission();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_kAsked, true);
    if (await _lines.allowed() ?? false) await preferences.remove(_kOff);
    await refresh();
    return _state;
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

  @override
  Future<void> turnOff() async {
    await (await SharedPreferences.getInstance()).setBool(_kOff, true);
    _setState(AlertsState.off);
  }

  @override
  void follow(ChatRepository? chats) {
    if (chats == null) _rest();
    _chats = chats;
    _watch.follow(chats);
  }

  void _rest() {
    _looking?.cancel();
    _looking = null;
  }

  Future<void> _lookIntoStore() async {
    final chats = _chats;
    if (chats == null) return;
    try {
      final now = await chats.store.loadChats();
      if (identical(chats, _chats) && _away) _watch.see(now);
    } catch (err) {
      debugPrint('alerts: the chats were not looked at (${err.runtimeType})');
    }
  }

  /// Whether nobody is looking at the app.
  bool get _away {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached;
  }

  void _arrived(ChatSummary chat) {
    if (!_away || _state != AlertsState.on || chat.muted) return;
    unawaited(() async {
      try {
        await _lines.show(chat.id, AlertKind.of(chat.kind), await alertLanguage());
      } catch (err) {
        debugPrint('alerts: not shown (${err.runtimeType})');
      }
    }());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
        if (_left) return;
        _left = true;
        // The names follow a change of language before anything is shown.
        unawaited(alertLanguage().then(_lines.name));
        _looking ??= Timer.periodic(_every, (_) => unawaited(_lookIntoStore()));
        if (_state == AlertsState.on) onAway?.call();
      case AppLifecycleState.resumed:
        _left = false;
        _rest();
        unawaited(refresh());
        unawaited(_watch.clearRead());
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _rest();
    _watch.stop();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
