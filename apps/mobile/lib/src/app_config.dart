import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'alerts.dart';
import 'network.dart';
import 'token_vault.dart';
import 'wire.dart';

/// Puts something of its own before [firstScreen]. [setLanguage] is the app's
/// own setting: what is chosen with it is kept and shown at once.
typedef Introduce = Widget Function(
  BuildContext context,
  Widget firstScreen,
  Future<void> Function(String? code) setLanguage,
);

/// Everything about the app that differs between the real one, the version
/// without a server and a test.
@immutable
class AppConfig {
  const AppConfig({
    required this.apiUrl,
    required this.wsUrl,
    this.httpClient,
    this.openWire,
    this.vault,
    this.databaseName = 'sakina.db',
    this.push = true,
    this.network,
    this.alerts,
    this.introduce,
    this.around,
    this.observers = const [],
    this.shopUrl,
  });

  /// Endpoints are compile-time so a release build cannot be pointed at a dev
  /// server by accident:
  ///   flutter run --dart-define=API_URL=http://10.0.2.2:4000 \
  ///               --dart-define=WS_URL=ws://10.0.2.2:4001/ws
  ///
  /// 10.0.2.2 is how the Android emulator reaches the host machine. A release
  /// build has no such default and takes only https and wss.
  factory AppConfig.fromEnvironment() {
    const api = String.fromEnvironment(
      'API_URL',
      defaultValue: kReleaseMode ? '' : 'http://10.0.2.2:4000',
    );
    const ws = String.fromEnvironment(
      'WS_URL',
      defaultValue: kReleaseMode ? '' : 'ws://10.0.2.2:4001/ws',
    );
    if (kReleaseMode) checkReleaseAddresses(apiUrl: api, wsUrl: ws);
    const shop = String.fromEnvironment('SHOP_URL');
    return AppConfig(apiUrl: api, wsUrl: ws, shopUrl: shopAddress(shop));
  }

  /// The address of the app's page in a shop, from --dart-define=SHOP_URL. Null
  /// for none, and for anything that is not an https address.
  static Uri? shopAddress(String address) {
    final uri = Uri.tryParse(address);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty ? uri : null;
  }

  /// What a release build asks of its two addresses. Throws a [StateError]
  /// that names the one to set.
  static void checkReleaseAddresses({required String apiUrl, required String wsUrl}) {
    void check(String name, String address, String scheme) {
      final uri = Uri.tryParse(address);
      if (uri == null || uri.scheme != scheme || uri.host.isEmpty) {
        throw StateError(
          'A release build of Sakina needs --dart-define=$name=$scheme://…',
        );
      }
    }

    check('API_URL', apiUrl, 'https');
    check('WS_URL', wsUrl, 'wss');
  }

  final String apiUrl;
  final String wsUrl;

  /// Where a new version is had, for the page that says this one is too old.
  /// Null until the address exists: that page then has no button.
  final Uri? shopUrl;

  /// Null in the real app, which then makes its own.
  final http.Client? httpClient;
  final WireOpener? openWire;
  final TokenVault? vault;
  final String databaseName;

  /// Whether this build has alerts of the real kind. False, and without
  /// [alerts], it has none.
  final bool push;

  /// Null in the real app, which then asks the phone.
  final PhoneNetwork Function()? network;

  /// Alerts of another kind, for the version without a server. Null in the real
  /// app.
  final SakinaAlerts Function()? alerts;

  /// Wraps the very first screen. Null in the real app.
  final Introduce? introduce;

  /// Stands round the whole app. Null in the real app.
  final Widget Function(Widget app)? around;

  /// Told of every page and sheet that opens or closes. None in the real app.
  final List<NavigatorObserver> observers;
}
