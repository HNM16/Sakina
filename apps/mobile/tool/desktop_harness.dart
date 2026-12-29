// Runs the real app on a Linux/macOS/Windows desktop, for looking at.
//
// Deliberately outside `lib/`, and its one dependency is a dev dependency, so
// none of this can reach a phone. `flutter build linux -t tool/desktop_harness.dart`.
//
// Why it needs to exist: sqflite is an Android/iOS plugin. On a desktop there
// is no platform channel behind it, so `LocalStore.open()` throws
// "databaseFactory not initialized" and startup dies before the first frame.
// `sqflite_common_ffi` supplies the same API backed by the sqlite3 C library
// that is already on the machine, which is the documented way to run a mobile
// app on a desktop.
//
// Two more things are different here. The sign-in tokens are kept in memory,
// because a desktop has no phone key store, so every start begins at the
// sign-in page. And nothing asks for notifications: Firebase has no desktop
// half. Everything else is the real thing: the real theme, the real widgets.
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:sakina/main.dart' as app;
import 'package:sakina/src/app_config.dart';
import 'package:sakina/src/token_vault.dart';

Future<void> main() async {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final addresses = AppConfig.fromEnvironment();
  await app.runSakina(AppConfig(
    apiUrl: addresses.apiUrl,
    wsUrl: addresses.wsUrl,
    vault: MemoryTokenVault(),
    push: false,
  ));
}
