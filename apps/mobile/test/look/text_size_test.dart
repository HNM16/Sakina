import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/layout.dart';
import 'package:sakina/src/text_size.dart';

import 'support.dart';

/// What a screen under the app's wrapper is told.
class _Told {
  late double scale;
  late bool large;
  late double header;
  late double rowMargin;
  late double capped;
}

Future<_Told> _ask(
  WidgetTester tester, {
  double phone = 1,
  double? choice,
  Size size = const Size(375, 812),
  TargetPlatform platform = TargetPlatform.android,
}) async {
  screen(tester, size);
  final told = _Told();
  await tester.pumpWidget(app(
    Builder(builder: (context) {
      told
        ..scale = MediaQuery.textScalerOf(context).scale(100) / 100
        ..large = SakinaTextSize.isLarge(context)
        ..header = Theme.of(context).appBarTheme.toolbarHeight!
        ..rowMargin =
            (Theme.of(context).listTileTheme.contentPadding! as EdgeInsets).left
        ..capped = SakinaTextSize.capped(context, SakinaTextSize.headerCap)
                .scale(100) /
            100;
      return Scaffold(appBar: AppBar(title: const Text('Забон')));
    }),
    phoneText: phone,
    textSize: choice,
    size: size,
    platform: platform,
  ));
  await tester.pumpAndSettle();
  return told;
}

void main() {
  testWidgets('with no choice the phone is followed, from 1.0 to 1.6',
      (tester) async {
    expect((await _ask(tester, phone: .8)).scale, 1);
    expect((await _ask(tester, phone: 1.15)).scale, closeTo(1.15, .001));
    expect((await _ask(tester, phone: 3)).scale, SakinaLayout.maxTextScale);
  });

  testWidgets('a choice takes the place of the phone', (tester) async {
    expect((await _ask(tester, phone: 2, choice: 1.2)).scale, 1.2);
    expect((await _ask(tester, phone: 1, choice: 1.5)).scale, 1.5);
    expect((await _ask(tester, choice: 9)).scale, 1.5);
    expect((await _ask(tester, choice: .5)).scale, 1);
  });

  testWidgets('large from 1.3, and a header stops at 1.25', (tester) async {
    expect((await _ask(tester, choice: 1.2)).large, isFalse);
    final told = await _ask(tester, choice: 1.3);
    expect(told.large, isTrue);
    expect(told.capped, 1.25);
  });

  testWidgets('header height and row margins follow the phone', (tester) async {
    Future<(double, double)> of(Size size, TargetPlatform platform) async {
      final told = await _ask(tester, size: size, platform: platform);
      expect(tester.getSize(find.byType(AppBar)).height, told.header);
      return (told.header, told.rowMargin);
    }

    const android = TargetPlatform.android;
    const iphone = TargetPlatform.iOS;
    expect(await of(const Size(375, 812), android), (64, 16));
    expect(await of(const Size(344, 882), android), (64, 16));
    expect(await of(const Size(343, 800), android), (56, 12));
    expect(await of(const Size(800, 400), android), (56, 16));
    expect(await of(const Size(375, 812), iphone), (56, 16));
    expect(await of(const Size(320, 568), iphone), (56, 12));
  });
}
