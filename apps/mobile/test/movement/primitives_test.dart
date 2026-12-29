import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/indicators.dart';
import 'package:sakina/src/ui/motion_primitives.dart';
import 'package:sakina/src/ui/skeletons.dart';

import 'support.dart';

/// The light, while there is something of it to be seen.
final _light = find.byWidgetPredicate(
  (w) =>
      w is CustomPaint &&
      '${w.painter.runtimeType}' == '_LightPassPainter' &&
      (w.painter as dynamic).isLit as bool,
);

/// A message of mine, as the server and this phone have it.
class _Bubble extends StatelessWidget {
  const _Bubble(this.state);

  final MessageState state;

  @override
  Widget build(BuildContext context) => LightPass(
        passed: state == MessageState.sent,
        child: const SizedBox(width: 200, height: 60),
      );
}

Future<void> _show(WidgetTester tester, MessageState state) => tester
    .pumpWidget(app(Scaffold(body: Center(child: _Bubble(state)))));

/// Whether a light is seen at any moment of the next half a second.
Future<bool> _passes(WidgetTester tester) async {
  var seen = false;
  for (var i = 0; i < 32; i += 1) {
    await tester.pump(ms(16));
    seen = seen || _light.evaluate().isNotEmpty;
  }
  return seen;
}

void main() {
  group('the light passes', () {
    testWidgets('when what was being sent is sent, once', (tester) async {
      await _show(tester, MessageState.pending);
      await _show(tester, MessageState.sent);
      expect(await _passes(tester), isTrue);
      await _show(tester, MessageState.sent);
      expect(await _passes(tester), isFalse);
    });

    testWidgets('in 320 ms', (tester) async {
      await _show(tester, MessageState.pending);
      await _show(tester, MessageState.sent);
      await tester.pump();
      await tester.pump(ms(310));
      expect(_light, findsOneWidget);
      await tester.pump(ms(20));
      expect(_light, findsNothing);
      expect(SakinaMotion.tob, ms(320));
    });

    for (final (from, to) in [
      (MessageState.sent, MessageState.failed),
      (MessageState.pending, MessageState.failed),
      (MessageState.failed, MessageState.pending),
    ]) {
      testWidgets('not when ${from.name} becomes ${to.name}', (tester) async {
        await _show(tester, from);
        await tester.pump();
        await _show(tester, to);
        expect(await _passes(tester), isFalse);
      });
    }

    testWidgets('and not over what was sent before it was first shown',
        (tester) async {
      await _show(tester, MessageState.sent);
      expect(await _passes(tester), isFalse);
    });

    testWidgets('in a tone that can be seen on its ground', (tester) async {
      for (final day in [false, true]) {
        final palette = day ? SakinaPalette.day : SakinaPalette.night;
        for (final (ground, tone) in [
          (LightGround.mine, palette.mineInk.withValues(alpha: .4)),
          (LightGround.page, palette.accent.withValues(alpha: .62)),
        ]) {
          for (final passed in [false, true]) {
            await tester.pumpWidget(app(
              Scaffold(
                body: LightPass(
                  passed: passed,
                  ground: ground,
                  child: const SizedBox(width: 200, height: 60),
                ),
              ),
              day: day,
            ));
          }
          await tester.pump();
          await tester.pump(ms(160));
          final painter = tester.widget<CustomPaint>(_light).painter!;
          expect((painter as dynamic).colour, tone);
          await tester.pumpWidget(const SizedBox());
        }
      }
    });
  });

  group('the mark', () {
    testWidgets('pours, and is not drawn under 32', (tester) async {
      await tester.pumpWidget(app(const Scaffold(body: PouringMark())));
      expect(find.byType(SakinaMark), findsOneWidget);
      expect(find.text('Загрузка'), findsNothing);
      expect(tester.binding.transientCallbackCount, greaterThan(0));

      await tester.pumpWidget(app(const Scaffold(body: PouringMark(size: 32))));
      expect(find.byType(SakinaMark), findsOneWidget);
      await tester.pumpWidget(app(const Scaffold(body: PouringMark(size: 20))));
      expect(find.byType(SakinaMark), findsNothing);
      expect(tester.getSize(find.byType(PouringMark)), const Size(20, 20));
    });

    test('black and white change places and back, and stand in between', () {
      const poured = SakinaMotion.charkhPour / 2;
      expect(PouringMark.pouredAt(0), 0);
      expect(PouringMark.pouredAt(poured / 2), moreOrLessEquals(.5, epsilon: .03));
      expect(PouringMark.pouredAt(poured + .01), 1);
      expect(PouringMark.pouredAt(.499), 1);
      expect(PouringMark.pouredAt(.5 + poured / 2), moreOrLessEquals(1.5, epsilon: .03));
      expect(PouringMark.pouredAt(.999), 2);
    });

    test('the ring stands still between two turns of an eighth', () {
      const step = 1 / SakinaMotion.charkhPositions;
      expect(PouringMark.angleAt(0), 0);
      expect(
        PouringMark.angleAt(step * .8),
        moreOrLessEquals(PouringMark.angleAt(step * .99), epsilon: .0001),
      );
    });
  });

  group('the number', () {
    testWidgets('is 20 high, in the accent or quiet', (tester) async {
      for (final quiet in [false, true]) {
        await tester.pumpWidget(app(
          Scaffold(body: Center(child: UnreadBadge(count: 7, quiet: quiet))),
        ));
        await tester.pumpAndSettle();
        expect(tester.getSize(find.byType(UnreadBadge)).height, 20);
        final text = tester.widget<Text>(find.text('7'));
        expect(
          text.style!.color,
          quiet ? SakinaPalette.night.onBadgeQuiet : SakinaPalette.night.onAccent,
        );
      }
    });
  });

  testWidgets('a screen of blocks is not built again while it breathes',
      (tester) async {
    await tester.pumpWidget(app(const Scaffold(body: ChatListSkeleton())));
    await tester.pump(ms(50));
    final built = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) => built.add(element.widget);
    try {
      for (var i = 0; i < 20; i += 1) {
        await tester.pump(ms(16));
      }
    } finally {
      debugOnRebuildDirtyWidget = null;
    }
    expect(built, isEmpty);
    expect(find.bySemanticsLabel('Загрузка'), findsOneWidget);
  });
}
