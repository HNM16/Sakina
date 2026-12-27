import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/text_size.dart';
import 'package:sakina/src/theme.dart';

export '../fonts.dart';

/// A screen of [size], as the app wraps it: its theme, and [SakinaTextSize].
Widget app(
  Widget home, {
  Brightness brightness = Brightness.dark,
  TargetPlatform platform = TargetPlatform.android,
  double? textSize,
  Size size = const Size(375, 812),
  double phoneText = 1,
  bool highContrast = false,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: brightness == Brightness.dark
        ? SakinaTheme.night(platform: platform)
        : SakinaTheme.day(platform: platform),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        size: size,
        textScaler: TextScaler.linear(phoneText),
        highContrast: highContrast,
      ),
      child: SakinaTextSize(choice: textSize, child: child!),
    ),
    home: home,
  );
}

void screen(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}
