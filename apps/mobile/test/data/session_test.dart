// What is kept between two starts of the app, and where.
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/app_config.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/session.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/token_vault.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A vault that takes nothing.
class _FullVault extends MemoryTokenVault {
  @override
  Future<void> write(VaultTokens tokens) async => throw StateError('full');
}

/// A vault that cannot be read the first [failures] times.
class _BusyVault extends MemoryTokenVault {
  _BusyVault(this.failures) : super((access: 'access', refresh: 'refresh'));

  int failures;

  @override
  Future<VaultTokens?> read() async =>
      failures-- > 0 ? throw StateError('busy') : super.read();
}

void main() {
  test('a vault that is busy for a moment is asked again', () async {
    SharedPreferences.setMockInitialValues({'user_id': 'u1'});
    final session = await Session.load(vault: _BusyVault(2));
    expect(session.isAuthenticated, isTrue);
    expect(session.accessToken, 'access');
  });

  test('a vault that cannot be read keeps its tokens for the next start', () async {
    SharedPreferences.setMockInitialValues({'user_id': 'u1'});
    final vault = _BusyVault(3);
    final session = await Session.load(vault: vault);
    expect(session.isAuthenticated, isFalse);
    expect((await Session.load(vault: vault)).isAuthenticated, isTrue);
  });

  test('tokens found in the preferences are moved to the vault', () async {
    SharedPreferences.setMockInitialValues({
      'device_id': 'device',
      'user_id': 'me',
      'access_token': 'access',
      'refresh_token': 'refresh',
    });
    final vault = MemoryTokenVault();
    final session = await Session.load(vault: vault);
    expect(session.isAuthenticated, isTrue);
    expect(session.accessToken, 'access');
    expect(session.deviceId, 'device');
    expect(await vault.read(), (access: 'access', refresh: 'refresh'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), {'device_id', 'user_id'});
  });

  test('tokens the vault does not take stay where they are and still work', () async {
    SharedPreferences.setMockInitialValues({
      'user_id': 'me',
      'access_token': 'access',
      'refresh_token': 'refresh',
    });
    final session = await Session.load(vault: _FullVault());
    expect(session.isAuthenticated, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('refresh_token'), 'refresh');
  });

  test('tokens of nobody are removed from the vault', () async {
    SharedPreferences.setMockInitialValues({});
    final vault = MemoryTokenVault((access: 'access', refresh: 'refresh'));
    final session = await Session.load(vault: vault);
    expect(session.isAuthenticated, isFalse);
    expect(await vault.read(), isNull);
  });

  test('a sign-in is kept, and only the settings of the phone outlive it', () async {
    SharedPreferences.setMockInitialValues({});
    final vault = MemoryTokenVault();
    final session = await Session.load(vault: vault);
    await session.save(
      accessToken: 'access',
      refreshToken: 'refresh',
      user: const PublicUser(id: 'me', displayName: 'Ман'),
    );
    await session.setLanguage('tg');
    await session.setTheme('night');
    await session.setTextSize(1.3);
    final device = session.deviceId;

    final again = await Session.load(vault: vault);
    expect(again.isAuthenticated, isTrue);
    expect(again.displayName, 'Ман');

    await again.clear();
    expect(await vault.read(), isNull);
    final later = await Session.load(vault: vault);
    expect(later.isAuthenticated, isFalse);
    expect(later.userId, isNull);
    expect(later.displayName, isNull);
    expect(later.deviceId, device);
    expect(later.language, 'tg');
    expect(later.theme, 'night');
    expect(later.textSize, 1.3);
  });

  test('a version the server turned away is remembered until it is taken again', () async {
    SharedPreferences.setMockInitialValues({});
    final session = await Session.load(vault: MemoryTokenVault());
    expect(session.tooOld(SocketStatus.disconnected), isFalse);

    await session.hearOfVersion(SocketStatus.mustUpdate);
    final again = await Session.load(vault: MemoryTokenVault());
    expect(again.tooOld(SocketStatus.disconnected), isTrue);
    expect(again.tooOld(SocketStatus.connecting), isTrue);
    expect(again.tooOld(SocketStatus.connected), isFalse);

    // Signing out does not make the app newer.
    await again.clear();
    expect(again.tooOld(SocketStatus.disconnected), isTrue);

    await again.hearOfVersion(SocketStatus.connecting);
    expect(again.tooOld(SocketStatus.disconnected), isTrue);
    await again.hearOfVersion(SocketStatus.connected);
    expect(again.tooOld(SocketStatus.disconnected), isFalse);
  });

  test('another version is not held to what was said of the one before', () async {
    SharedPreferences.setMockInitialValues({'too_old_version': '0.0.0'});
    final session = await Session.load(vault: MemoryTokenVault());
    expect(session.tooOld(SocketStatus.disconnected), isFalse);
  });

  test('the address of the shop is an https one or none', () {
    expect(AppConfig.shopAddress('https://shop.example/sakina'),
        Uri.parse('https://shop.example/sakina'));
    for (final bad in ['', 'http://shop.example', 'market://details?id=tj', 'https://', 'shop']) {
      expect(AppConfig.shopAddress(bad), isNull, reason: bad);
    }
  });

  test('the text size stays between 1 and 1.5, or follows the phone', () async {
    SharedPreferences.setMockInitialValues({});
    final session = await Session.load(vault: MemoryTokenVault());
    expect(session.textSize, isNull);
    await session.setTextSize(3);
    expect(session.textSize, 1.5);
    await session.setTextSize(null);
    expect(session.textSize, isNull);
  });

  test('a release build takes https and wss and nothing else', () {
    void check(String api, String ws) =>
        AppConfig.checkReleaseAddresses(apiUrl: api, wsUrl: ws);
    check('https://api.example.com', 'wss://ws.example.com/ws');
    for (final (api, ws) in [
      ('', ''),
      ('http://api.example.com', 'wss://ws.example.com/ws'),
      ('https://api.example.com', 'ws://ws.example.com/ws'),
      ('https://', 'wss://ws.example.com/ws'),
    ]) {
      expect(() => check(api, ws), throwsStateError, reason: '$api $ws');
    }
  });
}
