import 'package:flutter/foundation.dart';

/// Whether this phone may ring for a message.
///
/// [unavailable]: this build cannot. [notAsked]: nobody has asked the person
/// yet. [off]: turned off in the app. [denied]: the phone refuses, and only its
/// own settings change that.
enum AlertsState { unavailable, notAsked, on, off, denied }

/// The alerts of this phone, as the screens see them.
abstract class SakinaAlerts extends ChangeNotifier {
  AlertsState get state;

  /// Shows the phone's own question, when it was not shown before, and gives
  /// what came of it.
  Future<AlertsState> ask();

  Future<void> turnOn();
  Future<void> turnOff();

  /// Looks again at what the phone allows: its settings may have been changed
  /// while the app was away.
  Future<void> refresh();

  /// The chat of the alert that opened the app, once.
  String? takeOpened();

  /// Told of an alert that is tapped while the app is alive.
  void Function(String chatId)? onOpenChat;
}

/// A build without the files alerts need, and a phone where they cannot work.
class NoAlerts extends SakinaAlerts {
  @override
  AlertsState get state => AlertsState.unavailable;

  @override
  Future<AlertsState> ask() async => state;

  @override
  Future<void> turnOn() async {}

  @override
  Future<void> turnOff() async {}

  @override
  Future<void> refresh() async {}

  @override
  String? takeOpened() => null;
}
