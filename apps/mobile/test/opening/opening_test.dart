// The opening of the app: the mark, how long it moves, and what is behind it.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/auth/language_page.dart';
import 'package:sakina/src/ui/opening.dart';
import 'package:sakina/src/ui/skeletons.dart';
import 'package:sakina/src/ui/tab_bar.dart';

import '../movement/support.dart';
import '../pictures.dart';

/// A phone that is read when the test says so.
class _Phone {
  _Phone(
    this.tester, {
    this.known = true,
    this.theme = 'day',
    this.language = 'ru',
    this.textSize,
    this.first,
  });

  final WidgetTester tester;
  final bool known;
  final String? theme;
  final String language;
  final double? textSize;

  /// The page the app begins with.
  final Widget? first;

  final tries = <Completer<String>>[];
  int built = 0;

  late final start = SakinaStart<String>(() {
    tries.add(Completer());
    return tries.last.future;
  });

  Future<void> open() => tester.pumpWidget(SakinaOpening<String>(
        start: start,
        look: OpeningLook(
          theme: theme,
          language: language,
          textSize: textSize,
          knownPerson: known,
        ),
        builder: (_, got) {
          built += 1;
          return app(
            first ?? Scaffold(body: Center(child: Text(got))),
            day: theme == 'day',
            locale: Locale(language),
          );
        },
      ));

  /// The app is ready, and two frames later the halves set out.
  Future<void> ready() async {
    tries.last.complete('Чаты с людьми');
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  /// The mark comes to rest and its halves go apart: less than half a second.
  Future<void> opened() async {
    var frames = 0;
    while (_over.evaluate().isNotEmpty) {
      await tester.pump(ms(16));
      frames += 1;
      expect(frames, lessThan(30));
    }
  }
}

/// A page whose first frame is empty: it asks the phone something first.
class _LateByAFrame extends StatefulWidget {
  const _LateByAFrame();

  @override
  State<_LateByAFrame> createState() => _LateByAFrameState();
}

class _LateByAFrameState extends State<_LateByAFrame> {
  bool _knows = false;

  @override
  void initState() {
    super.initState();
    scheduleMicrotask(() => setState(() => _knows = true));
  }

  @override
  Widget build(BuildContext context) =>
      _knows ? const Center(child: Text('Чаты с людьми')) : const SizedBox();
}

/// The ground with the mark, over everything.
final _over = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && '${widget.painter.runtimeType}' == '_OpeningPainter',
);

void main() {
  setUpAll(loadFonts);

  testWidgets('the mark is there at once, and moves until the app is', (tester) async {
    screen(tester, 390);
    final phone = _Phone(tester);
    await phone.open();
    expect(_over, findsOneWidget);
    expect(find.byType(MaterialApp), findsNothing);
    await tester.pump(ms(400));
    expect(tester.binding.transientCallbackCount, 1);

    await phone.ready();
    expect(find.text('Чаты с людьми'), findsOneWidget);
    expect(_over, findsOneWidget, reason: 'the page is drawn before it is shown');
    await phone.opened();
    expect(_over, findsNothing);
    expect(phone.built, 1);
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('it moves for three seconds and no longer', (tester) async {
    screen(tester, 390);
    final phone = _Phone(tester);
    await phone.open();
    await tester.pump(ms(2990));
    expect(find.byType(ChatListSkeleton), findsNothing);
    await tester.pump(ms(20));
    await tester.pump();
    await tester.pump();
    await phone.opened();
    expect(_over, findsNothing);
    expect(find.byType(ChatListSkeleton), findsOneWidget);
    expect(find.text('Чаты'), findsNWidgets(2));
    expect(find.text('Загрузка'), findsOneWidget);
    expect(find.byType(SakinaTabBar), findsOneWidget);

    await phone.ready();
    expect(find.byType(ChatListSkeleton), findsNothing);
    expect(find.text('Чаты с людьми'), findsOneWidget);
    expect(_over, findsNothing);
  });

  testWidgets('the page that waited stays until the app has something to show', (tester) async {
    screen(tester, 390);
    final phone = _Phone(tester, first: const _LateByAFrame());
    await phone.open();
    await tester.pump(ms(3000));
    await tester.pump();
    await tester.pump();
    await phone.opened();

    phone.tries.last.complete('');
    var frames = 0;
    while (find.byType(ChatListSkeleton).evaluate().isNotEmpty) {
      await tester.pump(ms(16));
      frames += 1;
      expect(frames, lessThan(6));
    }
    expect(find.text('Чаты с людьми'), findsOneWidget);
  });

  testWidgets('nobody signed in is told of no chats', (tester) async {
    screen(tester, 390);
    final phone = _Phone(tester, known: false);
    await phone.open();
    await tester.pump(ms(3000));
    await tester.pump();
    await tester.pump();
    await phone.opened();
    expect(find.byType(ChatListSkeleton), findsNothing);
    expect(find.text('Загрузка'), findsOneWidget);
    expect(find.byType(SakinaMark), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
    await phone.ready();
    expect(find.text('Чаты с людьми'), findsOneWidget);
  });

  testWidgets('after ten seconds it says so, and a late answer is taken', (tester) async {
    screen(tester, 390);
    final phone = _Phone(tester);
    await phone.open();
    await tester.pump(ms(3000));
    await tester.pump();
    await tester.pump();
    await phone.opened();
    await tester.pump(ms(7000));
    expect(find.text('Сакина не открылась'), findsOneWidget);
    expect(find.byType(ChatListSkeleton), findsNothing);

    // The first try still runs: a second is not begun beside it.
    await tester.tap(find.text('Повторить'));
    await tester.pump();
    expect(phone.tries, hasLength(1));
    expect(_over, findsOneWidget);
    await tester.pump(ms(300));
    await phone.ready();
    await phone.opened();
    expect(find.text('Чаты с людьми'), findsOneWidget);
    expect(_over, findsNothing);
  });

  testWidgets('what failed is tried again', (tester) async {
    screen(tester, 390);
    final phone = _Phone(tester);
    await phone.open();
    await tester.pump(ms(200));
    phone.tries.last.completeError(StateError('no such file'));
    await tester.pump();
    expect(tester.takeException(), isStateError);
    await tester.pump();
    await tester.pump();
    await phone.opened();
    expect(find.text('Сакина не открылась'), findsOneWidget);
    expect(find.byType(SakinaMark), findsOneWidget);

    await tester.tap(find.text('Повторить'));
    await tester.pump();
    expect(phone.tries, hasLength(2));
    await phone.ready();
    await phone.opened();
    expect(find.text('Чаты с людьми'), findsOneWidget);
  });

  testWidgets('the first time it flies to its place', (tester) async {
    screen(tester, 390);
    final phone = _Phone(tester, known: false, first: LanguagePage(onPick: (_) {}));
    await phone.open();
    await tester.pump(ms(300));
    await phone.ready();
    double seen() => tester
        .widget<Opacity>(find.ancestor(
          of: find.byType(SakinaMark),
          matching: find.byType(Opacity),
        ))
        .opacity;
    expect(seen(), 0);
    await tester.pump(SakinaMotion.openingGather);
    await tester.pump();
    await tester.pump(SakinaMotion.openingFlight);
    expect(seen(), 0);
    expect(_over, findsOneWidget);
    await tester.pump(SakinaMotion.openingAfter);
    await tester.pump();
    expect(seen(), 1);
    expect(_over, findsNothing);
  });

  for (final how in Asked.values) {
    testWidgets('with less movement nothing moves (${how.name})', (tester) async {
      screen(tester, 390);
      lessMovement(tester, how);
      final phone = _Phone(tester);
      await phone.open();
      await tester.pump(ms(300));
      expect(tester.binding.transientCallbackCount, 0);
      await phone.ready();
      await tester.pump();
      expect(_over, findsNothing);
      expect(find.text('Чаты с людьми'), findsOneWidget);
    });
  }

  // The words hold on the smallest screen, in every language, as large as they get.
  for (final language in ['ru', 'tg', 'en']) {
    for (final platform in [android, iPhone]) {
      testWidgets('there is room for it: $language, ${platform.name}', (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        screen(tester, 320, height: 568);
        final phone = _Phone(tester, language: language, textSize: 1.5, theme: 'night');
        await phone.open();
        await tester.pump(ms(3000));
        await tester.pump();
        await tester.pump();
        await phone.opened();
        await takePicture(tester, 'opening/small-$language-${platform.name}-waits');
        await tester.pump(ms(7000));
        await takePicture(tester, 'opening/small-$language-${platform.name}-failed');
        await phone.ready();
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }

  // Only for looking at: SAKINA_PICTURES names the folder.
  for (final theme in ['day', 'night']) {
    testWidgets('pictures, $theme', skip: picturesFolder == null, (tester) async {
      screen(tester, 390, height: 844);
      final first = _Phone(tester, theme: theme);
      await first.open();
      var at = 0;
      for (final step in [0, 200, 200, 150, 150, 250]) {
        await tester.pump(ms(step));
        at += step;
        await takePicture(tester, 'opening/$theme-1-pours-$at');
      }
      await first.ready();
      await tester.pump(SakinaMotion.openingGather);
      await tester.pump();
      for (final part in [0, 80, 60, 60, 60]) {
        await tester.pump(ms(part));
        await takePicture(tester, 'opening/$theme-2-parts-${at += part}');
      }
      await tester.pumpWidget(const SizedBox());

      final waits = _Phone(tester, theme: theme);
      await waits.open();
      await tester.pump(ms(3000));
      await tester.pump();
      await tester.pump();
      await waits.opened();
      await takePicture(tester, 'opening/$theme-3-waits');
      await tester.pump(ms(7000));
      await takePicture(tester, 'opening/$theme-4-failed');
      await tester.pumpWidget(const SizedBox());

      final fresh = _Phone(
        tester,
        theme: theme,
        known: false,
        first: LanguagePage(onPick: (_) {}),
      );
      await fresh.open();
      await tester.pump(ms(100));
      await fresh.ready();
      await tester.pump(SakinaMotion.openingGather);
      await tester.pump();
      at = 0;
      for (final part in [0, 150, 120, 100, 150, 160]) {
        await tester.pump(ms(part));
        await takePicture(tester, 'opening/$theme-5-flies-${at += part}');
      }
      await tester.pump();
      await takePicture(tester, 'opening/$theme-6-there');
    });
  }
}
