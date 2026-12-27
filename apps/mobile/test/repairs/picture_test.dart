// A picture is unpacked no larger than it is looked at, and one that waits to
// be sent is seen from the phone.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/sections/chats/chat_screen.dart';
import 'package:sakina/src/ui/sections/chats/picture.dart';

import 'support.dart';

/// A picture of [width] by [height] on the disk.
Future<File> draw(WidgetTester tester, int width, int height) async =>
    (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(
        Rect.fromLTWH(0, 0, width / 2, height.toDouble()),
        Paint()..color = const Color(0xFF336699),
      );
      final image = await recorder.endRecording().toImage(width, height);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final folder = await Directory.systemTemp.createTemp('sakina_picture_');
      addTearDown(() => folder.delete(recursive: true));
      final file = File(p.join(folder.path, 'picture.png'));
      return file.writeAsBytes(bytes!.buffer.asUint8List());
    }))!;

Future<Size> unpacked(WidgetTester tester, ImageProvider picture) async =>
    (await tester.runAsync(() async {
      final stream = picture.resolve(ImageConfiguration.empty);
      late ImageStreamListener listener;
      final size = await Future(() async {
        Size? size;
        listener = ImageStreamListener((info, _) {
          size = Size(info.image.width.toDouble(), info.image.height.toDouble());
          info.dispose();
        });
        stream.addListener(listener);
        while (size == null) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
        }
        return size!;
      });
      stream.removeListener(listener);
      return size;
    }))!;

void main() {
  setUpAll(loadFonts);

  test('the size a picture is unpacked to', () {
    (int?, int?) target(int w, int h, [Size? box]) {
      final size = SizedPicture.target(w, h, box);
      return (size.width, size.height);
    }

    const box = Size(600, 400);
    // The side that has less to give decides, so that it is sharp.
    expect(target(4000, 3000, box), (600, 450));
    expect(target(3000, 4000, box), (600, 800));
    expect(target(4000, 1000, box), (1600, 400));
    // Not larger than it is.
    expect(target(300, 200, box), (null, null));
    // However long it is, its longer side has an end.
    expect(target(1000, 20000, box), (102, 2048));
    // Whole: what the app sends stays as it is, and anything larger does not.
    expect(target(2048, 1536), (null, null));
    expect(target(8000, 6000), (2048, 1536));
  });

  testWidgets('that is what it is unpacked to', (tester) async {
    final file = await draw(tester, 1200, 900);
    expect(await unpacked(tester, SizedPicture.covering(file, const Size(400, 200))),
        const Size(400, 300));
    expect(await unpacked(tester, SizedPicture.whole(file)), const Size(1200, 900));
    expect(SizedPicture.covering(file, const Size(400, 200)),
        SizedPicture.covering(File(file.path), const Size(400, 200)));
    expect(SizedPicture.covering(file, const Size(400, 200)),
        isNot(SizedPicture.whole(file)));
  });

  testWidgets('in a chat it fills its place, and one that waits is seen',
      (tester) async {
    final file = await draw(tester, 1200, 900);
    phone(tester, const Size(400, 800));
    final waits = Message(
      clientId: 'w1',
      chatId: 'c1',
      senderId: 'me',
      seq: null,
      state: MessageState.pending,
      createdAt: noon,
      payload: const {
        'type': 'media',
        'kind': 'image',
        Message.hereField: 'w1.png',
        'name': 'акс.png',
        'mime': 'image/png',
        'size': 10,
      },
    );
    await tester.pumpWidget(frame(ChatScreen(
      repository: FakeRepository(messages: [waits]),
      chatId: 'c1',
      media: FakeMedia()..waits['w1.png'] = file,
    )));
    await tester.pump(const Duration(seconds: 1));

    final image = find.byType(Image);
    final picture = tester.widget<Image>(image).image as SizedPicture;
    expect(picture.file.path, file.path);
    expect(picture.box, tester.getSize(image) * tester.view.devicePixelRatio);

    await tester.tap(image);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final whole = tester.widget<Image>(find.descendant(
        of: find.byType(InteractiveViewer), matching: find.byType(Image)));
    expect((whole.image as SizedPicture).box, isNull);
  });
}
