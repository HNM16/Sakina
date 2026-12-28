import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/profile/you/appearance_page.dart';

import 'support.dart';

/// The size of the app's own words: those of the title of the page.
double _app(WidgetTester tester) => MediaQuery.textScalerOf(
        tester.element(find.byType(AppearancePage)))
    .scale(16);

/// The size of the words in the sample messages.
double _sample(WidgetTester tester) => MediaQuery.textScalerOf(
        tester.element(find.byType(SakinaBubble).first))
    .scale(16);

int _stands(WidgetTester tester) =>
    tester.widget<Slider>(find.byType(Slider)).value.round();

Future<Bench> _open(
  WidgetTester tester, {
  String language = 'ru',
  Size size = const Size(375, 780),
  double text = 1,
  TargetPlatform platform = TargetPlatform.android,
}) async {
  final bench = await Bench.open(tester,
      language: language, size: size, text: text, platform: platform);
  await bench.show(AppearancePage(scope: bench.scope));
  return bench;
}

/// How often each kind of widget is built while [body] runs.
Future<Map<Type, int>> _builds(Future<void> Function() body) async {
  final built = <Type, int>{};
  debugOnRebuildDirtyWidget = (element, _) {
    final kind = element.widget.runtimeType;
    built[kind] = (built[kind] ?? 0) + 1;
  };
  try {
    await body();
  } finally {
    debugOnRebuildDirtyWidget = null;
  }
  return built;
}

void main() {
  testWidgets('while the slider moves only the samples change',
      (tester) async {
    final bench = await _open(tester);
    expect(_stands(tester), 1);
    final track = tester.getRect(find.byType(Slider));
    final finger = await tester.startGesture(track.centerLeft + const Offset(24, 0));
    await tester.pump(const Duration(milliseconds: 500));

    await finger.moveBy(const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 100));
    final built = await _builds(() async {
      await finger.moveTo(track.center);
      await tester.pump(const Duration(milliseconds: 200));
    });
    expect(_stands(tester), 3);
    expect(_sample(tester), 20);
    expect(built[SakinaBubble] ?? 0, greaterThan(0));
    // The page, its choices and the app stay as they are.
    for (final kind in [
      AppearancePage,
      SakinaPage,
      SakinaGroup,
      SakinaRadioRow<String>,
    ]) {
      expect(built[kind] ?? 0, 0, reason: '$kind');
    }
    expect(_app(tester), 16);

    // The finger is lifted: the app takes the size.
    await finger.up();
    await bench.wait(const Duration(seconds: 1));
    expect(_app(tester), 20);
    expect(_sample(tester), 20);
    expect(bench.scope.textSize, 1.25);
    await bench.close();
  });

  testWidgets('the slider also goes by its buttons and by a keyboard',
      (tester) async {
    final bench = await _open(tester);
    final smaller = find.bySemanticsLabel(ru.t('you.size.smaller'));
    final larger = find.bySemanticsLabel(ru.t('you.size.larger'));

    await tester.tap(larger);
    await bench.wait(const Duration(seconds: 1));
    expect(_stands(tester), 2);
    expect(_app(tester), 18);
    await tester.tap(smaller);
    await bench.wait(const Duration(seconds: 1));
    expect(_stands(tester), 1);
    // At the end it goes no further.
    await tester.tap(smaller);
    await bench.wait(const Duration(seconds: 1));
    expect(_stands(tester), 1);

    bool onTheSlider() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<Slider>() !=
        null;
    for (var i = 0; i < 12 && !onTheSlider(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await bench.wait(const Duration(milliseconds: 100));
    }
    expect(onTheSlider(), isTrue, reason: 'the keyboard reaches the slider');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await bench.wait(const Duration(seconds: 1));
    expect(_stands(tester), 2);
    expect(_app(tester), 18);
    await bench.close();
  });

  testWidgets('a screen reader hears which of five it stands at',
      (tester) async {
    final meaning = tester.ensureSemantics();
    final bench = await _open(tester);
    expect(
      tester.getSemantics(find.byType(Slider)),
      matchesSemantics(
        label: ru.t('you.size'),
        value: ru.t('you.size.step', {'n': 1}),
        increasedValue: ru.t('you.size.step', {'n': 2}),
        isSlider: true,
        hasEnabledState: true,
        isEnabled: true,
        isFocusable: true,
        hasIncreaseAction: true,
        hasDecreaseAction: true,
        hasFocusAction: true,
      ),
    );
    meaning.dispose();
    await bench.close();
  });

  testWidgets('it starts where the phone\'s own text size is', (tester) async {
    final bench = await _open(tester, text: 1.3);
    expect(_stands(tester), 3);
    // Nothing was chosen, so the phone still decides.
    expect(bench.scope.textSize, isNull);
    expect(_app(tester), closeTo(16 * 1.3, 0.01));
    await bench.close();
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('all five steps hold at 320 in Tajik, ${platform.name}',
        (tester) async {
      final bench = await _open(tester,
          language: 'tg', size: const Size(320, 640), platform: platform);
      final larger = find.bySemanticsLabel(words('tg').t('you.size.larger'));
      for (var step = 2; step <= 5; step++) {
        await tester.tap(larger);
        await bench.wait(const Duration(seconds: 1));
        expect(_stands(tester), step);
        expect(_app(tester), 16 + 2.0 * (step - 1));
        expect(tester.takeException(), isNull);
      }
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -600));
      await bench.wait(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      await bench.close();
    });
  }

  testWidgets('day, night, or as the phone is', (tester) async {
    final bench = await _open(tester);
    Brightness seen() =>
        Theme.of(tester.element(find.byType(AppearancePage))).brightness;
    SakinaRadioRow<String> row(String key) => tester.widget(find.ancestor(
        of: find.text(ru.t(key)),
        matching: find.byType(SakinaRadioRow<String>)));

    expect(row('you.theme.phone').group, 'phone');
    await tester.tap(find.text(ru.t('you.theme.night')));
    await bench.wait(const Duration(seconds: 1));
    expect(seen(), Brightness.dark);
    expect(bench.scope.themeId, 'night');
    expect(row('you.theme.night').group, 'night');

    await tester.tap(find.text(ru.t('you.theme.day')));
    await bench.wait(const Duration(seconds: 1));
    expect(seen(), Brightness.light);
    expect(bench.scope.themeId, 'day');

    await tester.tap(find.text(ru.t('you.theme.phone')));
    await bench.wait(const Duration(seconds: 1));
    expect(bench.scope.themeId, isNull);
    await bench.close();
  });
}
