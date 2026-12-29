/// What the tests of the pages about people do to a page.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/l10n.dart';

import '../bench.dart';

extension BenchWords on Bench {
  /// The sentence of the app in the language the bench was opened in.
  String words(String key, [Map<String, Object>? vars]) {
    final context = tester.element(find.byType(Scaffold).first);
    return L10n.of(context).t(key, vars ?? const {});
  }
}

/// Writes [text] into the field number [at] of the page on top.
Future<void> type(
  Bench bench,
  String text, {
  int at = 0,
  Duration wait = const Duration(milliseconds: 600),
}) async {
  await bench.tester.enterText(find.byType(EditableText).at(at), text);
  await bench.wait(wait);
}

/// Brings the words into view and presses them.
Future<void> press(Bench bench, String text) async {
  await reach(bench, find.text(text));
  // As the page itself does it: clear of the header and the foot.
  bench.tester.renderObject(find.text(text).last).showOnScreen();
  await bench.wait(const Duration(milliseconds: 200));
  await bench.tester.tap(find.text(text).last);
  await bench.wait(const Duration(seconds: 1));
}

/// Back, as the phone does it.
Future<void> back(Bench bench) async {
  await bench.tester.binding.handlePopRoute();
  await bench.wait(const Duration(seconds: 1));
}

/// Scrolls the page on top until [wanted] is built: down first, then up.
Future<void> reach(Bench bench, Finder wanted) async {
  for (var turns = 0; wanted.evaluate().isEmpty && turns < 60; turns++) {
    await bench.tester.drag(
      find.byType(CustomScrollView).hitTestable().last,
      Offset(0, turns < 20 ? -200 : 200),
      warnIfMissed: false,
    );
    await bench.wait(const Duration(milliseconds: 200));
  }
  expect(wanted, findsWidgets);
}
