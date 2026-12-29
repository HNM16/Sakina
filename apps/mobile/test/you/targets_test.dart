// Every control on these pages is high enough for a finger, on a narrow phone in
// Tajik with large letters.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/sections/profile/you/appearance_page.dart';
import 'package:sakina/src/ui/sections/profile/you/edit_me_page.dart';
import 'package:sakina/src/ui/sections/profile/you/language_page.dart';
import 'package:sakina/src/ui/sections/profile/you/my_code_page.dart';
import 'package:sakina/src/ui/sections/profile/you/sign_out_dialog.dart';
import 'package:sakina/src/ui/sections/profile/you/username_page.dart';
import 'package:sakina/src/ui/shell.dart';

import 'support.dart';

void main() {
  Future<void> high(WidgetTester tester) async {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    expect(tester.takeException(), isNull);
  }

  Future<Bench> narrow(WidgetTester tester) => Bench.open(tester,
      language: 'tg', text: 1.5, size: const Size(320, 640));

  testWidgets('on the profile, from its top to its foot, and on the question '
      'about signing out', (tester) async {
    final handle = tester.ensureSemantics();
    final tg = words('tg');
    final bench = await narrow(tester);
    await openProfile(bench);
    await high(tester);

    await tester.scrollUntilVisible(find.text(tg.t('you.sign_out')), 100,
        scrollable: find.byType(Scrollable).last);
    await bench.wait(const Duration(seconds: 1));
    await high(tester);

    final context = tester.element(find.byType(SakinaShell));
    askToSignOut(context, scopeLike(bench.scope, onSignOut: () async {}))
        .ignore();
    await bench.wait(const Duration(seconds: 1));
    await high(tester);
    handle.dispose();
    await bench.close();
  });

  for (final (name, page) in [
    ('name and photo', EditMePage.new),
    ('@name', UsernamePage.new),
    ('the code', MyCodePage.new),
    ('text and theme', AppearancePage.new),
    ('language', LanguagePage.new),
  ]) {
    testWidgets('on $name', (tester) async {
      final handle = tester.ensureSemantics();
      final bench = await narrow(tester);
      await bench.show(page(scope: bench.scope));
      await bench.wait(const Duration(seconds: 1));
      await high(tester);
      handle.dispose();
      await bench.close();
    });
  }
}
