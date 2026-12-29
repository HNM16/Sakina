import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/ui/sections/profile/settings/alerts_page.dart';
import 'package:sakina/src/ui/sections/profile/you/edit_me_page.dart';
import 'package:sakina/src/ui/sections/profile/you/my_code_page.dart';
import 'package:sakina/src/ui/sections/profile/you/profile_page.dart';
import 'package:sakina/src/ui/sections/profile/you/username_page.dart';

import 'support.dart';

/// Every word on the profile, to be searched for what must not be there.
String _onThePage(WidgetTester tester) => tester
    .widgetList<RichText>(find.descendant(
        of: find.byType(ProfilePage), matching: find.byType(RichText)))
    .map((text) => text.text.toPlainText())
    .join('\n');

void main() {
  testWidgets('says who one is, and never by an id', (tester) async {
    final bench = await Bench.open(tester);
    await openProfile(bench);

    expect(find.text('Некруз Раҳимов'), findsOneWidget);
    expect(find.text('@nekruz_r'), findsOneWidget);
    expect(_onThePage(tester),
        isNot(contains(bench.scope.repository.selfId)));
    expect(_onThePage(tester), isNot(contains(RegExp(r'[0-9a-f]{8}-'))));

    // The values the phone holds, and no row about what it cannot do.
    expect(find.text(ru.t('you.data')), findsOneWidget);
    expect(find.text(ru.size(bench.scope.use.total)), findsWidgets);
    final devices = bench.scope.repository.account.devices!.length;
    expect(find.text('$devices'), findsOneWidget);
    expect(find.text('Русский'), findsOneWidget);
    expect(find.text(ru.t('you.notifications')), findsNothing);

    await tester.tap(find.text('Некруз Раҳимов'));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(EditMePage), findsOneWidget);
    await bench.close();
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('begins with the person and not with its own name, ${platform.name}',
        (tester) async {
      final bench = await Bench.open(tester,
          platform: platform, size: const Size(375, 667));
      await openProfile(bench);
      // That it is the profile is said by the tab, and to a screen reader.
      final itsOwn = find.descendant(
          of: find.byType(ProfilePage), matching: find.text(ru.t('kit.tab.profile')));
      expect(find.text(ru.t('kit.tab.profile')), findsWidgets);
      expect(itsOwn, findsNothing);
      final top = platform == TargetPlatform.iOS ? 44 + 9 : 56;
      expect(tester.getTopLeft(find.text('Некруз Раҳимов')).dy, lessThan(top + 56));

      // All of it can be reached, to the last row.
      final last = find.text(ru.t('you.sign_out'));
      await tester.scrollUntilVisible(last, 200,
          scrollable: find
              .descendant(
                  of: find.byType(ProfilePage), matching: find.byType(Scrollable))
              .first);
      await bench.wait(const Duration(seconds: 1));
      expect(last.hitTestable(), findsOneWidget);
      expect(itsOwn, findsNothing);
      await bench.close();
    });
  }

  testWidgets('the icons in the header open the code and the editor',
      (tester) async {
    final bench = await Bench.open(tester);
    await openProfile(bench);

    await tester.tap(find.bySemanticsLabel(ru.t('you.profile.qr')));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(MyCodePage), findsOneWidget);
    await back(bench);

    await tester.tap(find.bySemanticsLabel(ru.t('you.profile.edit')));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(EditMePage), findsOneWidget);
    await bench.close();
  });

  testWidgets('the notifications row is there where alerts can work',
      (tester) async {
    for (final (state, value) in [
      (AlertsState.on, 'you.on'),
      (AlertsState.off, 'you.off'),
      (AlertsState.denied, 'you.off'),
    ]) {
      final bench = await Bench.open(tester, alerts: AlertsOn(state));
      await openProfile(bench);
      expect(find.text(ru.t('you.notifications')), findsOneWidget);
      expect(find.text(ru.t(value)), findsOneWidget, reason: '$state');
      await tester.tap(find.text(ru.t('you.notifications')));
      await bench.wait(const Duration(seconds: 1));
      expect(find.byType(AlertsPage), findsOneWidget);
      await bench.close();
    }
  });

  testWidgets('a month with a limit is said against it', (tester) async {
    final bench = await Bench.open(tester);
    await openProfile(bench);
    await bench.done(bench.scope.settings.setMonthLimit(500 * 1024 * 1024));
    await bench.wait(const Duration(milliseconds: 300));
    final used = (bench.scope.use.total / (1024 * 1024)).round();
    expect(find.text(ru.t('you.used_of', {'used': used, 'limit': 500})),
        findsOneWidget);
    await bench.close();
  });

  testWidgets('somebody new is asked for a name and an @name', (tester) async {
    final bench = await Bench.open(tester, newcomer: true);
    await openProfile(bench);

    expect(find.text(ru.t('you.profile.unnamed')), findsOneWidget);
    expect(find.text(ru.t('you.profile.unnamed_sub')), findsOneWidget);

    await tester.tap(find.text(ru.t('you.profile.no_handle')));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(UsernamePage), findsOneWidget);
    await back(bench);

    await tester.tap(find.text(ru.t('you.profile.add_name')));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(EditMePage), findsOneWidget);
    await bench.close();
  });

  testWidgets('a name without an @name asks for one', (tester) async {
    final bench = await Bench.open(tester);
    await bench.done(bench.scope.repository.account.change(username: ''));
    await openProfile(bench);
    expect(find.text('Некруз Раҳимов'), findsOneWidget);
    expect(find.text(ru.t('you.profile.no_handle')), findsOneWidget);
    expect(find.text(ru.t('you.profile.add_name')), findsNothing);
    await bench.close();
  });

  testWidgets('without a network it says so and keeps what it knows',
      (tester) async {
    final bench = await Bench.open(tester);
    await openProfile(bench);
    await bench.offline(true);
    await bench.wait(const Duration(seconds: 8));

    // The chats beside it say so as well.
    expect(
      find.descendant(
        of: find.byType(ProfilePage),
        matching: find.textContaining(ru.t('kit.offline_since', {'time': ''}).trim()),
      ),
      findsOneWidget,
    );
    expect(find.text('Некруз Раҳимов'), findsOneWidget);
    expect(find.text('@nekruz_r'), findsOneWidget);
    await tester.tap(find.text(ru.t('you.privacy')));
    await bench.wait(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await bench.close();
  });
}
