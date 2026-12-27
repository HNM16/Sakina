import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show debugPrintLayouts;
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/ui/sheet.dart';

import 'support.dart';

// From frame to frame only the place of a page changes. It is built, laid out
// and painted before it starts, and not again on the way. The strip has the
// same test beside its others.

const _under = ValueKey('under');
const _over = ValueKey('over');

/// What is laid out from here on, until [stop].
class _Layouts {
  _Layouts() {
    debugPrintLayouts = true;
    debugPrint = (message, {wrapWidth}) => seen.add('$message');
  }

  final _print = debugPrint;
  final seen = <String>[];

  void stop() {
    debugPrintLayouts = false;
    debugPrint = _print;
  }
}

void main() {
  for (final platform in [android, iPhone]) {
    group(platform.name, () {
      late Count under;
      late Count over;

      Future<BuildContext> start(
        WidgetTester tester, {
        void Function(BuildContext context)? onTapRow,
      }) async {
        screen(tester, 360);
        under = Count();
        over = Count();
        await tester.pumpWidget(app(
          Counted(
            under,
            child: Scaffold(
              key: _under,
              body: ListView(children: [
                for (var i = 0; i < 20; i += 1)
                  Builder(
                    builder: (context) => ListTile(
                      title: Text('row $i'),
                      onTap: onTapRow == null ? null : () => onTapRow(context),
                    ),
                  ),
              ]),
            ),
          ),
          platform: platform,
        ));
        return tester.element(find.byKey(_under));
      }

      /// Moves for [time] and says what was done besides moving.
      Future<void> watch(
        WidgetTester tester,
        int time, {
        required List<Key> pages,
      }) async {
        under.reset();
        over.reset();
        final layouts = _Layouts();
        try {
          for (var i = 0; i < time; i += 8) {
            await tester.pump(ms(8));
            for (final page in pages) {
              final at = find.byKey(page, skipOffstage: false);
              if (at.evaluate().isEmpty) continue;
              expect(layersOver(tester, at), isEmpty);
            }
          }
        } finally {
          layouts.stop();
        }
        expect(layouts.seen, isEmpty);
        expect('$under', '${Count()}');
        expect('$over', '${Count()}');
      }

      testWidgets('a page opens', (tester) async {
        final context = await start(tester);
        unawaited(Navigator.of(context).push(SakinaPageRoute<void>(
          builder: (_) => Counted(
            over,
            child: Scaffold(key: _over, appBar: AppBar(), body: const TextField()),
          ),
        )));
        await tester.pump();
        await tester.pump();
        expect(over.built, 1);
        expect(over.painted, greaterThan(0));
        await watch(tester, 312, pages: [_under, _over]);
      });

      testWidgets('and goes back, by itself and under a finger', (tester) async {
        final context = await start(tester);
        for (final byFinger in [false, true]) {
          unawaited(Navigator.of(context).push(SakinaPageRoute<void>(
            builder: (_) => Counted(
              over,
              child: Scaffold(key: _over, appBar: AppBar(), body: const Text('page')),
            ),
          )));
          await tester.pumpAndSettle();
          await tester.pump(ms(20));
          if (byFinger) {
            final finger = await tester.startGesture(const Offset(5, 400));
            await finger.moveBy(const Offset(20, 0));
            await tester.pump();
            under.reset();
            over.reset();
            final layouts = _Layouts();
            for (var i = 0; i < 8; i += 1) {
              await finger.moveBy(const Offset(20, 0));
              await tester.pump(ms(8));
              expect(layersOver(tester, find.byKey(_over)), isEmpty);
            }
            layouts.stop();
            expect(layouts.seen, isEmpty);
            expect('$under', '${Count()}');
            expect('$over', '${Count()}');
            await finger.up();
            await tester.pump();
            await watch(tester, 96, pages: [_under, _over]);
          } else {
            await tester.binding.handlePopRoute();
            await tester.pump();
            await watch(tester, 312, pages: [_under, _over]);
          }
          await tester.pumpAndSettle();
          expect(find.byKey(_over), findsNothing);
        }
      });

      testWidgets('nor is it for what a tap leaves behind on it', (tester) async {
        await start(tester, onTapRow: (context) {
          unawaited(Navigator.of(context).push(SakinaPageRoute<void>(
            builder: (_) => Counted(
              over,
              child: Scaffold(key: _over, appBar: AppBar(), body: const Text('page')),
            ),
          )));
        });
        // A finger that rests a little, so that the row shows it.
        final row = await tester.startGesture(tester.getCenter(find.text('row 3')));
        await tester.pump(ms(120));
        await row.up();
        await tester.pump();
        await tester.pump();
        await watch(tester, 312, pages: [_under, _over]);
        await tester.pump(ms(400));

        final back =
            await tester.startGesture(tester.getCenter(find.byType(BackButton)));
        await tester.pump(ms(120));
        await back.up();
        await tester.pump();
        await watch(tester, 312, pages: [_under, _over]);
        await tester.pumpAndSettle();
        expect(find.byKey(_over), findsNothing);
      });

      testWidgets('a sheet comes and goes', (tester) async {
        final context = await start(tester);
        unawaited(showSakinaSheet<void>(
          context,
          builder: (_) => Counted(
            over,
            child: const SizedBox(key: _over, height: 300, child: Text('content')),
          ),
        ));
        await tester.pump();
        await tester.pump();
        expect(over.built, 1);
        // The paper cuts its own corners; the page has nothing over it.
        await watch(tester, 256, pages: [_under]);
        await tester.pump(ms(100));
        await tester.tapAt(const Offset(180, 60));
        await tester.pump();
        await watch(tester, 192, pages: [_under]);
      });
    });
  }
}
