import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/photo_store.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/notice.dart';

import '../fakes.dart' show silentApi;
import 'all_parts.dart';
import 'over.dart';
import 'support.dart';

// Every shared part in every state: it fits, a finger can hit it and a screen
// reader can name it, on the narrowest phone and on a tablet, in three
// languages, with text half as large again, on both platforms.
//
// With SAKINA_PICTURES=<folder> it also writes a picture of each.

late Directory _temp;
late File _photo;

/// A picture for the faces that have one: a round of light on a ground.
Future<File> _draw(Directory folder) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const size = 160.0;
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, size, size),
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        const Offset(size, size),
        const [Color(0xFF274B7A), Color(0xFFDDA74B)],
      ),
  );
  canvas.drawCircle(
    const Offset(size / 2, size / 2),
    size / 3,
    Paint()..color = const Color(0xFFF3E6CF),
  );
  final image =
      await recorder.endRecording().toImage(size.toInt(), size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return File('${folder.path}/photo.png')
      .writeAsBytes(bytes!.buffer.asUint8List());
}

AllParts _parts() => AllParts(photos: PhotoStore(silentApi()), photo: _photo);

/// It waits to come: a tick that is not set.
bool _isUnseen(RenderObject object) {
  for (RenderObject? at = object; at != null; at = at.parent) {
    if (at is RenderAnimatedOpacity && at.opacity.value == 0) return true;
  }
  return false;
}

/// How far the words and the icons on the screen stand from what is behind
/// them, and how far they have to: the ground is the colour most of the edge
/// of their box has. What cannot be pressed now may be fainter, and is not looked at.
Future<List<(String, double, double)>> _contrasts(
  WidgetTester tester, {
  required bool day,
}) async {
  final view = tester.binding.renderViews.first;
  final size = view.flutterView.physicalSize;
  final layer = view.debugLayer! as OffsetLayer;
  final bytes = (await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size);
    final bytes = await image.toByteData();
    image.dispose();
    return bytes;
  }))!;
  final off = (day ? SakinaPalette.day : SakinaPalette.night).inkOff;
  final found = <(String, double, double)>[];
  for (final paragraph in renders<RenderParagraph>(tester)) {
    if (_isUnseen(paragraph)) continue;
    final box = MatrixUtils.transformRect(
      paragraph.getTransformTo(null),
      Offset.zero & paragraph.size,
    ).intersect(Offset.zero & size);
    if (box.width < 2 || box.height < 2) continue;
    // Round the box and not in it: an icon may fill its own.
    final round = box.inflate(1).intersect(Offset.zero & size);
    final counts = <int, int>{};
    for (var y = round.top.floor(); y < round.bottom.floor(); y++) {
      for (var x = round.left.floor(); x < round.right.floor(); x++) {
        if (box.contains(Offset(x + .5, y + .5))) continue;
        final at = (y * size.width.toInt() + x) * 4;
        final colour = bytes.getUint32(at);
        counts[colour] = (counts[colour] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) continue;
    final most =
        counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    final ground = Color.fromARGB(
      255,
      most >> 24 & 255,
      most >> 16 & 255,
      most >> 8 & 255,
    );
    void look(InlineSpan span, TextStyle? above) {
      final style = above?.merge(span.style) ?? span.style;
      if (span is! TextSpan) return;
      final text = span.text?.trim() ?? '';
      final colour = style?.color;
      if (text.isNotEmpty && colour != null && colour.a > 0 && colour != off) {
        final icon = style!.fontFamily == 'Sakina Icons';
        final large = (style.fontSize ?? 14) >= 24;
        found.add((
          icon ? 'icon ${text.runes.first.toRadixString(16)}' : text,
          contrastOf(Color.alphaBlend(colour, ground), ground),
          icon || large ? 3 : 4.5,
        ));
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        look(child, style);
      }
    }

    look(paragraph.text, null);
  }
  return found;
}

void main() {
  setUpAll(() async {
    await loadFonts();
    _temp = Directory.systemTemp.createTempSync('sakina_kit');
    _photo = await _draw(_temp);
  });
  tearDownAll(() => _temp.deleteSync(recursive: true));

  for (final platform in [android, iPhone]) {
    for (final width in [320.0, 375.0, 412.0, 834.0]) {
      testWidgets('all parts, ${platform.name}, $width wide', (tester) async {
        // Long enough for everything to be built and looked at.
        phone(tester, width, height: 2600, top: 24, bottom: 24);
        final meaning = tester.ensureSemantics();
        final parts = _parts();
        final wrong = <String>[];
        for (final name in parts.pages.keys) {
          for (final language in ['ru', 'tg', 'en']) {
            for (final text in [1.0, 1.5]) {
              await tester.pumpWidget(const SizedBox());
              await tester.pumpWidget(app(
                Builder(builder: parts.pages[name]!),
                platform: platform,
                language: language,
                text: text,
              ));
              await tester.pump(const Duration(milliseconds: 300));
              final where = '$name $language $text';
              Object? error;
              while ((error = tester.takeException()) != null) {
                wrong.add('$where: ${'$error'.split('\n').first}');
              }
              for (final node in controls(tester)) {
                final data = node.getSemanticsData();
                final box = onScreen(node);
                // Only the part of a row that is on the screen is told.
                if (box.bottom > 2600 - .01) continue;
                final what = [data.label, data.tooltip, data.hint, data.value]
                    .firstWhere((s) => s.isNotEmpty, orElse: () => '');
                if (what.isEmpty) wrong.add('$where: no name at $box');
                // A message is as high as its words and as wide as the column:
                // two of them stand 2 apart, so 48 for each is not to be had.
                final message = (name == 'bubbles' || name == 'chat') &&
                    data.hasAction(SemanticsAction.longPress);
                if (box.width < 47.99 || box.height < (message ? 36 : 47.99)) {
                  wrong.add('$where: "$what" is ${box.size}');
                }
                if (box.left < -.01 || box.right > width + .01) {
                  wrong.add('$where: "$what" runs out, $box');
                }
              }
            }
          }
        }
        expect(wrong.toSet(), isEmpty, reason: wrong.toSet().join('\n'));
        meaning.dispose();
      });
    }
  }

  for (final platform in [android, iPhone]) {
    for (final width in [320.0, 375.0, 412.0, 834.0]) {
      testWidgets('what opens over a page, ${platform.name}, $width wide',
          (tester) async {
        phone(tester, width, height: 700, top: 24, bottom: 24);
        final meaning = tester.ensureSemantics();
        final parts = _parts();
        final wrong = <String>[];
        for (final MapEntry(key: name, value: over) in overs.entries) {
          for (final language in ['ru', 'tg', 'en']) {
            for (final text in [1.0, 1.5]) {
              await tester.pumpWidget(const SizedBox());
              await tester.pumpWidget(app(
                Builder(builder: parts.pages[over.page]!),
                platform: platform,
                language: language,
                text: text,
              ));
              await tester.pump(const Duration(milliseconds: 300));
              // What is under it is looked at by the test above.
              while (tester.takeException() != null) {}
              final before = controls(tester).map((n) => n.id).toSet();
              await over.open(tester);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 600));
              await tester.pump(const Duration(milliseconds: 600));
              final where = '$name $language $text';
              Object? error;
              while ((error = tester.takeException()) != null) {
                wrong.add('$where: ${'$error'.split('\n').first}');
              }
              final own = controls(tester)
                  .where((node) => !before.contains(node.id))
                  .toList();
              if (own.isEmpty) wrong.add('$where: nothing to press');
              for (final node in own) {
                final data = node.getSemanticsData();
                final box = onScreen(node);
                final what = [data.label, data.tooltip, data.value]
                    .firstWhere((s) => s.isNotEmpty, orElse: () => '');
                if (what.isEmpty) wrong.add('$where: no name at $box');
                // A row of a menu is 44 on an iPhone, as its own are.
                final least = platform == iPhone && name.startsWith('menu')
                    ? 43.99
                    : 47.99;
                if (box.width < 47.99 || box.height < least) {
                  wrong.add('$where: "$what" is ${box.size}');
                }
                if (box.left < -.01 || box.right > width + .01) {
                  wrong.add('$where: "$what" runs out, $box');
                }
              }
            }
          }
        }
        expect(wrong.toSet(), isEmpty, reason: wrong.toSet().join('\n'));
        meaning.dispose();
      });
    }
  }

  for (final day in [false, true]) {
    testWidgets('words and icons stand out, ${day ? 'day' : 'night'}',
        (tester) async {
      phone(tester, 375, height: 2600);
      final parts = _parts();
      final faint = <String>[];
      for (final platform in [android, iPhone]) {
        for (final name in parts.pages.keys) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(app(
            Builder(builder: parts.pages[name]!),
            platform: platform,
            day: day,
          ));
          await tester.pump(const Duration(milliseconds: 300));
          final looked = await _contrasts(tester, day: day);
          expect(looked, isNotEmpty);
          for (final (words, ratio, needs) in looked) {
            if (ratio < needs) {
              faint.add('$name ${platform.name}: "$words" '
                  '${ratio.toStringAsFixed(2)}');
            }
          }
        }
      }
      expect(faint, isEmpty, reason: faint.join('\n'));
    });
  }

  if (picturesFolder != null) _pictures();
}

void _pictures() {
  for (final platform in [android, iPhone]) {
    for (final day in [false, true]) {
      testWidgets('pictures, ${platform.name}, ${day ? 'day' : 'night'}',
          (tester) async {
        debugDisableShadows = false;
        phone(tester, 390,
            height: 780,
            top: platform == iPhone ? 47 : 24,
            bottom: platform == iPhone ? 34 : 24,
            ratio: 2);
        final parts = _parts();
        final look = '${platform.name}-${day ? 'day' : 'night'}';
        for (final name in parts.pages.keys) {
          for (final text in name == 'rows' || name == 'chat' || name == 'list'
              ? [1.0, 1.5]
              : [1.0]) {
            await tester.pumpWidget(const SizedBox());
            await tester.pumpWidget(app(
              Builder(builder: parts.pages[name]!),
              platform: platform,
              day: day,
              language: day ? 'tg' : 'ru',
              text: text,
            ));
            await settle(tester);
            await takePicture(tester, '$name${text == 1 ? '' : '-large'}-$look');
          }
          if (name == 'list' || name == 'search') {
            await tester.drag(
                find.byType(CustomScrollView), const Offset(0, -46));
            await settle(tester);
            await takePicture(tester, '$name-scrolled-$look');
          }
          if (name == 'notices') {
            showSakinaSnack(
              tester.element(find.byType(SakinaBanner).first),
              words(day ? 'tg' : 'ru').t('conversations.chat_deleted'),
              action: words(day ? 'tg' : 'ru').t('kit.undo'),
              onAction: () {},
            );
            await settle(tester);
            await takePicture(tester, 'snack-$look');
          }
        }
        for (final MapEntry(key: name, value: over) in overs.entries) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(app(
            Builder(builder: parts.pages[over.page]!),
            platform: platform,
            day: day,
            language: day ? 'tg' : 'ru',
          ));
          await settle(tester);
          await over.open(tester);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          await settle(tester);
          await takePicture(tester, '$name-$look');
        }
        debugDisableShadows = true;
      });
    }
  }
}
