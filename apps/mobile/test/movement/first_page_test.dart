// Signing in and signing out: the app comes over the sign-in page as a page,
// and goes the same way back.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/shell.dart';
import 'package:sakina/src/ui/tab_bar.dart';

import 'support.dart';

const _under = ValueKey('sign-in');
const _over = ValueKey('the-app');

class _First extends StatefulWidget {
  const _First({this.signedIn = false, this.onTap});

  final bool signedIn;
  final VoidCallback? onTap;

  @override
  State<_First> createState() => _FirstState();
}

class _FirstState extends State<_First> {
  late bool _in = widget.signedIn;

  void turn(bool value) => setState(() => _in = value);

  Widget _page(Key key, String word) => Scaffold(
        key: key,
        body: Column(
          children: [
            const TextField(),
            TextButton(onPressed: widget.onTap ?? () {}, child: Text(word)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => SakinaFirstPage(
        under: _page(_under, 'sign in'),
        over: _in ? _page(_over, 'chats') : null,
      );
}

void main() {
  setUpAll(loadFonts);

  final under = find.byKey(_under);
  final over = find.byKey(_over);

  _FirstState first(WidgetTester tester) => tester.state(find.byType(_First));
  double x(WidgetTester tester, Finder page) => tester.getTopLeft(page).dx;

  /// Builds, paints, and then moves.
  Future<void> turn(WidgetTester tester, bool value) async {
    first(tester).turn(value);
    await tester.pump();
    await tester.pump();
  }

  testWidgets('only the page that is seen is built', (tester) async {
    screen(tester, 360);
    await tester.pumpWidget(app(const _First()));
    expect(under, findsOneWidget);
    expect(over, findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(const _First(signedIn: true)));
    expect(under, findsNothing);
    expect(over, findsOneWidget);
    expect(x(tester, over), 0, reason: 'who is signed in sees no movement at the start');
    expect(tester.binding.transientCallbackCount, 0);
  });

  for (final platform in [android, iPhone]) {
    testWidgets('$platform: signing in is a page that comes, signing out one that goes',
        (tester) async {
      screen(tester, 360);
      await tester.pumpWidget(app(const _First(), platform: platform));

      await turn(tester, true);
      expect(x(tester, over), 360, reason: 'built before it moves');
      expect(x(tester, under), 0);

      await tester.pump(ms(160));
      final gone = 1 - SakinaMotion.pageCurve.transform(.5);
      expect(x(tester, over), moreOrLessEquals(360 * gone, epsilon: 1));
      expect(x(tester, under), moreOrLessEquals(-120 * (1 - gone), epsilon: 1));

      await tester.pump(ms(170));
      await tester.pump();
      expect(x(tester, over), 0);
      expect(under, findsNothing);

      await turn(tester, false);
      expect(x(tester, over), 0);
      await tester.pump(ms(160));
      expect(x(tester, over), moreOrLessEquals(360 * (1 - gone), epsilon: 1));
      expect(x(tester, under), moreOrLessEquals(-120 * gone, epsilon: 1));

      await tester.pump(ms(170));
      await tester.pump();
      expect(over, findsNothing);
      expect(x(tester, under), 0);
    });
  }

  testWidgets('nothing fades and nothing is laid out again on the way', (tester) async {
    screen(tester, 360);
    await tester.pumpWidget(app(const _First()));
    keyboard(tester, 300);
    await tester.pump();
    await turn(tester, true);

    final whole = tester.getSize(find.byType(SakinaFirstPage));
    for (final left in [200.0, 100.0, 0.0]) {
      keyboard(tester, left);
      await tester.pump(ms(30));
      expect(tester.getRect(find.descendant(of: over, matching: find.byType(Column))).height,
          whole.height,
          reason: 'the keyboard going down moves nothing on the page that comes');
      expect(layersOver(tester, over), isEmpty);
      expect(layersOver(tester, under), isEmpty);
    }
    await tester.pumpAndSettle();
  });

  testWidgets('a tap on the way presses nothing, and the keyboard goes', (tester) async {
    screen(tester, 360);
    var taps = 0;
    await tester.pumpWidget(app(_First(onTap: () => taps += 1)));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);

    await turn(tester, true);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tapAt(const Offset(20, 60));
    await tester.pump(ms(330));
    await tester.pump();
    expect(taps, 0);

    await tester.tap(find.text('chats'));
    expect(taps, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('it can turn round on the way', (tester) async {
    screen(tester, 360);
    await tester.pumpWidget(app(const _First()));
    await turn(tester, true);
    await tester.pump(ms(80));
    final at = x(tester, over);
    await turn(tester, false);
    expect(x(tester, over), moreOrLessEquals(at, epsilon: .01));
    await tester.pumpAndSettle();
    expect(over, findsNothing);
    expect(x(tester, under), 0);
  });

  for (final how in Asked.values) {
    testWidgets('with less movement asked for (${how.name}) it is there at once',
        (tester) async {
      lessMovement(tester, how);
      screen(tester, 360);
      await tester.pumpWidget(app(const _First()));
      first(tester).turn(true);
      await tester.pump();
      expect(x(tester, over), 0);
      expect(under, findsNothing);
      first(tester).turn(false);
      await tester.pump();
      expect(over, findsNothing);
      expect(x(tester, under), 0);
    });
  }

  testWidgets('what the app leaves free on its way out shows the sign-in page alone',
      (tester) async {
    screen(tester, 393, height: 852);
    final repository = FakeRepository([for (var n = 0; n < 12; n += 1) chat(n)]);
    final signedIn = ValueNotifier(true);
    addTearDown(signedIn.dispose);
    await tester.pumpWidget(RepaintBoundary(
      child: app(ValueListenableBuilder<bool>(
        valueListenable: signedIn,
        builder: (context, on, _) => SakinaFirstPage(
          under: ColoredBox(
            key: _under,
            color: SakinaPalette.of(context).paper,
            child: const SizedBox.expand(),
          ),
          over: on ? SakinaShell(scope: scope(repository)) : null,
        ),
      )),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(SakinaTabBar), matching: find.text('Профиль')));
    await tester.pumpAndSettle();

    signedIn.value = false;
    await tester.pump();
    await tester.pump();
    for (var step = 0; step < 3; step += 1) {
      await tester.pump(ms(70));
      final open = x(tester, find.byType(SakinaShell)).floor();
      expect(open, greaterThan(20));

      final picture = tester
          .renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
      final colours = (await tester.runAsync(() async {
        final image = await picture.toImage();
        final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final seen = <int>{};
        for (var y = 0; y < image.height; y += 3) {
          // Short of the word a trial build has in the corner.
          for (var at = 0; at < math.min(open, 320); at += 3) {
            seen.add(bytes!.getUint32((y * image.width + at) * 4));
          }
        }
        image.dispose();
        return seen;
      }))!;
      expect(colours, hasLength(1));
    }
    await tester.pumpAndSettle();
  });
}
