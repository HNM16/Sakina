// Writing, sending, and what was sent: every state of the row, the pages and the
// bubbles.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/demo/demo_pictures.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/chats/media/chips.dart';
import 'package:sakina/src/ui/sections/chats/media/picture_block.dart';
import 'package:sakina/src/ui/sections/chats/media/picture_tile.dart';
import 'package:sakina/src/ui/sections/chats/media/viewer_video.dart';
import 'package:sakina/src/ui/sections/chats/write/composer.dart';
import 'package:sakina/src/ui/sections/chats/write/send_page.dart';
// Only a test stands in for the phone's video.
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../../write/support.dart';
import 'phones.dart';

final _field = find.descendant(of: find.byType(Composer), matching: find.byType(TextField));
final _photo =
    find.descendant(of: find.byType(PictureBlock), matching: find.byType(Image));

Finder _icon(IconData icon) =>
    find.descendant(of: find.byType(Composer), matching: find.byIcon(icon));

void main() {
  for (final phone in phones) {
    testWidgets('the row on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      final chat = chatNamed(bench, 'Оча');
      Future<void> shot(String name) async {
        await bench.wait(const Duration(seconds: 1));
        await look(bench, phone, 'chat.$name');
      }

      await bench.show(ConversationPage(scope: bench.scope, chatId: chat));
      await until(bench, _photo);
      await tester.showKeyboard(_field);
      await tester.enterText(_field,
          'Салом, оча! Имрӯз дертар меоям.\nНонро ман мегирам.\nБа бобо гӯед, ки\nрӯзи шанбе\nҳамроҳ меравем.\nХайр.');
      await shot('writing');
      await tester.enterText(_field, 'а ' * 2060);
      await shot('too-long');
      await tester.enterText(_field, '');
      await bench.wait(const Duration(milliseconds: 300));

      await bench.offline(true);
      await tester.enterText(_field, 'Мерасам');
      await shot('writing-offline');
      await tester.enterText(_field, '');
      await bench.offline(false);

      await tester.tap(_icon(SakinaIcons.attach));
      await shot('attach');
      await bench.close();
    });

    testWidgets('the page before sending on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      smallerIs(bench, 180 * 1024);
      final repository = bench.scope.repository;
      final chat = chatNamed(bench, 'Оча');
      Future<void> page(String name, PickedMedia picked) async {
        await bench.show(SendPage(
            scope: bench.scope, chatId: chat, picked: picked, onSent: (_) {}));
        await bench.wait(const Duration(seconds: 2));
        await look(bench, phone, name);
      }

      expect(repository.chats, isNotEmpty);
      await page('send.photo', await picture(tester, width: 1600, height: 1200, weight: 2400 * 1024));
      await page('send.file', await picture(tester, name: 'рӯйхат_бозор.pdf', weight: 180 * 1024));
      final big = (await tester.runAsync(() async {
        final folder = await Directory.systemTemp.createTemp('sakina_write_');
        addTearDown(() => folder.delete(recursive: true));
        final file = File('${folder.path}/тӯй.mp4');
        final open = await file.open(mode: FileMode.write);
        await open.truncate(80 * 1024 * 1024);
        await open.close();
        return file;
      }))!;
      await page(
          'send.too-big',
          PickedMedia(
              file: big,
              name: 'тӯй.mp4',
              mime: 'video/mp4',
              size: 80 * 1024 * 1024,
              width: 1280,
              height: 720,
              durationMs: 185000));
      await bench.close();
    });

    testWidgets('the bubbles on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      bench.network.heard('mobile');
      final here = await picture(tester, width: 960, height: 720, weight: 200 * 1024);
      final chat = chatNamed(bench, 'Оча');
      await shelf(bench, [
        attachment(bench, 'image', key: 'chat/none/image/1.png', size: 240 * 1024, width: 960, height: 720),
        attachment(bench, 'video', key: 'chat/none/video/1.mp4', size: 12 << 20, width: 640, height: 360, durationMs: 34000),
        attachment(bench, 'file', key: 'chat/none/file/1.pdf', name: 'ҳисоботи солона барои соли гузашта.pdf', size: 1800 * 1024),
      ]);
      await bench.wait(const Duration(seconds: 1));
      await look(bench, phone, 'bubbles.away');

      await bench.offline(true);
      await talk(bench, 'Оча');
      final also = here.file.copySync('${here.file.path}.pdf');
      await bench.done(bench.scope.repository.sendAttachment(chat, here));
      await bench.done(bench.scope.repository.sendAttachment(
          chat,
          PickedMedia(
              file: also,
              name: 'рӯйхат.pdf',
              mime: 'application/pdf',
              size: here.size)));
      await bench.wait(const Duration(seconds: 2));
      await look(bench, phone, 'bubbles.waiting');
      await bench.offline(false);
      await bench.wait(const Duration(milliseconds: 100));
      await look(bench, phone, 'bubbles.going');
      await bench.close();
    });

    testWidgets('a bubble loading and failed on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      final messages = [
        attachment(bench, 'image', key: 'chat/none/image/2.png', size: 240 * 1024, width: 960, height: 720),
        attachment(bench, 'file', key: 'chat/none/file/2.pdf', size: 1800 * 1024),
      ];
      bench.server.silent = true;
      await shelf(bench, messages);
      await bench.wait(const Duration(seconds: 1));
      await tester.tap(find.byIcon(SakinaIcons.bring).last);
      await bench.wait(const Duration(seconds: 1));
      await look(bench, phone, 'bubbles.loading');
      bench.server.silent = false;
      bench.server.offline = true;
      await bench.wait(const Duration(seconds: 40));
      await look(bench, phone, 'bubbles.failed');
      await bench.close();
    });

    testWidgets('the page over a photo on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      await talk(bench, 'Оча');
      await until(bench, _photo);
      await bench.wait(const Duration(seconds: 1));
      await tester.tap(_photo);
      await bench.wait(const Duration(seconds: 1));
      await look(bench, phone, 'viewer.photo');
      await tester.binding.handlePopRoute();
      await bench.wait(const Duration(seconds: 1));

      for (final (name, silent) in [('viewer.loading', true), ('viewer.failed', false)]) {
        final message = attachment(bench, 'image',
            key: 'chat/none/image/$name.png', size: 3 << 20, width: 960, height: 720, caption: 'Имрӯз нон пухтам');
        bench.server.silent = silent;
        await bench.show(SakinaPage.fixed(
          title: const SakinaTitle('Чат'),
          body: Center(
              child: SizedBox.square(
                  dimension: 100,
                  child: PictureTile(scope: bench.scope, message: message, size: 100))),
        ));
        await tester.tap(find.byType(PictureTile));
        await bench.wait(const Duration(seconds: 2));
        await look(bench, phone, name);
        bench.server.silent = false;
        await tester.binding.handlePopRoute();
        await bench.wait(const Duration(seconds: 1));
      }
      await bench.close();
    });

    testWidgets('the page over a video on ${phone.name}', (tester) async {
      final video = FakeVideo();
      final before = VideoPlayerPlatform.instance;
      VideoPlayerPlatform.instance = video;
      addTearDown(() => VideoPlayerPlatform.instance = before);
      final bench = await openOn(tester, phone);

      for (final (name, silent) in [('viewer.video-loading', true), ('viewer.video-failed', false)]) {
        bench.server.silent = silent;
        await shelf(bench, [
          attachment(bench, 'video',
              key: 'chat/none/video/$name.mp4', size: 12 << 20, width: 640, height: 360, durationMs: 34000),
        ]);
        await tester.tap(find.byType(PlayRound));
        await bench.wait(const Duration(seconds: 2));
        await look(bench, phone, name);
        bench.server.silent = false;
        await tester.binding.handlePopRoute();
        await bench.wait(const Duration(seconds: 1));
      }

      final file = (await tester.runAsync(() async {
        final folder = await Directory.systemTemp.createTemp('sakina_write_');
        addTearDown(() => folder.delete(recursive: true));
        return File('${folder.path}/видео.mp4')
            .writeAsBytes(padPng(await demoDrawing('kuh', 640, 360), 40 * 1024));
      }))!;
      final chat = chatNamed(bench, 'Оча');
      await talk(bench, 'Оча');
      await bench.done(bench.scope.repository.sendAttachment(
          chat,
          PickedMedia(
              file: file,
              name: 'видео.mp4',
              mime: 'video/mp4',
              size: file.lengthSync(),
              width: 640,
              height: 360,
              durationMs: 34000)));
      await until(bench, find.byType(PlayRound));
      await bench.wait(const Duration(seconds: 2));
      await tester.tap(find.byType(PlayRound));
      await until(bench, find.byType(VideoLine));
      await bench.wait(const Duration(seconds: 1));
      await look(bench, phone, 'viewer.video-playing');
      await tester.tap(find.byIcon(SakinaIcons.pause));
      await bench.wait(const Duration(seconds: 1));
      await look(bench, phone, 'viewer.video-paused');
      await bench.close();
    });
  }
}
