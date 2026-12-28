// The page on which a photo, a video or a file is seen before it goes.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/dialog.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/chats/media/media_content.dart';
import 'package:sakina/src/ui/sections/chats/write/composer.dart';
import 'package:sakina/src/ui/sections/chats/write/send_page.dart';
import 'package:sakina/src/ui/sections/chats/write/without_place.dart';

import '../bench.dart';
import 'support.dart';

const _pickerChannel = MethodChannel('plugins.flutter.io/image_picker');

void _picker(Future<Object?> Function(MethodCall call) answer) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_pickerChannel, answer);
  addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_pickerChannel, null));
}

final _page = find.byType(SendPage);
Finder _on(String words) => find.descendant(of: _page, matching: find.text(words));
final _caption = find.descendant(of: _page, matching: find.byType(TextField));
final _button = find.descendant(of: _page, matching: find.byType(SakinaButton));

VoidCallback? _press(WidgetTester tester) => tester.widget<SakinaButton>(_button).onPressed;

Future<void> _attach(Bench bench, String what) async {
  await bench.tester.tap(find.descendant(
      of: find.byType(Composer), matching: find.byIcon(SakinaIcons.attach)));
  await bench.wait(const Duration(milliseconds: 500));
  await bench.tester.tap(find.text(what));
  await bench.wait(const Duration(seconds: 1));
}

List<Message> _media(Bench bench, String chat) =>
    bench.scope.repository.messagesFor(chat).where((message) => message.isMedia).toList();

void main() {
  testWidgets('a chosen photo shows both real sizes and goes as the one chosen', (tester) async {
    final bench = await Bench.open(tester);
    smallerIs(bench, 90 * 1024);
    final chosen = await picture(tester, weight: 700 * 1024);
    _picker((call) async => call.method == 'pickMedia' ? [chosen.file.path] : null);
    final state = await talk(bench, 'Оча');
    final chat = chatNamed(bench, 'Оча');
    final before = _media(bench, chat).length;

    await _attach(bench, 'Фото или видео');
    await until(bench, _on('Без сжатия, ${written(700 * 1024)}'));
    expect(_on('Оча'), findsOneWidget);
    expect(_on('Фото'), findsOneWidget);
    expect(_on('Обычное, ${written(90 * 1024)}'), findsOneWidget);
    expect(_on('Отправить, ${written(90 * 1024)}'), findsOneWidget);

    await tester.tap(_on('Без сжатия, ${written(700 * 1024)}'));
    await tester.pump();
    expect(_on('Отправить, ${written(700 * 1024)}'), findsOneWidget);
    await tester.tap(_on('Обычное, ${written(90 * 1024)}'));
    await tester.enterText(_caption, 'Нони гарм');
    await tester.pump();
    final smallPath = '${chosen.file.path}.small.jpg';
    await tester.tap(_button);
    await bench.wait(const Duration(seconds: 2));

    expect(_page, findsNothing, reason: 'the page closes at once');
    final sent = _media(bench, chat);
    expect(sent, hasLength(before + 1));
    expect(sent.last.mediaSize, 90 * 1024);
    expect(sent.last.caption, 'Нони гарм');
    expect(state.sent, [sent.last.clientId]);
    expect(chosen.file.existsSync(), isTrue, reason: 'what was chosen is not ours to remove');
    expect(File(smallPath).existsSync(), isFalse, reason: 'the copy that went was taken in');
    await bench.close();
  });

  testWidgets('on a wide screen the sizes stand under the photo', (tester) async {
    final bench = await Bench.open(tester, size: const Size(834, 1112));
    smallerIs(bench, 90 * 1024);
    final chosen = await picture(tester, weight: 700 * 1024);
    await talk(bench, 'Оча', arrived: chosen);
    final normal = _on('Обычное, ${written(90 * 1024)}');
    await until(bench, normal);
    final button = tester.getRect(_button);
    expect(button.left, greaterThan(100));
    expect(tester.getRect(normal).left, moreOrLessEquals(button.left, epsilon: 1));
    expect(
      tester.getRect(find.byType(SakinaRadioRow<bool>).first).right,
      lessThanOrEqualTo(button.right + 24),
    );
    await bench.close();
  });

  testWidgets('an upright photo leaves the sizes and what they cost in sight', (tester) async {
    for (final (platform, size) in [
      (TargetPlatform.android, const Size(360, 780)),
      (TargetPlatform.iOS, const Size(390, 844)),
      (TargetPlatform.iOS, const Size(375, 667)),
    ]) {
      final bench = await Bench.open(tester, size: size, platform: platform);
      smallerIs(bench, 90 * 1024);
      final chosen = await picture(tester, width: 90, height: 160, weight: 700 * 1024);
      final upright = PickedMedia(
        file: chosen.file,
        name: chosen.name,
        mime: chosen.mime,
        size: chosen.size,
        width: 3024,
        height: 4032,
      );
      await talk(bench, 'Оча', arrived: upright);
      await until(bench, _on('Без сжатия, ${written(700 * 1024)}'));
      final foot = tester.getRect(_caption).top;
      for (final words in ['Обычное', 'Без сжатия', 'Столько же потратит']) {
        final line = find.descendant(of: _page, matching: find.textContaining(words));
        expect(tester.getRect(line).bottom, lessThan(foot), reason: '$words, $platform $size');
      }
      final photo = tester.getSize(find.descendant(of: _page, matching: find.byType(Image)).first);
      expect(photo.width / photo.height, closeTo(3 / 4, .01), reason: 'and it is whole');
      await bench.close();
    }
  });

  testWidgets('the field and the button stand where every foot has them', (tester) async {
    final bench = await Bench.open(tester,
        size: const Size(390, 844), platform: TargetPlatform.iOS);
    final chosen = await picture(tester);
    smallerIs(bench, chosen.size);
    await talk(bench, 'Оча', arrived: chosen);
    await until(bench, _on('Отправить, ${written(chosen.size)}'));
    final button = tester.getRect(_button), field = tester.getRect(_caption);
    expect(844 - button.bottom, 28);
    expect((field.height, button.top - field.bottom), (44, 8));
    expect(tester.getRect(_on('Подпись')).left - field.left, 14);
    await bench.close();
  });

  testWidgets('on Android the field is 52 high, and all of it is drawn and pressed', (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    final chosen = await picture(tester);
    smallerIs(bench, chosen.size);
    await talk(bench, 'Оча', arrived: chosen);
    await until(bench, _on('Отправить, ${written(chosen.size)}'));
    final button = tester.getRect(_button), field = tester.getRect(_caption);
    expect((field.height, button.top - field.bottom), (52, 8));
    // What is filled of it is as high as what is pressed.
    final words = tester.getRect(find.descendant(of: _caption, matching: find.byType(EditableText)));
    expect(words.height + 2 * (words.top - field.top), 52);
    await bench.close();
  });

  testWidgets('a photo that is small already is offered once', (tester) async {
    final bench = await Bench.open(tester);
    final chosen = await picture(tester);
    smallerIs(bench, chosen.size);
    await talk(bench, 'Оча', arrived: chosen);
    await until(bench, _on('Отправить, ${written(chosen.size)}'));
    expect(_on('Обычное, ${written(chosen.size)}'), findsOneWidget);
    expect(find.textContaining('Без сжатия'), findsNothing);
    await bench.close();
  });

  testWidgets('a camera photo that came back late opens the page in its chat, and Back throws it '
      'away with its caption', (tester) async {
    final bench = await Bench.open(tester);
    smallerIs(bench, 20 * 1024);
    final chosen = await picture(tester, weight: 100 * 1024);
    final state = await talk(bench, 'Оча', arrived: chosen);
    final chat = chatNamed(bench, 'Оча');
    final before = _media(bench, chat).length;
    await until(bench, _on('Отправить, ${written(20 * 1024)}'));
    expect(_page, findsOneWidget);

    await tester.enterText(_caption, 'Нон');
    await tester.binding.handlePopRoute();
    await bench.wait(const Duration(seconds: 1));
    expect(_page, findsNothing);
    expect(find.byType(SakinaDialog), findsNothing, reason: 'without a question');
    expect(state.sent, isEmpty);
    expect(_media(bench, chat), hasLength(before));
    expect(File('${chosen.file.path}.small.jpg').existsSync(), isFalse);
    expect(chosen.file.existsSync(), isTrue);
    await bench.close();
  });

  testWidgets('a file over its limit says so and cannot be sent', (tester) async {
    final bench = await Bench.open(tester);
    final file = (await tester.runAsync(() async {
      final folder = await Directory.systemTemp.createTemp('sakina_write_');
      addTearDown(() => folder.delete(recursive: true));
      final file = File('${folder.path}/ҳисобот.pdf');
      final open = await file.open(mode: FileMode.write);
      await open.truncate(101 * 1024 * 1024);
      await open.close();
      return file;
    }))!;
    final state = await talk(bench, 'Оча',
        arrived: PickedMedia(
          file: file,
          name: 'ҳисобот.pdf',
          mime: 'application/pdf',
          size: 101 * 1024 * 1024,
        ));
    await until(bench, _page);
    await bench.wait(const Duration(milliseconds: 500));

    expect(_on('Файл'), findsOneWidget);
    expect(find.textContaining(written(101 * 1024 * 1024)), findsWidgets);
    expect(find.textContaining('можно до ${written(100 * 1024 * 1024)}'), findsOneWidget);
    expect(_press(tester), isNull);
    expect(tester.widget<TextField>(_caption).enabled, isFalse);
    expect(state.sent, isEmpty);
    await bench.close();
  });

  testWidgets('what the server takes no more of than 1024 units stops there', (tester) async {
    final bench = await Bench.open(tester);
    final chosen = await picture(tester, name: 'номаҳо.pdf');
    await talk(bench, 'Оча', arrived: chosen);
    await until(bench, _page);
    await bench.wait(const Duration(milliseconds: 500));
    await tester.enterText(_caption, '${'а' * 1023}🌷');
    await tester.pump();
    expect(tester.widget<TextField>(_caption).controller!.text, 'а' * 1023,
        reason: 'half of a sign is not taken');
    await bench.close();
  });

  testWidgets('while a file goes, text is written and sent, a second file is chosen, and the '
      'cross stops the first', (tester) async {
    final bench = await Bench.open(tester);
    final state = await talk(bench, 'Оча');
    final chat = chatNamed(bench, 'Оча');
    final first = await picture(tester, name: 'якум.pdf', weight: 40 * 1024);
    final second = await picture(tester, name: 'дуюм.pdf', weight: 50 * 1024);
    await bench.offline(true);
    final repository = bench.scope.repository;

    final one = await bench.done(repository.sendAttachment(chat, first));
    await bench.wait(const Duration(seconds: 1));
    final composer = find.descendant(of: find.byType(Composer), matching: find.byType(TextField));
    await tester.enterText(composer, 'Ана');
    await tester.pump();
    await tester.tap(find.descendant(
        of: find.byType(Composer), matching: find.byIcon(SakinaIcons.send)));
    await bench.wait(const Duration(seconds: 1));
    expect(state.sent, hasLength(1));

    _picker((call) async => null);
    final two = await bench.done(repository.sendAttachment(chat, second));
    await bench.wait(const Duration(seconds: 1));
    expect(_media(bench, chat).map((message) => message.clientId), containsAll([one, two]));

    final bubble = find.ancestor(
        of: find.bySemanticsLabel(RegExp('якум')), matching: find.byType(MediaContent));
    await tester.tap(find.descendant(of: bubble, matching: find.byIcon(SakinaIcons.close)));
    await bench.wait(const Duration(seconds: 1));
    expect(_media(bench, chat).map((message) => message.clientId), isNot(contains(one)));
    expect(_media(bench, chat).map((message) => message.clientId), contains(two));
    await bench.close();
  });

  testWidgets('the file that waits for its turn says so', (tester) async {
    final bench = await Bench.open(tester);
    await talk(bench, 'Оча');
    final chat = chatNamed(bench, 'Оча');
    final first = await picture(tester, name: 'якум.pdf', weight: 40 * 1024);
    final second = await picture(tester, name: 'дуюм.pdf', weight: 50 * 1024);
    bench.server.silent = true;
    await bench.done(bench.scope.repository.sendAttachment(chat, first));
    await bench.done(bench.scope.repository.sendAttachment(chat, second));
    await bench.wait(const Duration(seconds: 1));
    expect(find.text('Отправляется, ${written(40 * 1024)}'), findsOneWidget);
    expect(find.text('В очереди, ${written(50 * 1024)}'), findsOneWidget);
    bench.server.silent = false;
    await bench.close();
  });

  testWidgets('a refused camera says so and offers the settings', (tester) async {
    final bench = await Bench.open(tester);
    _picker((call) async => throw PlatformException(code: 'camera_access_denied'));
    await talk(bench, 'Оча');
    await _attach(bench, 'Снять на камеру');
    await until(bench, find.text('Открыть настройки'));
    expect(find.text('Нет доступа к камере'), findsOneWidget);
    await tester.tap(find.text('Открыть настройки'));
    await bench.wait(const Duration(seconds: 1));
    expect(bench.phone.map((call) => call.method), contains('openSettings'));
    expect(_page, findsNothing);
    await bench.close();
  });

  test('a photo at full size carries its picture and which way up, and nothing else', () {
    List<int> segment(int marker, List<int> data) =>
        [0xFF, marker, (data.length + 2) >> 8, (data.length + 2) & 0xFF, ...data];
    final exif = [
      ...'Exif'.codeUnits, 0, 0, //
      0x49, 0x49, 0x2A, 0x00, 8, 0, 0, 0, // little-endian TIFF
      2, 0, // two entries
      0x10, 0x01, 2, 0, 4, 0, 0, 0, ...'abc'.codeUnits, 0, // the maker
      0x12, 0x01, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, // turned a quarter
      0, 0, 0, 0,
    ];
    final jfif = [...'JFIF'.codeUnits, 0, 1, 2, 0, 0, 1, 0, 1, 0, 0];
    final jpeg = Uint8List.fromList([
      0xFF, 0xD8,
      ...segment(0xE0, jfif),
      ...segment(0xE1, exif),
      ...segment(0xE1, [...'http://ns.adobe.com/xap/1.0/'.codeUnits, 0, 1, 2]),
      ...segment(0xFE, 'a note'.codeUnits),
      ...segment(0xDB, [0, 1, 2, 3]),
      ...segment(0xDA, [1, 2]),
      5, 6, 0xFF, 0x00, 7, 0xFF, 0xD0, 8,
      0xFF, 0xD9,
      ...'after the end'.codeUnits,
    ]);

    final kept = withoutPlace(jpeg)!;
    final text = String.fromCharCodes(kept);
    for (final gone in ['abc', 'adobe', 'a note', 'after the end']) {
      expect(text, isNot(contains(gone)));
    }
    expect(text, contains('JFIF'));
    expect(kept.sublist(kept.length - 10), [5, 6, 0xFF, 0x00, 7, 0xFF, 0xD0, 8, 0xFF, 0xD9]);
    // Which way up is said again, with the way it was said.
    final way = text.indexOf('Exif');
    expect(way, greaterThan(0));
    expect(kept[way + 6 + 8 + 2 + 9], 6);
    expect(withoutPlace(Uint8List.fromList([1, 2, 3, 4])), isNull);
    expect(withoutPlace(Uint8List.fromList(jpeg.sublist(0, 30))), isNull, reason: 'cut short');
  });
}
