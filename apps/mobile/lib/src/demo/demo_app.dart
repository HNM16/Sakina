/// The app without a server: the real one, with [DemoServer] standing where the
/// network is.
library;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_config.dart';
import '../token_vault.dart';
import 'demo_notice.dart';
import 'demo_seed.dart';
import 'demo_server.dart';
import 'frame_counter.dart';
import 'frames_page.dart';

/// The name of the demo's own database.
const demoDatabaseName = 'sakina_demo.db';

/// What the server of the demo wrote down, in preferences.
class DemoPreferencesMemory implements DemoMemory {
  static const _key = 'demo_world';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  @override
  Future<void> write(String value) async {
    await (await SharedPreferences.getInstance()).setString(_key, value);
  }
}

/// The settings `main_demo.dart` starts the app with. A test hands in a
/// [server] with a fast clock and its own [vault] and [databaseName].
AppConfig demoConfig({
  DemoServer? server,
  TokenVault? vault,
  String databaseName = demoDatabaseName,
}) {
  final demo = server ?? DemoServer(memory: DemoPreferencesMemory());
  final frames = FrameCounter();
  demo.onFirstConnect ??= () => seedUnsent(databaseName, demo.now());
  return AppConfig(
    apiUrl: 'https://$demoHost',
    wsUrl: 'wss://$demoHost/ws',
    httpClient: demo.client,
    openWire: demo.open,
    vault: vault ?? SecureTokenVault(),
    databaseName: databaseName,
    push: false,
    introduce: (context, firstScreen, setLanguage) =>
        DemoNotice(
      setLanguage: setLanguage,
      child: WithFrames(counter: frames, child: firstScreen),
    ),
    observers: [frames.observer],
    around: (app) {
      frames.start();
      return NotificationListener<Notification>(
        onNotification: frames.onNotification,
        child: app,
      );
    },
  );
}
