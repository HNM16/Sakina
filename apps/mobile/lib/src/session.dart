import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import 'account_models.dart';
import 'app_version.dart';
import 'models.dart';
import 'socket_client.dart';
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
  static const _kEmail = 'email';
  static const _kNameless = 'arrival.nameless';
  static const _kNameDraft = 'arrival.name_draft';
  static const _kLanguage = 'language';
  static const _kTheme = 'theme';
  static const _kTextSize = 'text_size';

  /// The version of the app the server turned away.
  static const _kTooOld = 'too_old_version';

  /// Where the tokens were before there was a vault.
  static const _kAccessToken = 'access_token';
  static const _kRefreshToken = 'refresh_token';

  /// How the app looks on this phone, and whether somebody is signed in: all that
  /// is needed to draw something before the rest is read. Never throws; what
  /// cannot be read is as on a new phone.
  static Future<({String? theme, String? language, double? textSize, bool known})>
      look() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (
        theme: prefs.getString(_kTheme),
        language: prefs.getString(_kLanguage),
        textSize: prefs.getDouble(_kTextSize),
        known: prefs.getString(_kUserId) != null && prefs.getString(_kNameless) == null,
      );
    } catch (err) {
      debugPrint('the settings could not be read (${err.runtimeType})');
      return (theme: null, language: null, textSize: null, known: false);
    }
  }

  static Future<Session> load({TokenVault? vault}) async {
    final prefs = await SharedPreferences.getInstance();
    final session = Session._(prefs, vault ?? SecureTokenVault());
    if (prefs.getString(_kDeviceId) == null) {
      await prefs.setString(_kDeviceId, const Uuid().v4());
    }
    await session._readVault();
    return session;
  }

  /// Before the second and the third try to read the vault. A key store can be
  /// busy for a moment, just after the phone was started say.
  static const _patience = [Duration(milliseconds: 150), Duration(milliseconds: 600)];

  Future<void> _readVault() async {
    for (var tries = 0;; tries += 1) {
      try {
        _tokens = await _vault.read();
        break;
      } catch (err) {
        debugPrint('the vault could not be read (${err.runtimeType})');
        if (tries == _patience.length) break;
        await Future<void>.delayed(_patience[tries]);
      }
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

  /// Whether the page for a version that is too old belongs over the app: the
  /// server says so now, or said so of this version before and has not taken it
  /// since. So it is there at the start, before the server has been asked.
  ///
  /// It is of the install, as the device id is: signing out leaves it.
  bool tooOld(SocketStatus connection) =>
      connection == SocketStatus.mustUpdate ||
      (connection != SocketStatus.connected &&
          _prefs.getString(_kTooOld) == appVersion);

  /// Keeps what the server says of this version. Another version is not held to
  /// it, and one that is taken again is forgotten.
  Future<void> hearOfVersion(SocketStatus connection) async {
    if (connection == SocketStatus.mustUpdate) {
      if (_prefs.getString(_kTooOld) != appVersion) {
        await _prefs.setString(_kTooOld, appVersion);
      }
    } else if (connection == SocketStatus.connected && _prefs.containsKey(_kTooOld)) {
      await _prefs.remove(_kTooOld);
    }
  }

  String get deviceId => _prefs.getString(_kDeviceId)!;
  String? get accessToken => _tokens?.access;
  String? get refreshToken => _tokens?.refresh;
  String? get userId => _prefs.getString(_kUserId);
  String? get displayName => _prefs.getString(_kDisplayName);

  /// The address the codes for this account go to.
  String? get email => _prefs.getString(_kEmail);

  bool get isAuthenticated => accessToken != null && userId != null;

  /// Set from the moment somebody without a name is signed in until they have
  /// said one: how they came here. The app may be closed in between, and the
  /// question is the first thing they see when it is opened again.
  Arrival? get nameless {
    final kept = _prefs.getString(_kNameless);
    if (kept == null) return null;
    return Arrival.fromJson(Map<String, dynamic>.from(jsonDecode(kept) as Map));
  }

  Future<void> setNameless(Arrival? arrival) async {
    if (arrival == null) {
      await _prefs.remove(_kNameless);
      await _prefs.remove(_kNameDraft);
    } else {
      await _prefs.setString(_kNameless, jsonEncode(arrival.toJson()));
    }
  }

  /// What stands at the question for a name and has not been said yet: the
  /// words of the field, and where the chosen photo is. It is only for showing
  /// again. Nothing sends it, and it goes with the question, the sign-in and the
  /// account.
  ({String name, String? photo})? get nameDraft {
    final kept = _prefs.getString(_kNameDraft);
    if (kept == null) return null;
    final draft = jsonDecode(kept) as Map;
    return (name: draft['name'] as String, photo: draft['photo'] as String?);
  }

  Future<void> setNameDraft({required String name, String? photo}) =>
      _prefs.setString(_kNameDraft, jsonEncode({'name': name, 'photo': photo}));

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

  Future<void> setEmail(String email) => _prefs.setString(_kEmail, email);

  /// The refresh token of a sign-out the server has not heard of yet.
  Future<String?> goodbye() async {
    try {
      return await _vault.readGoodbye();
    } catch (err) {
      debugPrint('the vault could not be read (${err.runtimeType})');
      return null;
    }
  }

  Future<void> keepGoodbye(String? token) async {
    try {
      await _vault.writeGoodbye(token);
    } catch (err) {
      debugPrint('the vault could not be written (${err.runtimeType})');
    }
  }

  Future<void> save({
    required String accessToken,
    required String refreshToken,
    required PublicUser user,
  }) async {
    _tokens = (access: accessToken, refresh: refreshToken);
    await _keep(_tokens!);
    // To the server this phone has one sign-in, and this is it now.
    await keepGoodbye(null);
    if (user.id != userId) await _prefs.remove(_kNameDraft);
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
    for (final key in [
      _kAccessToken,
      _kRefreshToken,
      _kUserId,
      _kDisplayName,
      _kEmail,
      _kNameless,
      _kNameDraft,
    ]) {
      await _prefs.remove(key);
    }
  }
}
