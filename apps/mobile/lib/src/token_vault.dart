import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef VaultTokens = ({String access, String refresh});

/// Where the two sign-in tokens are kept between runs.
abstract interface class TokenVault {
  Future<VaultTokens?> read();
  Future<void> write(VaultTokens tokens);
  Future<void> clear();

  /// The refresh token of a sign-out the server has not heard of yet. [clear]
  /// leaves it.
  Future<String?> readGoodbye();
  Future<void> writeGoodbye(String? token);
}

/// The phone's own key store: Keychain on an iPhone, Keystore on Android.
///
/// The Keychain item can be read after the phone was unlocked once since it
/// was started, so a notification that wakes the app finds it, and it stays on
/// this device. A read that fails changes nothing in it: the same tokens are
/// there for the next one.
class SecureTokenVault implements TokenVault {
  SecureTokenVault();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: false),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
  );

  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';
  static const _kGoodbye = 'goodbye_token';

  @override
  Future<VaultTokens?> read() async {
    final access = await _storage.read(key: _kAccess);
    final refresh = await _storage.read(key: _kRefresh);
    if (access == null || refresh == null) return null;
    return (access: access, refresh: refresh);
  }

  @override
  Future<void> write(VaultTokens tokens) async {
    try {
      await _write(tokens);
    } catch (_) {
      // What is in it cannot be used any more. It is begun anew.
      await _storage.deleteAll();
      await _write(tokens);
    }
  }

  Future<void> _write(VaultTokens tokens) async {
    // The refresh token first: with a new one and an old access token the next
    // request renews the pair, and the other way round it could not.
    await _storage.write(key: _kRefresh, value: tokens.refresh);
    await _storage.write(key: _kAccess, value: tokens.access);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _kAccess);
    await _storage.delete(key: _kRefresh);
  }

  @override
  Future<String?> readGoodbye() => _storage.read(key: _kGoodbye);

  @override
  Future<void> writeGoodbye(String? token) => token == null
      ? _storage.delete(key: _kGoodbye)
      : _storage.write(key: _kGoodbye, value: token);
}

/// Kept in memory only: the tests and the version without a server.
class MemoryTokenVault implements TokenVault {
  MemoryTokenVault([this._tokens]);

  VaultTokens? _tokens;

  @override
  Future<VaultTokens?> read() async => _tokens;

  @override
  Future<void> write(VaultTokens tokens) async => _tokens = tokens;

  @override
  Future<void> clear() async => _tokens = null;

  String? _goodbye;

  @override
  Future<String?> readGoodbye() async => _goodbye;

  @override
  Future<void> writeGoodbye(String? token) async => _goodbye = token;
}
