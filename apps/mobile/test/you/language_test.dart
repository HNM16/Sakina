import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/profile/you/language_page.dart';

import 'support.dart';

void main() {
  testWidgets('three languages, each in its own, and the app changes at once',
      (tester) async {
    final bench = await Bench.open(tester);
    await openProfile(bench);
    await tester.tap(find.text(ru.t('you.language')));
    await bench.wait(const Duration(seconds: 1));

    final rows = tester
        .widgetList<SakinaRadioRow<String>>(find.byType(SakinaRadioRow<String>))
        .toList();
    expect(rows.map((row) => row.title), ['Русский', 'Тоҷикӣ', 'English']);
    expect(rows.map((row) => row.group).toSet(), {'ru'});

    for (final (name, code) in [('Тоҷикӣ', 'tg'), ('English', 'en'), ('Русский', 'ru')]) {
      await tester.tap(find.text(name));
      await bench.wait(const Duration(seconds: 1));
      // The same page, now in that language.
      expect(find.byType(LanguagePage), findsOneWidget);
      expect(find.text(words(code).t('you.language')), findsOneWidget);
      expect(
        tester
            .widget<SakinaRadioRow<String>>(
                find.byType(SakinaRadioRow<String>).first)
            .group,
        code,
      );
      expect(bench.scope.language, code);
    }
    await bench.close();
  });

  testWidgets('each name is read in its own voice', (tester) async {
    final bench = await Bench.open(tester);
    await bench.show(LanguagePage(scope: bench.scope));
    for (final (name, code) in [('Русский', 'ru'), ('Тоҷикӣ', 'tg'), ('English', 'en')]) {
      final voices = tester
          .widgetList<Semantics>(find.ancestor(
              of: find.text(name), matching: find.byType(Semantics)))
          .map((node) => node.localeForSubtree?.languageCode);
      expect(voices, contains(code), reason: name);
    }
    await bench.close();
  });
}
