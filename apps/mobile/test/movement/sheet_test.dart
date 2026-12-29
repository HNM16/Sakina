import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/sheet.dart';
import 'package:sakina/src/ui/shell.dart';
import 'package:sakina/src/ui/tab_bar.dart';

import 'support.dart';

const _content = ValueKey('content');
const _second = ValueKey('second');

/// A page with a button that opens a sheet of [height].
Widget _page({
  double height = 300,
  bool tall = false,
  VoidCallback? onTapPage,
  Widget Function(BuildContext context)? builder,
}) =>
    Scaffold(
      body: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 40),
            TextButton(
              onPressed: () => showSakinaSheet<void>(
                context,
                tall: tall,
                builder: builder ??
                    (_) => SizedBox(key: _content, height: height, width: 100),
              ),
              child: const Text('open'),
            ),
            TextButton(onPressed: onTapPage ?? () {}, child: const Text('page')),
          ],
        ),
      ),
    );

/// The sheet is built and painted in the first two frames and then moves.
Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump();
}

Rect _paper(WidgetTester tester, [Key content = _content]) => tester.getRect(
      find
          .ancestor(
            of: find.byKey(content, skipOffstage: false),
            matching: find.byWidgetPredicate(
              (w) => w is Material && w.clipBehavior == Clip.antiAlias,
              skipOffstage: false,
            ),
          )
          .first,
    );

/// Every dark on the screen, as it was painted: how strong, and where.
List<(double, Rect)> _darks(WidgetTester tester) {
  final seen = <(double, Rect)>[];
  for (final element in find
      .byWidgetPredicate(
        (w) => w is CustomPaint && '${w.painter.runtimeType}' == '_DarkPainter',
      )
      .evaluate()) {
    final canvas = _Rects();
    (element.widget as CustomPaint).painter!.paint(canvas, element.size!);
    final box = element.renderObject! as RenderBox;
    for (final (color, rect) in canvas.seen) {
      seen.add((
        color.a / SakinaPalette.night.scrim.a,
        rect.shift(box.localToGlobal(Offset.zero)),
      ));
    }
  }
  return seen;
}

class _Rects implements Canvas {
  final seen = <(Color, Rect)>[];

  @override
  void drawRect(Rect rect, Paint paint) => seen.add((paint.color, rect));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

double _curve(double t) => SakinaMotion.sheetCurve.transform(t);

Future<int> _untilGone(WidgetTester tester, [Key content = _content]) async {
  var time = 0;
  await tester.pump();
  while (find.byKey(content).evaluate().isNotEmpty) {
    await tester.pump(ms(4));
    time += 4;
    if (time > 1000) fail('it never went');
  }
  return time;
}

void main() {
  testWidgets('a sheet comes up in 260 ms with its dark', (tester) async {
    screen(tester, 360, height: 800);
    await tester.pumpWidget(app(_page()));
    await _open(tester);
    expect(_paper(tester).top, 800);
    final high = _paper(tester).height;

    await tester.pump(ms(130));
    final up = _curve(.5);
    expect(_paper(tester).top, moreOrLessEquals(800 - high * up, epsilon: high * .01));
    expect(_darks(tester).single.$1, moreOrLessEquals(up, epsilon: .01));
    expect(_darks(tester).single.$2, const Rect.fromLTWH(0, 0, 360, 800));

    await tester.pump(ms(129));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(ms(1));
    expect(_paper(tester).bottom, 800);
    expect(_darks(tester).single.$1, moreOrLessEquals(1, epsilon: .001));
  });

  testWidgets('and goes down in 200', (tester) async {
    screen(tester, 360, height: 800);
    await tester.pumpWidget(app(_page()));
    await _open(tester);
    await tester.pump(ms(400));
    await tester.tapAt(const Offset(180, 200));
    await tester.pump();
    await tester.pump(ms(100));
    final high = _paper(tester).height;
    expect(
      _paper(tester).top,
      moreOrLessEquals(800 - high * (1 - _curve(.5)), epsilon: high * .01),
    );
    expect(_darks(tester).single.$1, moreOrLessEquals(1 - _curve(.5), epsilon: .01));
    await tester.pump(ms(100));
    await tester.pump();
    expect(find.byKey(_content), findsNothing);
  });

  testWidgets('no tap reaches the page until it is gone', (tester) async {
    screen(tester, 360, height: 800);
    var taps = 0;
    await tester.pumpWidget(app(_page(onTapPage: () => taps += 1)));
    final page = tester.getCenter(find.text('page'));
    await _open(tester);
    await tester.tapAt(page);
    await tester.pump(ms(400));
    expect(find.byKey(_content), findsOneWidget, reason: 'a second tap');
    await tester.tapAt(page);
    await tester.pump();
    await tester.pump(ms(150));
    await tester.tapAt(page);
    expect(taps, 0);
    await tester.pumpAndSettle();
    await tester.tapAt(page);
    expect(taps, 1);
  });

  group('pulled down', () {
    Future<void> pull(WidgetTester tester, double way, {double? pace}) async {
      final finger = await tester.startGesture(_paper(tester).topCenter + const Offset(0, 10));
      final steps = way > 60 ? 10 : 4;
      // The first step is what it takes to know that it is a pull.
      await finger.moveBy(const Offset(0, 20));
      for (var i = 1; i <= steps; i += 1) {
        await finger.moveBy(
          Offset(0, way / steps),
          timeStamp:
              pace == null ? Duration.zero : ms(way / steps / pace * 1000 * i),
        );
      }
      await tester.pump();
      await finger.up(
        timeStamp: pace == null ? Duration.zero : ms(way / pace * 1000),
      );
    }

    testWidgets('it follows the finger and the dark goes with it', (tester) async {
      screen(tester, 360, height: 800);
      await tester.pumpWidget(app(_page()));
      await _open(tester);
      await tester.pump(ms(400));
      final top = _paper(tester).top;
      final high = _paper(tester).height;
      final finger = await tester.startGesture(Offset(180, top + 10));
      await finger.moveBy(const Offset(0, 20));
      await finger.moveBy(const Offset(0, 60));
      await tester.pump();
      final down = _paper(tester).top - top;
      expect(down, inInclusiveRange(60, 80));
      expect(_darks(tester).single.$1, moreOrLessEquals(1 - down / high, epsilon: .01));
      await finger.moveBy(const Offset(0, -200));
      await tester.pump();
      expect(_paper(tester).top, top, reason: 'never higher than its place');
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('less than 80 it returns', (tester) async {
      screen(tester, 360, height: 800);
      await tester.pumpWidget(app(_page()));
      await _open(tester);
      await tester.pump(ms(400));
      final top = _paper(tester).top;
      await pull(tester, 55);
      await tester.pumpAndSettle();
      expect(_paper(tester).top, top);
    });

    testWidgets('more than 80 it closes from where the finger left it',
        (tester) async {
      screen(tester, 360, height: 800);
      await tester.pumpWidget(app(_page()));
      await _open(tester);
      await tester.pump(ms(400));
      final top = _paper(tester).top;
      await pull(tester, 120);
      final left = _paper(tester).top;
      expect(left, greaterThan(top + 80));
      await tester.pump();
      expect(_paper(tester).top, moreOrLessEquals(left, epsilon: .5));
      final time = await _untilGone(tester);
      expect(time, inInclusiveRange(80, 200));
    });

    testWidgets('and when it is flicked', (tester) async {
      screen(tester, 360, height: 800);
      await tester.pumpWidget(app(_page()));
      await _open(tester);
      await tester.pump(ms(400));
      await pull(tester, 40, pace: 900);
      await tester.pumpAndSettle();
      expect(find.byKey(_content), findsNothing);
    });

    testWidgets('a list at its top takes the sheet with it', (tester) async {
      screen(tester, 360, height: 800);
      await tester.pumpWidget(app(_page(
        tall: true,
        builder: (_) => ListView.builder(
          key: _content,
          itemCount: 60,
          itemBuilder: (_, i) => SizedBox(height: 50, child: Text('row $i')),
        ),
      )));
      await _open(tester);
      await tester.pump(ms(400));
      final top = _paper(tester).top;
      await tester.drag(find.byKey(_content), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(_paper(tester).top, top);
      expect(find.text('row 0'), findsNothing);
      await tester.drag(find.byKey(_content), const Offset(0, 150));
      await tester.pumpAndSettle();
      expect(_paper(tester).top, top, reason: 'the list had this much to give');
      await tester.drag(find.byKey(_content), const Offset(0, 250));
      await tester.pumpAndSettle();
      expect(find.byKey(_content), findsNothing);
    });
  });

  group('a sheet opened from a sheet', () {
    Widget pair() => _page(
          builder: (context) => SizedBox(
            key: _content,
            height: 300,
            child: Center(
              child: TextButton(
                onPressed: () => showSakinaSheet<void>(
                  context,
                  builder: (_) => const SizedBox(key: _second, height: 200, width: 9),
                ),
                child: const Text('next'),
              ),
            ),
          ),
        );

    testWidgets('keeps the dark, and only the new one rises', (tester) async {
      screen(tester, 360, height: 800);
      await tester.pumpWidget(app(pair()));
      await _open(tester);
      await tester.pump(ms(400));
      await tester.tap(find.text('next'));
      await tester.pump();
      for (var i = 0; i < 20; i += 1) {
        expect(
          _darks(tester).single.$1,
          moreOrLessEquals(1, epsilon: .001),
          reason: 'one dark, as strong as it was, ${i * 16} ms in',
        );
        await tester.pump(ms(16));
      }
      expect(_paper(tester, _second).bottom, 800);
    });

    testWidgets('keeps it as well when it comes in the place of the first',
        (tester) async {
      screen(tester, 360, height: 800);
      await tester.pumpWidget(app(_page(
        builder: (context) => TextButton(
          key: _content,
          onPressed: () {
            final page = Navigator.of(context).context;
            Navigator.of(context).pop();
            showSakinaSheet<void>(
              page,
              builder: (_) => const SizedBox(key: _second, height: 200, width: 9),
            );
          },
          child: const Text('next'),
        ),
      )));
      await _open(tester);
      await tester.pump(ms(400));
      await tester.tap(find.text('next'));
      await tester.pump();
      for (var i = 0; i < 20; i += 1) {
        expect(_darks(tester).single.$1, moreOrLessEquals(1, epsilon: .001));
        await tester.pump(ms(16));
      }
      expect(find.byKey(_content), findsNothing);
    });
  });

  group('the paper', () {
    for (final width in widths) {
      testWidgets('is at most 88% high and 600 wide, $width wide', (tester) async {
        screen(tester, width, height: 800);
        await tester.pumpWidget(app(_page(height: 2000)));
        await _open(tester);
        await tester.pump(ms(400));
        final paper = _paper(tester);
        expect(paper.height, moreOrLessEquals(704, epsilon: .1));
        expect(paper.width, width < 600 ? width : 600);
        expect(paper.center.dx, width / 2);
        await tester.dragFrom(paper.center, const Offset(0, -300));
        await tester.pump();
        expect(tester.getTopLeft(find.byKey(_content)).dy, lessThan(paper.top - 100));
        await tester.pumpAndSettle();
      });
    }

    testWidgets('stands over the keyboard', (tester) async {
      screen(tester, 360, height: 800);
      await tester.pumpWidget(app(_page()));
      await _open(tester);
      await tester.pump(ms(400));
      keyboard(tester, 280);
      await tester.pump();
      expect(_paper(tester).bottom, 520);
      expect(_paper(tester).top, greaterThanOrEqualTo(0));
    });
  });

  // As wide as a phone the sheet stands where the bar is. On a wide screen the
  // bar goes on beside it.
  for (final (platform, width) in [(android, 360.0), (iPhone, 360.0), (android, 834.0)]) {
    testWidgets('it lies over the tab bar, ${platform.name}, $width wide',
        (tester) async {
      screen(tester, width, height: 800, bottom: 34);
      final repository = FakeRepository([for (var i = 0; i < 4; i += 1) chat(i)]);
      addTearDown(repository.dispose);
      await tester.pumpWidget(app(
        SakinaShell(scope: scope(repository)),
        platform: platform,
      ));
      await tester.pumpAndSettle();
      final profile = tester.getRect(find.ancestor(
        of: find.text('Профиль'),
        matching: find.byType(InkWell),
      ));

      unawaited(showSakinaSheet<void>(
        tester.element(find.byType(SakinaTabBar)),
        builder: (_) => const SizedBox(key: _content, height: 90, width: 9),
      ));
      await tester.pump();
      await tester.pump();
      await tester.pump(ms(400));
      expect(_darks(tester).single.$2, Rect.fromLTWH(0, 0, width, 800));

      final paper = _paper(tester);
      await tester.tapAt(profile.center);
      await tester.pumpAndSettle();
      expect(tester.widget<SakinaTabBar>(find.byType(SakinaTabBar)).current, 0);

      final beside = Offset(profile.right - 20, profile.center.dy);
      if (width == 834) {
        expect(paper.contains(beside), isFalse);
        await tester.tapAt(beside);
        await tester.pumpAndSettle();
        expect(find.byKey(_content), findsNothing);
        expect(tester.widget<SakinaTabBar>(find.byType(SakinaTabBar)).current, 0);
        await tester.tapAt(beside);
        await tester.pump();
        expect(tester.widget<SakinaTabBar>(find.byType(SakinaTabBar)).current, 1);
        await tester.pumpAndSettle();
      }
    });
  }
}
