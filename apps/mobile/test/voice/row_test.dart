/// The row itself: its height, its sizes, what is painted while it records,
/// and the whole of it without a finger.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/icons.dart';

import 'support.dart';

const _short = Duration(milliseconds: 400);

/// Which of the two painters of bars, or the kind of the object.
String _named(RenderObject object) => switch (object) {
      RenderCustomPaint(:final painter?) => painter.runtimeType.toString(),
      _ => object.runtimeType.toString(),
    };

/// What is built and what is painted while [work] goes on.
Future<({List<String> built, List<String> painted})> _counted(
  Future<void> Function() work,
) async {
  final built = <String>[];
  final painted = <String>[];
  debugOnRebuildDirtyWidget = (element, _) => built.add(element.widget.runtimeType.toString());
  debugOnProfilePaint = (object) => painted.add(_named(object));
  try {
    await work();
  } finally {
    debugOnRebuildDirtyWidget = null;
    debugOnProfilePaint = null;
  }
  return (built: built, painted: painted);
}

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final language in ['ru', 'tg']) {
      for (final text in [1.0, 1.5]) {
        testWidgets('the row keeps its height, and grows with large words: ${platform.name}, $language, text $text, 320',
            (tester) async {
          final stage = await Stage.open(
            tester,
            platform: platform,
            language: language,
            text: text,
            size: const Size(320, 640),
          );
          final heights = <String, double>{};
          void measure(String state) {
            heights[state] = tester.getSize(stage.row).height;
            // What is said is as large as everywhere, and no word is broken.
            final said = find.descendant(of: stage.row, matching: find.byType(RichText));
            for (final element in said.evaluate()) {
              final words = element.renderObject! as RenderParagraph;
              if (words.text.style?.fontFamily == SakinaIcons.mic.fontFamily) continue;
              final why = '$state: ${words.text.toPlainText()}';
              expect(words.textScaler.scale(10), 10 * text, reason: why);
              expect(words.size.width + .5,
                  greaterThanOrEqualTo(words.getMinIntrinsicWidth(double.infinity)),
                  reason: why);
              expect(
                words.getTransformTo(tester.renderObject(stage.row)).getMaxScaleOnAxis(),
                1,
                reason: why,
              );
            }
          }

          /// A button is where it is drawn: whole, and large enough to hit.
          void hits(Finder button) {
            final at = tester.getRect(button);
            expect(at.height, greaterThanOrEqualTo(48), reason: '$button is $at');
            expect(at.width, greaterThanOrEqualTo(48), reason: '$button is $at');
            expect(at.left, greaterThanOrEqualTo(0));
            expect(at.right, lessThanOrEqualTo(320));
            final row = tester.getRect(stage.row);
            expect(at.top, greaterThanOrEqualTo(row.top - .5), reason: '$button is $at in $row');
            expect(at.bottom, lessThanOrEqualTo(row.bottom + .5), reason: '$button is $at in $row');
          }

          measure('rest');
          final finger = await stage.press();
          await tester.pump(_short);
          measure('held');
          await finger.moveBy(const Offset(0, -64));
          await tester.pump(_short);
          measure('hands-free');
          hits(stage.stop);
          hits(stage.send);
          await stage.phone.hears(0, const Duration(seconds: 4));
          measure('silent');
          await tester.tap(stage.stop);
          await stage.bench.wait(const Duration(seconds: 1));
          measure('stopped');
          // How long it is, whole, before the words that throw it away.
          final length = find.descendant(
            of: stage.row,
            matching: find.textContaining(RegExp(r'^\d+:\d\d$')),
          );
          final said = tester.renderObject<RenderParagraph>(
            find.descendant(of: length, matching: find.byType(RichText)),
          );
          expect(said.size.width + .5, greaterThanOrEqualTo(said.getMaxIntrinsicWidth(100)));
          expect(tester.getRect(length).right,
              lessThanOrEqualTo(tester.getRect(stage.delete).left));
          hits(stage.play);
          hits(stage.delete);
          hits(stage.send);
          expect(tester.getRect(stage.delete).overlaps(tester.getRect(stage.play)), isFalse);
          expect(tester.getRect(stage.delete).overlaps(tester.getRect(stage.send)), isFalse);

          final rest = heights['rest']!;
          expect(heights['hands-free'], rest, reason: '$heights');
          if (text == 1) {
            // Nothing over the row moves when it starts, in no language.
            expect(heights.values.toSet(), hasLength(1), reason: '$heights');
          } else {
            // Large words have the room they need.
            for (final height in heights.values) {
              expect(height, inInclusiveRange(rest, 120), reason: '$heights');
            }
          }
          await stage.close();
        });
      }
    }
  }

  testWidgets('while it records only the bars are painted, and nothing is built', (tester) async {
    final stage = await Stage.open(tester);
    await stage.handsFree();
    await stage.phone.hears(.5, const Duration(milliseconds: 100));

    final seen = await _counted(
      () => stage.phone.hears(.5, const Duration(milliseconds: 300)),
    );
    expect(seen.built, isEmpty);
    expect(seen.painted.toSet(), {'StripPainter'});
    expect(seen.painted, hasLength(6));
    await stage.close();
  });

  testWidgets('a finger that moves to the left moves the words and builds nothing',
      (tester) async {
    final stage = await Stage.open(tester);
    final finger = await stage.press();
    await tester.pump(const Duration(milliseconds: 300));
    final words = find.text(stage.t('conversations.slide_cancel'));
    final before = tester.getTopLeft(words).dx;

    final seen = await _counted(() async {
      await finger.moveBy(const Offset(-40, 0));
      await tester.pump();
    });
    expect(tester.getTopLeft(words).dx, before - 20);
    expect(seen.built, isEmpty);
    expect(seen.painted, isNot(contains('StripPainter')));
    expect(seen.painted, isNot(contains('RenderDecoratedBox')));
    await finger.cancel();
    await stage.close();
  });

  testWidgets('with less movement the bars are drawn once a second', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    final stage = await Stage.open(tester);
    await stage.handsFree();
    final seen = await _counted(
      () => stage.phone.hears(.5, const Duration(seconds: 3)),
    );
    expect(seen.painted.where((p) => p == 'StripPainter'), hasLength(3));
    await stage.close();
  });

  testWidgets('a screen reader: a press records hands-free, and each step is said',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final stage = await Stage.open(tester);
    tester.takeAnnouncements();
    List<String> said() => [for (final a in tester.takeAnnouncements()) a.message];
    Future<void> activate(String key) async {
      tester.semantics.tap(find.semantics.byLabel(stage.t(key)));
      await stage.bench.wait(const Duration(seconds: 1));
    }

    await activate('kit.record');
    expect(stage.button('app.voice_stop'), findsOneWidget);
    expect(said(), [stage.t('app.voice_recording')]);
    // What lies under the row is not there to be found.
    expect(find.semantics.byLabel(stage.t('kit.record')), findsNothing);

    await stage.phone.hears(0, const Duration(seconds: 3));
    expect(said(), [stage.t('app.voice_unheard')]);

    await activate('app.voice_stop');
    expect(said(), [stage.t('app.voice_stopped')]);

    await activate('kit.send');
    await stage.bench.wait(const Duration(seconds: 2));
    expect(said(), [stage.t('kit.tick.sent')]);
    expect(stage.voices, hasLength(1));
    await stage.close();
    semantics.dispose();
  });

  testWidgets('a keyboard: Enter on the microphone records, and Send has the focus',
      (tester) async {
    final stage = await Stage.open(tester);
    Focus.of(
      tester.element(find.descendant(of: stage.mic, matching: find.byType(Icon)).first),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await stage.bench.wait(const Duration(seconds: 1));
    expect(FocusManager.instance.primaryFocus!.debugLabel, 'voice send');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await stage.bench.wait(const Duration(seconds: 2));
    expect(stage.voices, hasLength(1));
    await stage.close();
  });
}
