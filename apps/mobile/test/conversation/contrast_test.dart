/// The colours as they are drawn: every word on either bubble and on the ground
/// of a chat, against what lies under it.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/models.dart';

import 'support.dart';

double _luminance(int rgb) {
  double part(int value) {
    final c = value / 255;
    return c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * part((rgb >> 16) & 255) +
      0.7152 * part((rgb >> 8) & 255) +
      0.0722 * part(rgb & 255);
}

double _contrast(int a, int b) {
  final (one, two) = (_luminance(a), _luminance(b));
  return (math.max(one, two) + 0.05) / (math.min(one, two) + 0.05);
}

/// Each word on the screen, and its contrast with the ground under it.
Future<List<(String, double)>> _measure(WidgetTester tester) async {
  final layer = tester.renderObject<RenderRepaintBoundary>(find.byKey(picture));
  late final Uint8List pixels;
  late final int width, height;
  await tester.runAsync(() async {
    final image = await layer.toImage();
    (width, height) = (image.width, image.height);
    pixels = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    image.dispose();
  });

  final measured = <(String, double)>[];
  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    if (paragraph.text.style?.fontFamily == 'MaterialIcons') continue;
    final plain = paragraph.text.toPlainText(includeSemanticsLabels: false);
    for (final match in RegExp(r'[^\s￼]+').allMatches(plain)) {
      // Punctuation alone has too few full pixels to tell its colour by.
      if (!RegExp(r'[\p{L}\p{N}]{2}', unicode: true).hasMatch(match[0]!)) continue;
      final counts = <int, int>{};
      for (final box in paragraph.getBoxesForSelection(
          TextSelection(baseOffset: match.start, extentOffset: match.end))) {
        final rect = box.toRect().shift(paragraph.localToGlobal(Offset.zero));
        for (var y = rect.top.floor(); y < rect.bottom.ceil(); y++) {
          for (var x = rect.left.floor(); x < rect.right.ceil(); x++) {
            if (x < 0 || y < 0 || x >= width || y >= height) continue;
            final at = (y * width + x) * 4;
            final rgb = pixels[at] << 16 | pixels[at + 1] << 8 | pixels[at + 2];
            counts[rgb] = (counts[rgb] ?? 0) + 1;
          }
        }
      }
      if (counts.isEmpty) continue;
      final ground = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
      measured.add((
        match[0]!,
        counts.keys.map((rgb) => _contrast(rgb, ground)).reduce(math.max),
      ));
    }
  }
  return measured;
}

void main() {
  setUpAll(loadFonts);

  for (final brightness in Brightness.values) {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
          'every word in a chat is at least 4.5:1, ${brightness.name}, ${platform.name}',
          (tester) async {
        final phone = await Phone.open(
          tester,
          told: Told(
            chat: chatOf(othersReadUpToSeq: 5, unread: 6, lastSeq: 9, readUpToSeq: 3),
            messages: [
              service('member_added', const {'first': 'u2', 'count': '1'}, seq: 1),
              said('Салом дӯстон', seq: 2),
              said('Ҷавоб ба савол', from: 'u2', seq: 3, replyTo: 2, editedAt: noon),
              said('Ҷавоб ба нестшуда', seq: 4, replyTo: 1000),
              said('Ман меоям https://example.com/a', from: 'me', seq: 5, editedAt: noon),
              said('Ҷавоби ман', from: 'me', seq: 6, replyTo: 2),
              said('бинед https://example.com/a', seq: 7),
              said('Нарафт', from: 'me', id: 'f', state: MessageState.failed),
              said('Ҳанӯз меравад', from: 'me', id: 'w'),
            ],
          )..line = LineState.noInternet,
          language: 'tg',
          size: const Size(400, 1400),
          brightness: brightness,
          platform: platform,
          still: true,
        );
        final all = await _measure(tester);
        expect(all.length, greaterThan(40));
        expect(
          [
            for (final (word, ratio) in all)
              if (ratio < 4.5) '$word ${ratio.toStringAsFixed(2)}',
          ],
          isEmpty,
        );
        await phone.leave();
      });
    }
  }
}
