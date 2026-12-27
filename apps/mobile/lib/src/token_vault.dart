import 'package:flutter_secure_storage/flutter_secure_storage.dart';

typedef VaultTokens = ({String access, String refresh});

/// Where the two sign-in tokens are kept between runs.
abstract interface class TokenVault {
  Future<VaultTokens?> read();
  Future<void> write(VaultTokens tokens);
  Future<void> clear();
}

/// The phone's own key store: Keychain on an iPhone, Keystore on Android.
///
/// The Keychain item can be read after the phone was unlocked once since it
/// was started, so a notification that wakes the app finds it, and it stays on
/// this device.
class SecureTokenVault implements TokenVault {
  SecureTokenVault();

  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
  );

  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';

  @override
  Future<VaultTokens?> read() async {
    final access = await _storage.read(key: _kAccess);
    final refresh = await _storage.read(key: _kRefresh);
    if (access == null || refresh == null) return null;
    return (access: access, refresh: refresh);
  }

  @override
  Future<void> write(VaultTokens tokens) async {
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
}
