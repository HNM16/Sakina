import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/theme.dart';

import 'support.dart';

double _width(String text, TextStyle style) => (TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(fontFamily: SakinaTheme.fontFamily),
      ),
      textDirection: TextDirection.ltr,
    )..layout())
        .width;

void main() {
  setUpAll(loadFonts);

  // Times, counts and codes must not move as their digits change.
  testWidgets('figures of the bundled faces have one width', (tester) async {
    for (final style in [SakinaType.num, SakinaType.code]) {
      final wide = _width('000000', style);
      for (final digits in ['111111', '777777', '417141', '908172']) {
        expect(_width(digits, style), closeTo(wide, .01), reason: digits);
      }
    }
  });
}
