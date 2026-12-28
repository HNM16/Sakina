import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../chat_repository.dart';
import '../../../../motion.dart';

/// Messages that were not sent and were deleted a moment ago.
///
/// While the page still offers to undo it they are only not shown. They are gone
/// for good a while after, whether their chat is open then or not.
class TakenBack extends ChangeNotifier {
  TakenBack._(this._repository);

  static final _of = Expando<TakenBack>();

  static TakenBack of(ChatRepository repository) =>
      _of[repository] ??= TakenBack._(repository);

  final ChatRepository _repository;
  final _waits = <String, Timer>{};

  /// Longer than the notice can stay that offers to undo it.
  static final _patience = SakinaMotion.bringBack * 3;

  /// The `clientId`s of what is not shown.
  Set<String> get hidden => {..._waits.keys};

  bool get isEmpty => _waits.isEmpty;

  void take(String chatId, String clientId) {
    _waits[clientId]?.cancel();
    _waits[clientId] = Timer(_patience, () {
      _waits.remove(clientId);
      unawaited(_gone(chatId, clientId));
    });
    notifyListeners();
  }

  /// Shows it again.
  void giveBack(String clientId) {
    _waits.remove(clientId)?.cancel();
    notifyListeners();
  }

  Future<void> _gone(String chatId, String clientId) async {
    try {
      await _repository.discard(chatId, clientId);
    } catch (_) {
      // The chat or the account is gone, and the message with it.
    }
    notifyListeners();
  }
}
