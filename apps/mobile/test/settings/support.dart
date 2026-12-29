/// What the tests of the settings pages share.
library;

import 'dart:io';
import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/ui/row.dart';

import '../bench.dart';

String words(String language, String key, [Map<String, Object> vars = const {}]) =>
    L10n(Locale(language)).t(key, vars);

/// The radio row or check row whose title is [title].
bool checkedOf(WidgetTester tester, String title) {
  final data = tester.getSemantics(find.text(title).first).getSemanticsData();
  // ignore: deprecated_member_use
  return data.hasFlag(SemanticsFlag.isChecked) ||
      data.flagsCollection.isChecked == CheckedState.isTrue;
}

/// Brings [found] into sight, scrolling the page down to it when a long page
/// has not built it yet.
Future<void> reach(Bench bench, Finder found) async {
  if (found.evaluate().isEmpty) {
    await bench.tester.scrollUntilVisible(
      found,
      120,
      scrollable: find
          .descendant(of: find.byType(CustomScrollView).last, matching: find.byType(Scrollable))
          .first,
    );
  }
  // In the middle: at the top it would lie under the header of an iPhone.
  await Scrollable.ensureVisible(bench.tester.element(found.last), alignment: .5);
}

/// Presses the row or button that says [label].
Future<void> press(Bench bench, String label) async {
  final found = find.text(label);
  await reach(bench, found);
  await bench.tester.pump();
  await bench.tester.tap(found.last);
  await bench.wait(const Duration(seconds: 1));
}

/// Whether the row titled [title] can be pressed.
bool rowEnabled(WidgetTester tester, String title) {
  final row = tester.widget<SakinaRadioRow<Object?>>(
    find.ancestor(of: find.text(title), matching: find.bySubtype<SakinaRadioRow<Object?>>()),
  );
  return row.onChanged != null;
}

/// Puts downloads of these sizes on the phone, as if they had been loaded.
Future<Directory> seedFiles(Bench bench, Map<String, (LoadSort, int)> files) => bench.done(() async {
      final root = await getApplicationCacheDirectory();
      final folder = Directory('${root.path}/media')..createSync(recursive: true);
      for (final name in files.keys) {
        File('${folder.path}/$name').writeAsBytesSync([1]);
      }
      await bench.scope.repository.store.putFiles([
        for (final MapEntry(key: name, value: (sort, size)) in files.entries)
          (name: name, sort: sort, size: size, usedAt: DateTime.now()),
      ]);
      return folder;
    }());

/// The phone's alerts, answering from a list in the place of Android.
class Shade {
  Shade({this.allowed = true}) {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'initialize' => true,
        'areNotificationsEnabled' => allowed,
        'requestNotificationsPermission' => allowed = granted,
        'getNotificationAppLaunchDetails' => launched == null
            ? null
            : {
                'notificationLaunchedApp': true,
                'notificationResponse': {'notificationResponseType': 0, 'payload': launched},
              },
        'getActiveNotifications' => <Object?>[
            for (final MapEntry(key: tag, value: id) in lines.entries)
              {'id': id, 'tag': tag},
          ],
        'show' => _show(call.arguments as Map),
        'cancel' => _cancel(call.arguments as Map),
        _ => null,
      };
    });
  }

  static const channel = MethodChannel('dexterous.com/flutter/local_notifications');

  bool allowed;

  /// What the person says when the phone asks.
  bool granted = true;

  /// The chat of the line whose press opened the app.
  String? launched;

  final calls = <MethodCall>[];

  /// The lines that stand, by their tag.
  final lines = <String, int>{};

  Object? _show(Map<Object?, Object?> args) {
    final android = args['platformSpecifics']! as Map;
    lines[android['tag'] as String] = args['id']! as int;
    return null;
  }

  Object? _cancel(Map<Object?, Object?> args) {
    if (lines[args['tag']] == args['id']) lines.remove(args['tag']);
    return null;
  }

  List<Map<Object?, Object?>> named(String method) => [
        for (final call in calls)
          if (call.method == method) call.arguments as Map<Object?, Object?>,
      ];

  /// The line is pressed while the app is alive.
  Future<void> tap(String chatId) => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('didReceiveNotificationResponse', {
          'notificationId': 0,
          'notificationResponseType': 0,
          'payload': chatId,
        })),
        (_) {},
      );

  void dispose() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null);
}
