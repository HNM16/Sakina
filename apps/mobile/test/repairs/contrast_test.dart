// The colours as they are drawn: every word on either bubble, on a photo's
// place and on the ground of a chat against what lies under it.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/sections/chats/chat_screen.dart';

import 'support.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i += 1) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

double luminance(int rgb) {
  double part(int value) {
    final c = value / 255;
    return c <= 0.04045
        ? c / 12.92
        : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * part((rgb >> 16) & 255) +
      0.7152 * part((rgb >> 8) & 255) +
      0.0722 * part(rgb & 255);
}

double contrast(int a, int b) {
  final (one, two) = (luminance(a), luminance(b));
  return (math.max(one, two) + 0.05) / (math.min(one, two) + 0.05);
}

/// What was measured: the words, and their contrast with the ground under them.
Future<List<(String, double)>> measure(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('picture')));
  late final Uint8List pixels;
  late final int width, height;
  await tester.runAsync(() async {
    final image = await boundary.toImage();
    width = image.width;
    height = image.height;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    pixels = data!.buffer.asUint8List();
    image.dispose();
  });

  final measured = <(String, double)>[];
  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final family = paragraph.text.style?.fontFamily;
    if (family == 'MaterialIcons') continue;
    final plain = paragraph.text.toPlainText(includeSemanticsLabels: false);

    // Line by line: the boxes of the letters, without the spaces.
    for (final match in RegExp(r'[^\s￼]+').allMatches(plain)) {
      final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: match.start, extentOffset: match.end));
      final counts = <int, int>{};
      for (final box in boxes) {
        final rect = box.toRect().shift(paragraph.localToGlobal(Offset.zero));
        for (var y = rect.top.floor(); y < rect.bottom.ceil(); y += 1) {
          for (var x = rect.left.floor(); x < rect.right.ceil(); x += 1) {
            if (x < 0 || y < 0 || x >= width || y >= height) continue;
            final at = (y * width + x) * 4;
            final rgb =
                pixels[at] << 16 | pixels[at + 1] << 8 | pixels[at + 2];
            counts[rgb] = (counts[rgb] ?? 0) + 1;
          }
        }
      }
      // Punctuation alone has too few full pixels to tell its colour by.
      if (counts.isEmpty || !RegExp(r'[\p{L}\p{N}]{2}', unicode: true)
          .hasMatch(match[0]!)) {
        continue;
      }
      final ground =
          counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
      final best =
          counts.keys.map((rgb) => contrast(rgb, ground)).reduce(math.max);
      measured.add((match[0]!, best));
    }
  }
  return measured;
}

void main() {
  setUpAll(loadFonts);

  for (final brightness in Brightness.values) {
    testWidgets('every word in a chat is at least 4.5:1, ${brightness.name}',
        (tester) async {
      phone(tester, const Size(400, 2600));
      final repository = FakeRepository(
        chats: [chat(othersReadUpToSeq: 500)],
        messages: [
          service('member_added', {'first': 'u2', 'count': '1'}),
          text('Салом дӯстон', seq: 101),
          text('Ҷавоб ба савол', from: 'u2', replyTo: 101),
          text('Ҷавоб ба нестшуда', replyTo: 9999),
          attachment('image', caption: 'Акс аз тӯй'),
          attachment('video'),
          attachment('file'),
          text('Ман меоям', from: 'me', seq: 201),
          text('Ҷавоби ман', from: 'me', replyTo: 101),
          attachment('file', from: 'me', caption: 'Ҳуҷҷати ман'),
          attachment('image', from: 'me'),
          attachment('video', from: 'me'),
          text('Ҳанӯз меравад', from: 'me', state: MessageState.pending),
          text('Нарафт', from: 'me', state: MessageState.failed),
        ],
      );
      Widget screen(FakeMedia media) => RepaintBoundary(
            key: const ValueKey('picture'),
            child: frame(
              ChatScreen(
                  repository: repository, chatId: 'c1', media: media),
              language: 'tg',
              brightness: brightness,
              around: (child) => Builder(
                builder: (context) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(disableAnimations: true),
                  child: child,
                ),
              ),
            ),
          );

      final media = FakeMedia()..fails = true;
      await tester.pumpWidget(screen(media));
      await settle(tester);
      final idle = await measure(tester);

      // Every download fails, so that its words are drawn too.
      for (final icon in [
        Icons.image_outlined,
        Icons.play_circle_outline,
        Icons.insert_drive_file_outlined,
      ]) {
        final count = find.byIcon(icon).evaluate().length;
        for (var i = 0; i < count; i += 1) {
          await tester.tap(find.byIcon(icon).first);
          await settle(tester);
        }
      }
      final failed = await measure(tester);

      final all = [...idle, ...failed];
      expect(all.length, greaterThan(60));
      final faint = [
        for (final (word, ratio) in all)
          if (ratio < 4.5) '$word ${ratio.toStringAsFixed(2)}',
      ];
      expect(faint, isEmpty);
    });
  }
}
