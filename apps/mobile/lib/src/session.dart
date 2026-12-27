import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'models.dart';
import 'token_vault.dart';

/// Persisted credentials and device identity.
///
/// `deviceId` is generated once per install and never changes. It is what makes
/// this install addressable on its own: sessions, push tokens and per-device
/// revocation all hang off it.
///
/// The two tokens are kept in a [TokenVault], everything else in preferences.
/// The vault is read once, in [load], and the getters answer from memory.
class Session {
  Session._(this._prefs, this._vault);

  final SharedPreferences _prefs;
  final TokenVault _vault;
  VaultTokens? _tokens;

  static const _kDeviceId = 'device_id';
  static const _kUserId = 'user_id';
  static const _kDisplayName = 'display_name';
  static const _kLanguage = 'language';
  static const _kTheme = 'theme';
  static const _kTextSize = 'text_size';

  /// Where the tokens were before there was a vault.
  static const _kAccessToken = 'access_token';
  static const _kRefreshToken = 'refresh_token';

  static Future<Session> load({TokenVault? vault}) async {
    final prefs = await SharedPreferences.getInstance();
    final session = Session._(prefs, vault ?? SecureTokenVault());
    if (prefs.getString(_kDeviceId) == null) {
      await prefs.setString(_kDeviceId, const Uuid().v4());
    }
    await session._readVault();
    return session;
  }

  Future<void> _readVault() async {
    try {
      _tokens = await _vault.read();
    } catch (err) {
      debugPrint('the vault could not be read (${err.runtimeType})');
    }

    final access = _prefs.getString(_kAccessToken);
    final refresh = _prefs.getString(_kRefreshToken);
    if (_tokens == null && access != null && refresh != null) {
      _tokens = (access: access, refresh: refresh);
      // Left where they are when the vault does not take them: the next start
      // tries again.
      if (!await _keep(_tokens!)) return;
    }
    await _prefs.remove(_kAccessToken);
    await _prefs.remove(_kRefreshToken);

    // A phone's key store can outlive the app. Tokens that belong to nobody
    // here are from an installation before this one.
    if (_tokens != null && userId == null) {
      _tokens = null;
      await _empty();
    }
  }

  Future<bool> _keep(VaultTokens tokens) async {
    try {
      await _vault.write(tokens);
      return true;
    } catch (err) {
      debugPrint('the vault could not be written (${err.runtimeType})');
      return false;
    }
  }

  Future<void> _empty() async {
    try {
      await _vault.clear();
    } catch (err) {
      debugPrint('the vault could not be emptied (${err.runtimeType})');
    }
  }

  String get deviceId => _prefs.getString(_kDeviceId)!;
  String? get accessToken => _tokens?.access;
  String? get refreshToken => _tokens?.refresh;
  String? get userId => _prefs.getString(_kUserId);
  String? get displayName => _prefs.getString(_kDisplayName);

  bool get isAuthenticated => accessToken != null && userId != null;

  /// The language the user picked, or null to follow the phone.
  ///
  /// Survives sign-out along with the device id: someone who chose Tajik on a
  /// Russian-locale handset should not have to choose it again after signing
  /// back in.
  String? get language => _prefs.getString(_kLanguage);

  /// The theme the user picked, or null to follow the phone.
  ///
  /// Stored as the theme's id rather than its index: a list position changes
  /// the moment a theme is inserted above it, and the setting would silently
  /// become a different theme on update.
  String? get theme => _prefs.getString(_kTheme);

  static const smallestText = 1.0;
  static const largestText = 1.5;

  /// The text size the person picked, 1.0 to 1.5, or null to follow the phone.
  double? get textSize => _prefs.getDouble(_kTextSize)?.clamp(smallestText, largestText);

  Future<void> setTextSize(double? value) async {
    if (value == null) {
      await _prefs.remove(_kTextSize);
    } else {
      await _prefs.setDouble(_kTextSize, value.clamp(smallestText, largestText));
    }
  }

  Future<void> setTheme(String? id) async {
    if (id == null) {
      await _prefs.remove(_kTheme);
    } else {
      await _prefs.setString(_kTheme, id);
    }
  }

  Future<void> setLanguage(String? code) async {
    if (code == null) {
      await _prefs.remove(_kLanguage);
    } else {
      await _prefs.setString(_kLanguage, code);
    }
  }

  Future<void> setDisplayName(String name) => _prefs.setString(_kDisplayName, name);

  Future<void> save({
    required String accessToken,
    required String refreshToken,
    required PublicUser user,
  }) async {
    _tokens = (access: accessToken, refresh: refreshToken);
    await _keep(_tokens!);
    await _prefs.setString(_kUserId, user.id);
    await _prefs.setString(_kDisplayName, user.displayName);
  }

  Future<void> updateTokens({required String accessToken, required String refreshToken}) async {
    _tokens = (access: accessToken, refresh: refreshToken);
    await _keep(_tokens!);
  }

  Future<void> clear() async {
    // The device id, the language, the theme and the text size survive
    // sign-out: one identifies the install, the others are preferences of the
    // person holding it.
    _tokens = null;
    await _empty();
    for (final key in [_kAccessToken, _kRefreshToken, _kUserId, _kDisplayName]) {
      await _prefs.remove(key);
    }
  }
}
