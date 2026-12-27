import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/sections/chats/chat_screen.dart';
import 'package:sakina/src/ui/sections/chats/media_bubble.dart';

import 'support.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> open(
  WidgetTester tester,
  FakeRepository repository,
  FakeMedia media,
) async {
  phone(tester, const Size(400, 800));
  await tester.pumpWidget(frame(ChatScreen(
    repository: repository,
    chatId: 'c1',
    media: media,
  )));
  await settle(tester);
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  group('11 a downloaded document', () {
    final asked = <MethodCall>[];
    var opens = true;

    setUp(() {
      asked.clear();
      TestWidgetsFlutterBinding.ensureInitialized()
          .defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('sakina/phone'),
              (call) async {
        asked.add(call);
        return opens;
      });
    });

    for (final answer in [true, false]) {
      testWidgets(
          answer ? 'opens in another app' : 'says when no app can open it',
          (tester) async {
        opens = answer;
        final message = attachment('file', name: 'ҳуҷҷат.pdf');
        final media = FakeMedia()..onDisk.add(message.mediaKey!);
        await open(tester, FakeRepository(messages: [message]), media);

        final name = find.text('ҳуҷҷат.pdf');
        await tester.tap(name);
        await settle(tester);
        if (asked.isEmpty) {
          await tester.tap(name);
          await settle(tester);
        }

        expect(asked.single.method, 'openFile');
        expect((asked.single.arguments as Map)['mime'], 'application/pdf');
        expect(
          find.text(ru.t('app.file_cannot_open', {'name': 'ҳуҷҷат.pdf'})),
          answer ? findsNothing : findsOneWidget,
        );
      });
    }
  });

  group('20 a download that failed', () {
    for (final (kind, key) in [
      ('image', 'conversations.photo_failed'),
      ('video', 'conversations.video_failed'),
      ('file', 'app.file_failed'),
    ]) {
      testWidgets('of a $kind has its own words, and a tap tries again',
          (tester) async {
        final media = FakeMedia()..fails = true;
        await open(
            tester, FakeRepository(messages: [attachment(kind)]), media);

        await tester.tap(switch (kind) {
          'image' => find.byIcon(Icons.image_outlined),
          'video' => find.byIcon(Icons.play_circle_outline),
          _ => find.byIcon(Icons.insert_drive_file_outlined),
        });
        await settle(tester);
        expect(find.text(ru.t(key)), findsOneWidget);

        await tester.tap(find.text(ru.t(key)));
        await settle(tester);
        expect(media.downloads, 2);
      });
    }
  });

  for (final kind in ['image', 'video']) {
    testWidgets('a full-screen $kind is the same by day and by night',
        (tester) async {
      phone(tester, const Size(400, 800));
      final message = attachment(kind);
      final media = FakeMedia()..onDisk.add(message.mediaKey!);
      await tester.pumpWidget(frame(
        brightness: Brightness.light,
        ChatScreen(
          repository: FakeRepository(messages: [message]),
          chatId: 'c1',
          media: media,
        ),
      ));
      await settle(tester);
      await tester.tap(find.byType(MediaAttachment));
      // The file is not there, which takes the disk a moment to say.
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)));
        await settle(tester);
      }

      final cross = find.byTooltip(ru.t('kit.close'));
      final palette = SakinaPalette.of(tester.element(cross));
      expect(palette.accent, SakinaPalette.night.accent);
      final bar = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.ancestor(
          of: cross,
          matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
        ).first,
      );
      expect(bar.value.statusBarIconBrightness, Brightness.light);
      expect(
        kind == 'image'
            ? find.byIcon(Icons.broken_image_outlined)
            : find.text(ru.t('conversations.video_failed')),
        findsOneWidget,
      );

      await tester.tap(cross);
      await settle(tester);
      expect(cross, findsNothing);
    });
  }

  testWidgets('22 a large file is asked about by its size, naming no network',
      (tester) async {
    const size = 30 * 1024 * 1024;
    final media = FakeMedia()
      ..picked = PickedMedia(
          file: File('/nowhere/x'),
          name: 'акс.jpg',
          mime: 'image/jpeg',
          size: size);
    final repository = FakeRepository();
    await open(tester, repository, media);

    await tester.tap(find.byTooltip(ru.t('kit.attach')));
    await settle(tester);
    await tester.tap(find.text(ru.t('from_gallery')));
    await settle(tester);

    expect(find.text(ru.t('app.big_file', {'size': ru.size(size)})),
        findsOneWidget);

    await tester.tap(find.text(ru.t('kit.send')));
    await settle(tester);
    expect(repository.sent, hasLength(1));
  });
}
