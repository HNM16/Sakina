// A name and a photo chosen without a connection. They are kept on the phone
// and sent once, when the server can be reached.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../api_account.dart';
import '../../api_client.dart';
import '../../session.dart';
import 'try_again.dart';

abstract final class NameLater {
  static const _key = 'arrival.name_to_send';

  static TryAgain? _again;
  static bool _sending = false;

  /// Keeps what was chosen for the account [userId].
  static Future<void> keep(String userId, {String? name, String? photo}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({'user': userId, 'name': name, 'photo': photo}),
    );
  }

  /// Sends what is kept, and tries again until that is done. It may be called
  /// at any time: with nothing kept it does nothing.
  static Future<void> send(ApiClient api, Session session) async {
    if (_sending) return;
    _sending = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return _done();
      final kept = jsonDecode(raw) as Map<String, dynamic>;
      // Somebody else is signed in by now, or nobody.
      if (session.userId != kept['user'] || api.refreshToken == null) {
        await prefs.remove(_key);
        return _done();
      }
      try {
        final name = kept['name'] as String?;
        if (name != null) {
          await api.changeMe({'display_name': name});
          kept['name'] = null;
          await prefs.setString(_key, jsonEncode(kept));
        }
        final photo = kept['photo'] as String?;
        if (photo != null && File(photo).existsSync()) {
          await api.setMyPhoto(await api.uploadPhoto(photo));
        }
      } on ApiException catch (err) {
        if (err.isNetwork) {
          (_again ??= TryAgain(() => unawaited(send(api, session)))).arm();
          return;
        }
        // The server will not take it, now or later.
        debugPrint('the name or the photo was refused (${err.code})');
      }
      await prefs.remove(_key);
      _done();
    } finally {
      _sending = false;
    }
  }

  static void _done() {
    _again?.stop();
    _again = null;
  }

  /// Forgets the tries of this run.
  @visibleForTesting
  static void forget() {
    _done();
    _sending = false;
  }
}
