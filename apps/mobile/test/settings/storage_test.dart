import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/motion_primitives.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/profile/settings/parts.dart';
import 'package:sakina/src/ui/sections/profile/settings/storage_page.dart';

import '../bench.dart';
import 'support.dart';

const _mb = megabyte;

SakinaCheckRow _row(WidgetTester tester, String key) => tester.widget<SakinaCheckRow>(
      find.ancestor(of: find.text(words('ru', key)), matching: find.byType(SakinaCheckRow)),
    );

LightPass _light(WidgetTester tester) => tester.widget<LightPass>(find.byType(LightPass));

void main() {
  testWidgets('what is marked is freed, the size is true, and what waits to be sent stays',
      (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    final folder = await seedFiles(bench, {
      'a_image_1': (LoadSort.photos, 107 * _mb),
      'a_video_2': (LoadSort.videos, 41 * _mb),
      'a_file_3': (LoadSort.files, 43 * _mb),
      'a_file_4': (LoadSort.voice, 21 * _mb),
    });
    final waiting = await bench.done(() async {
      final own = await getApplicationSupportDirectory();
      return File('${own.path}/outgoing/waiting.jpg')
        ..createSync(recursive: true)
        ..writeAsBytesSync([1, 2, 3]);
    }());
    await bench.show(StoragePage(scope: bench.scope));

    expect(find.text('212\u00a0МБ'), findsOneWidget);
    expect(find.text(words('ru', 'you.storage.what')), findsOneWidget);
    expect(_row(tester, 'you.photos').value, isTrue);
    expect(_row(tester, 'kit.video').value, isTrue);
    expect(_row(tester, 'you.files').value, isTrue);
    expect(_row(tester, 'you.voice').value, isFalse);
    expect(_light(tester).passed, isFalse);

    // How much it is, is what the page is about.
    TextStyle style(String text) => tester.widget<Text>(find.text(text)).style!;
    expect(style('107\u00a0МБ').fontSize, style(words('ru', 'you.photos')).fontSize);
    expect(style('107\u00a0МБ').color, style(words('ru', 'you.photos')).color);

    final button = words('ru', 'you.storage.free', {'size': '191\u00a0МБ'});
    await press(bench, button);
    await bench.wait(const Duration(seconds: 2));

    expect(find.text('21\u00a0МБ'), findsWidgets);
    expect(find.text(words('ru', 'you.storage.freed', {'size': '191\u00a0МБ'})), findsOneWidget);
    expect(_light(tester).passed, isTrue);
    expect([for (final file in folder.listSync()) file.uri.pathSegments.last], ['a_file_4']);
    expect(waiting.existsSync(), isTrue);
    // Of what is gone there is nothing to tick.
    expect(find.byType(SakinaCheckRow), findsOneWidget);
    expect(_row(tester, 'you.voice').onChanged, isNotNull);
    final off = tester.widget<SakinaButton>(find.byType(SakinaButton));
    expect(off.label, words('ru', 'you.storage.choose'));
    expect(off.onPressed, isNull);
    await bench.close();
  });

  testWidgets('a voice is removed only when it is marked, and the choice to keep is kept',
      (tester) async {
    final bench = await Bench.open(tester, language: 'tg', size: const Size(320, 640), text: 1.5);
    await seedFiles(bench, {'a_file_4': (LoadSort.voice, 3 * _mb)});
    await bench.show(StoragePage(scope: bench.scope));
    expect(find.text(words('tg', 'you.storage.choose')), findsOneWidget);
    await press(bench, words('tg', 'you.voice'));
    expect(find.text(words('tg', 'you.storage.free', {'size': '3\u00a0МБ'})), findsOneWidget);

    await press(bench, words('tg', 'you.keep'));
    await press(bench, '2\u00a0ГБ');
    expect(bench.scope.settings.keepAtMost, 2048 * _mb);
    await press(bench, words('tg', 'you.keep'));
    await press(bench, words('tg', 'you.no_limit'));
    expect(bench.scope.settings.keepAtMost, isNull);
    await bench.close();
  });

  testWidgets('with nothing on the phone there is nothing to tick', (tester) async {
    final bench = await Bench.open(tester);
    await bench.show(StoragePage(scope: bench.scope));
    expect(find.byType(SakinaCheckRow), findsNothing);
    expect(find.byType(SakinaButton), findsNothing);
    expect(find.text(words('ru', 'you.storage.foot')), findsNothing);
    expect(find.text(words('ru', 'you.keep')), findsOneWidget);
    await bench.close();
  });
}
