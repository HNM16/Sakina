import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/theme.dart';

import 'support.dart';

const _under = ValueKey('under');
const _over = ValueKey('over');

/// A page and the page it opens. [asks] makes the upper one refuse to pop.
Widget _pages({
  Route<void> Function(Widget page)? route,
  bool asks = false,
  VoidCallback? onAsked,
  VoidCallback? onTapUnder,
  VoidCallback? onTapOver,
}) {
  final over = Scaffold(
    key: _over,
    appBar: AppBar(title: const Text('over')),
    body: Center(
      child: ElevatedButton(onPressed: onTapOver ?? () {}, child: const Text('press')),
    ),
  );
  return Builder(
    builder: (context) => Scaffold(
      key: _under,
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextButton(
            onPressed: () {
              final page = asks
                  ? PopScope(
                      canPop: false,
                      onPopInvokedWithResult: (popped, _) {
                        if (!popped) onAsked?.call();
                      },
                      child: over,
                    )
                  : over;
              Navigator.of(context).push(
                route?.call(page) ?? SakinaPageRoute<void>(builder: (_) => page),
              );
            },
            child: const Text('open'),
          ),
          TextButton(onPressed: onTapUnder ?? () {}, child: const Text('beneath')),
        ],
      ),
    ),
  );
}

/// The page is built and painted in the first two frames and then moves.
Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump();
}

Future<void> _opened(WidgetTester tester) async {
  await _open(tester);
  await tester.pump(ms(320));
  await tester.pump(ms(20));
}

double _x(WidgetTester tester, Key key) =>
    tester.getTopLeft(find.byKey(key, skipOffstage: false)).dx;

/// How dark the page beneath is, as it was painted.
double _dark(WidgetTester tester, Color dim) {
  Color? seen;
  final painters = find.descendant(
    of: find.byType(Overlay),
    matching: find.byWidgetPredicate(
      (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_UnderPainter',
    ),
  );
  for (final element in painters.evaluate()) {
    final canvas = _Darks();
    (element.widget as CustomPaint).painter!.paint(canvas, element.size!);
    seen = canvas.color ?? seen;
  }
  expect(seen?.withValues(alpha: 1) ?? dim.withValues(alpha: 1), dim.withValues(alpha: 1));
  return seen == null ? 0 : seen.a / dim.a;
}

class _Darks implements Canvas {
  Color? color;
  Rect? rect;

  @override
  void drawRect(Rect rect, Paint paint) {
    if (paint.shader != null) return;
    color = paint.color;
    this.rect = rect;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

double _curve(double t) => SakinaMotion.pageCurve.transform(t);

/// A finger that goes [way] of the width in ten steps and is let go. With
/// [pace], in widths a second, the steps carry the times of a flick.
Future<void> _drag(
  WidgetTester tester,
  double way, {
  double? pace,
  double from = 4,
}) async {
  final width = tester.view.physicalSize.width;
  final finger = await tester.startGesture(Offset(from, 400));
  for (var i = 1; i <= 10; i += 1) {
    await finger.moveBy(
      Offset(way * width / 10, 0),
      timeStamp: pace == null ? Duration.zero : ms(way.abs() / 10 / pace * 1000 * i),
    );
  }
  await finger.up(
    timeStamp: pace == null ? Duration.zero : ms(way.abs() / pace * 1000),
  );
}

/// How long it takes, in steps of 4 ms, until [done].
Future<int> _until(WidgetTester tester, bool Function() done) async {
  var time = 0;
  await tester.pump();
  while (!done()) {
    await tester.pump(ms(4));
    time += 4;
    if (time > 1000) fail('it never ended');
  }
  return time;
}

void main() {
  group('a page opens', () {
    for (final width in widths) {
      testWidgets('over the full width, $width wide', (tester) async {
        screen(tester, width);
        await tester.pumpWidget(app(_pages()));
        await _open(tester);
        expect(_x(tester, _over), width);
        expect(_x(tester, _under), 0);

        const dim = 0;
        expect(_dark(tester, SakinaPalette.night.pageDim), dim);

        for (final time in [80, 160, 240]) {
          await tester.pump(ms(80));
          final gone = 1 - _curve(time / 320);
          expect(_x(tester, _over), moreOrLessEquals(gone * width, epsilon: width * .01));
          expect(
            _x(tester, _under),
            moreOrLessEquals(-(1 - gone) * width / 3, epsilon: width * .01),
          );
          expect(
            _dark(tester, SakinaPalette.night.pageDim),
            moreOrLessEquals(1 - gone * gone * gone, epsilon: .01),
          );
        }

        await tester.pump(ms(79));
        expect(tester.hasRunningAnimations, isTrue);
        await tester.pump(ms(1));
        expect(_x(tester, _over), 0);
        await tester.pump();
        expect(tester.hasRunningAnimations, isFalse);
      });
    }

    testWidgets('and goes back the same way in the same time', (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages()));
      await _opened(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      expect(_x(tester, _over), 0);
      await tester.pump(ms(160));
      final gone = _curve(.5);
      expect(_x(tester, _over), moreOrLessEquals(gone * 360, epsilon: 3.6));
      expect(_x(tester, _under), moreOrLessEquals(-(1 - gone) * 120, epsilon: 3.6));
      expect(
        _dark(tester, SakinaPalette.night.pageDim),
        moreOrLessEquals(1 - gone * gone * gone, epsilon: .01),
      );
      await tester.pump(ms(159));
      expect(find.byKey(_over), findsOneWidget);
      await tester.pump(ms(1));
      await tester.pump();
      expect(find.byKey(_over), findsNothing);
      expect(_x(tester, _under), 0);
    });

    testWidgets('by day under a dark of its own', (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages(), day: true));
      await _open(tester);
      await tester.pump(ms(60));
      final gone = 1 - _curve(60 / 320);
      expect(SakinaPalette.day.pageDim.a, moreOrLessEquals(.2, epsilon: .01));
      expect(
        _dark(tester, SakinaPalette.day.pageDim),
        moreOrLessEquals(1 - gone * gone * gone, epsilon: .01),
      );
    });

    testWidgets('from the other side where words go from right to left',
        (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages(), direction: TextDirection.rtl));
      await _open(tester);
      expect(_x(tester, _over), -360);
      await tester.pump(ms(80));
      expect(_x(tester, _over), lessThan(0));
      expect(_x(tester, _under), greaterThan(0));
      await tester.pump(ms(260));
      expect(_x(tester, _over), 0);

      // The finger comes from the right edge.
      final finger = await tester.startGesture(const Offset(356, 400));
      for (var i = 0; i < 10; i += 1) {
        await finger.moveBy(const Offset(-20, 0));
      }
      await tester.pump();
      expect(_x(tester, _over), -190);
      await finger.up();
      await tester.pumpAndSettle();
      expect(find.byKey(_over), findsNothing);
    });

    testWidgets('and a plain MaterialPageRoute has the same picture',
        (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(
        _pages(route: (page) => MaterialPageRoute<void>(builder: (_) => page)),
      ));
      await _open(tester);
      expect(_x(tester, _over), 360);
      await tester.pump(ms(160));
      var gone = 1 - _curve(.5);
      expect(_x(tester, _over), moreOrLessEquals(gone * 360, epsilon: 3.6));
      expect(_x(tester, _under), moreOrLessEquals(-(1 - gone) * 120, epsilon: 3.6));
      await tester.pump(ms(180));
      expect(_x(tester, _over), 0);

      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(ms(160));
      gone = _curve(.5);
      expect(_x(tester, _over), moreOrLessEquals(gone * 360, epsilon: 3.6));
      await tester.pump(ms(160));
      await tester.pump();
      expect(find.byKey(_over), findsNothing);
    });
  });

  group('Back under the finger', () {
    testWidgets('follows it one to one after ten pixels', (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages()));
      await _opened(tester);

      final finger = await tester.startGesture(const Offset(5, 400));
      await finger.moveBy(const Offset(9, 1));
      await tester.pump();
      expect(_x(tester, _over), 0);
      await finger.moveBy(const Offset(21, 1));
      await tester.pump();
      expect(_x(tester, _over), moreOrLessEquals(20, epsilon: .01));
      expect(_x(tester, _under), moreOrLessEquals(-120 + 20 / 3, epsilon: .01));
      await finger.moveBy(const Offset(100, 40));
      await tester.pump();
      expect(_x(tester, _over), moreOrLessEquals(120, epsilon: .01));
      await finger.moveBy(const Offset(-70, 0));
      await tester.pump();
      expect(_x(tester, _over), moreOrLessEquals(50, epsilon: .01));
      await finger.up();
      await tester.pumpAndSettle();
      expect(_x(tester, _over), 0);
    });

    testWidgets('starts in the first twenty pixels and nowhere else',
        (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages()));
      await _opened(tester);
      await _drag(tester, .6, from: SakinaPageTransitions.edgeWidth + 1);
      await tester.pumpAndSettle();
      expect(find.byKey(_over), findsOneWidget);
      await _drag(tester, .6, from: SakinaPageTransitions.edgeWidth - 1);
      await tester.pumpAndSettle();
      expect(find.byKey(_over), findsNothing);
    });

    for (final width in widths) {
      testWidgets('let go at 30% it returns, at 36% it leaves, $width wide',
          (tester) async {
        screen(tester, width);
        await tester.pumpWidget(app(_pages()));
        await _opened(tester);

        await _drag(tester, .30);
        await tester.pumpAndSettle();
        expect(find.byKey(_over), findsOneWidget);
        expect(_x(tester, _over), 0);

        await _drag(tester, .36);
        final time = await _until(
          tester,
          () => find.byKey(_over).evaluate().isEmpty,
        );
        expect(time, inInclusiveRange(80, 204));
      });
    }

    for (final width in widths) {
      testWidgets('a flick leaves at 10%, $width wide', (tester) async {
        screen(tester, width);
        await tester.pumpWidget(app(_pages()));
        await _opened(tester);
        await _drag(tester, .10, pace: .8);
        await tester.pumpAndSettle();
        expect(find.byKey(_over), findsOneWidget, reason: 'too slow');
        await _drag(tester, .10, pace: 1.4);
        final time = await _until(
          tester,
          () => find.byKey(_over).evaluate().isEmpty,
        );
        expect(time, inInclusiveRange(80, 204));
      });
    }

    testWidgets('one thrown the other way returns', (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages()));
      await _opened(tester);
      final finger = await tester.startGesture(const Offset(5, 400));
      for (var i = 1; i <= 10; i += 1) {
        await finger.moveBy(const Offset(20, 0), timeStamp: ms(16 * i));
      }
      for (var i = 1; i <= 6; i += 1) {
        await finger.moveBy(const Offset(-10, 0), timeStamp: ms(160 + 8 * i));
      }
      await finger.up(timeStamp: ms(210));
      await tester.pumpAndSettle();
      expect(find.byKey(_over), findsOneWidget);
      expect(_x(tester, _over), 0);
    });

    testWidgets('it leaves in no less than 80 ms from anywhere', (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages()));
      await _opened(tester);
      await _drag(tester, .95);
      final time = await _until(
        tester,
        () => find.byKey(_over).evaluate().isEmpty,
      );
      expect(time, inInclusiveRange(80, 88));
    });

    testWidgets('it comes home in no less than 120 ms', (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages()));
      await _opened(tester);
      await _drag(tester, .10);
      final time = await _until(tester, () => _x(tester, _over) == 0);
      expect(time, inInclusiveRange(100, 124));
    });

    testWidgets('a finger that goes up or down is not taken', (tester) async {
      screen(tester, 360);
      final list = ScrollController();
      addTearDown(list.dispose);
      await tester.pumpWidget(app(Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(SakinaPageRoute<void>(
              builder: (_) => Scaffold(
                key: _over,
                body: ListView.builder(
                  controller: list,
                  itemBuilder: (_, i) => SizedBox(height: 60, child: Text('$i')),
                ),
              ),
            )),
            child: const Text('open'),
          ),
        ),
      )));
      await _opened(tester);
      final finger = await tester.startGesture(const Offset(8, 500));
      for (var i = 0; i < 10; i += 1) {
        await finger.moveBy(const Offset(9, -12));
      }
      await tester.pump();
      expect(_x(tester, _over), 0);
      expect(list.offset, greaterThan(60));
      await finger.up();
      await tester.pumpAndSettle();
      expect(_x(tester, _over), 0);
    });
  });

  group('a page on its way', () {
    testWidgets('is taken by Back from where it is', (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages()));
      await _open(tester);
      await tester.pump(ms(60));
      final at = _x(tester, _over);
      expect(at, inInclusiveRange(20, 340));

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(_x(tester, _over), moreOrLessEquals(at, epsilon: .01));
      await tester.pump(ms(16));
      expect(_x(tester, _over), greaterThan(at));
      expect(_x(tester, _over), lessThan(at + 180));
      await tester.pumpAndSettle();
      expect(find.byKey(_over), findsNothing);
    });

    testWidgets('is taken by a finger from where it is', (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages()));
      await _open(tester);
      await tester.pump(ms(60));
      final at = _x(tester, _over);
      final finger = await tester.startGesture(const Offset(5, 400));
      await finger.moveBy(const Offset(11, 0));
      await finger.moveBy(const Offset(30, 0));
      await tester.pump(ms(8));
      expect(_x(tester, _over), moreOrLessEquals(at + 31, epsilon: .01));
      await tester.pump(ms(100));
      expect(_x(tester, _over), moreOrLessEquals(at + 31, epsilon: .01));
      await finger.moveBy(Offset(-(at + 31), 0));
      await finger.up();
      await tester.pumpAndSettle();
      expect(_x(tester, _over), 0);
    });

    testWidgets('takes no taps for 330 ms', (tester) async {
      screen(tester, 360);
      var taps = 0;
      await tester.pumpWidget(app(_pages(onTapOver: () => taps += 1)));
      await _open(tester);
      await tester.pump(ms(200));
      await tester.tapAt(const Offset(180, 418));
      await tester.pump(ms(120));
      expect(_x(tester, _over), 0);
      expect(taps, 0);
      await tester.pump(ms(20));
      await tester.tap(find.text('press'));
      expect(taps, 1);
    });

    testWidgets('and none while a finger has it', (tester) async {
      screen(tester, 360);
      var taps = 0;
      await tester.pumpWidget(app(_pages(onTapOver: () => taps += 1)));
      await _opened(tester);
      final finger = await tester.startGesture(const Offset(5, 600));
      await finger.moveBy(const Offset(12, 0));
      await tester.pump();
      await tester.tap(find.text('press'), warnIfMissed: false);
      expect(taps, 0);
      await finger.up();
      await tester.pumpAndSettle();
      await tester.tap(find.text('press'));
      expect(taps, 1);
    });

    testWidgets('and the page it uncovers waits as long', (tester) async {
      screen(tester, 360);
      var taps = 0;
      await tester.pumpWidget(app(_pages(onTapUnder: () => taps += 1)));
      await _opened(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(ms(200));
      await tester.tap(find.text('beneath'), warnIfMissed: false);
      expect(taps, 0);
      await tester.pump(ms(140));
      await tester.tap(find.text('beneath'));
      expect(taps, 1);
    });
  });

  group('a page that asks before it closes', () {
    testWidgets('gives a third, returns, and is asked', (tester) async {
      screen(tester, 360);
      var asked = 0;
      await tester.pumpWidget(app(_pages(asks: true, onAsked: () => asked += 1)));
      await _opened(tester);

      final finger = await tester.startGesture(const Offset(5, 400));
      await finger.moveBy(const Offset(10.5, 0));
      await finger.moveBy(const Offset(149.5, 0));
      await tester.pump();
      expect(_x(tester, _over), moreOrLessEquals(50, epsilon: .01));
      expect(asked, 0);
      await finger.up();
      await tester.pump();
      expect(asked, 1);
      await tester.pumpAndSettle();
      expect(find.byKey(_over), findsOneWidget);
      expect(_x(tester, _over), 0);
    });

    testWidgets('is not asked by a finger that changed its mind', (tester) async {
      screen(tester, 360);
      var asked = 0;
      await tester.pumpWidget(app(_pages(asks: true, onAsked: () => asked += 1)));
      await _opened(tester);
      await _drag(tester, .2);
      await tester.pumpAndSettle();
      expect(asked, 0);
      expect(_x(tester, _over), 0);
    });
  });

  group("Android's Back that shows where it leads", () {
    PredictiveBackEvent at(double progress) => PredictiveBackEvent.fromMap({
          'touchOffset': [5.0, 300.0],
          'progress': progress,
          'swipeEdge': 0,
        });

    Future<void> send(WidgetTester tester, String method, [Object? args]) =>
        tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture',
          const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
          (_) {},
        );

    Map<String, Object> map(double progress) => {
          'touchOffset': [5.0, 300.0],
          'progress': progress,
          'swipeEdge': 0,
        };

    testWidgets('moves the same page, and it goes on from there', (tester) async {
      screen(tester, 360);
      expect(at(.4).isButtonEvent, isFalse);
      await tester.pumpWidget(app(_pages()));
      await _opened(tester);
      await send(tester, 'startBackGesture', map(0));
      await send(tester, 'updateBackGestureProgress', map(.4));
      await tester.pump();
      expect(_x(tester, _over), moreOrLessEquals(144, epsilon: .01));

      await send(tester, 'commitBackGesture');
      var last = _x(tester, _over);
      var time = 0;
      await tester.pump();
      while (find.byKey(_over).evaluate().isNotEmpty) {
        expect(_x(tester, _over), greaterThanOrEqualTo(last - .01));
        last = _x(tester, _over);
        await tester.pump(ms(4));
        time += 4;
      }
      expect(time, inInclusiveRange(80, 204));
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('or returns when it is called off', (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(_pages()));
      await _opened(tester);
      await send(tester, 'startBackGesture', map(0));
      await send(tester, 'updateBackGestureProgress', map(.5));
      await send(tester, 'cancelBackGesture');
      await tester.pumpAndSettle();
      expect(find.byKey(_over), findsOneWidget);
      expect(_x(tester, _over), 0);
    });
  });
}
