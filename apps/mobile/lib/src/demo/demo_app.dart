/// The app without a server: the real one, with [DemoServer] standing where the
/// network is.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_config.dart';
import '../network.dart';
import '../token_vault.dart';
import 'demo_alerts.dart';
import 'demo_notice.dart';
import 'demo_seed.dart';
import 'demo_server.dart';
import 'frame_counter.dart';
import 'frames_page.dart';

/// The name of the demo's own database.
const demoDatabaseName = 'sakina_demo.db';

/// What the server of the demo wrote down, in preferences, and the files that
/// were sent to it, in a folder of its own.
class DemoPreferencesMemory implements DemoMemory {
  static const _key = 'demo_world';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  @override
  Future<void> write(String value) async {
    await (await SharedPreferences.getInstance()).setString(_key, value);
  }

  Future<Directory> _folder() async =>
      Directory('${(await getApplicationSupportDirectory()).path}/demo_files');

  Future<File> _file(String key) async =>
      File('${(await _folder()).path}/${key.replaceAll('/', '_')}');

  @override
  Future<void> keep(String key, Uint8List bytes) async {
    final file = await _file(key);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
  }

  @override
  Future<Uint8List?> kept(String key) async {
    final file = await _file(key);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> letGo() async {
    final folder = await _folder();
    if (await folder.exists()) await folder.delete(recursive: true);
  }
}

/// The network of the phone, except that none is needed: the server is on the
/// phone too, and a phone without a network reaches it all the same.
class DemoNetwork extends PhoneNetwork {
  @override
  void heard(Object? word) => super.heard(word == 'none' ? 'wifi' : word);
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
    network: DemoNetwork.new,
    alerts: () => DemoAlerts(onAway: demo.writesWhileAway),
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
