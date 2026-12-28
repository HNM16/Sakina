import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/app_version.dart';
import 'package:sakina/src/demo/demo_server.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/empty_state.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/profile/settings/about_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/blocked_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/devices_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/privacy_page.dart';
import 'package:sakina/src/l10n.dart';

import '../bench.dart';
import 'support.dart';

final _end = words('ru', 'you.device.end');

/// The titles of the rows, from the top.
List<String> _rows(WidgetTester tester) =>
    [for (final row in tester.widgetList<SakinaRow>(find.byType(SakinaRow))) row.title];

void main() {
  testWidgets('privacy has the blocked people and their number, and nothing else',
      (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    await bench.show(PrivacyPage(scope: bench.scope));
    expect(_rows(tester), [words('ru', 'you.blocked')]);
    expect(find.text(words('ru', 'you.none')), findsOneWidget);
    for (final unsaid in ['you.privacy.clock', 'you.privacy.clock_sub']) {
      expect(find.text(words('ru', unsaid)), findsNothing);
    }
    await bench.done(bench.scope.repository.people.block(demoPerson('umed').id));
    await bench.wait(const Duration(milliseconds: 500));
    expect(find.text('1'), findsOneWidget);
    await press(bench, words('ru', 'you.blocked'));
    expect(find.byType(BlockedPage), findsOneWidget);
    expect(find.text(demoPerson('umed').name), findsOneWidget);
    await bench.close();
  });

  testWidgets('a blocked person is a name, and is let back in on their own page', (tester) async {
    final bench = await Bench.open(tester, size: const Size(320, 640));
    final people = bench.scope.repository.people;
    final umed = demoPerson('umed');
    await bench.done(people.block(umed.id));
    await bench.show(BlockedPage(scope: bench.scope));

    final row = tester.widget<SakinaRow>(find.byType(SakinaRow));
    final username = people.blocked!.single.username;
    expect(row.sub, username == null ? null : '@$username');
    expect(row.trailing, isNull);
    expect(find.text(words('ru', 'people.person.unblock')), findsNothing);
    expect(tester.getSize(find.byType(SakinaRow)).height, 64);
    expect(find.text(words('ru', 'you.blocked.foot')), findsOneWidget);

    await press(bench, umed.name);
    await bench.wait(const Duration(seconds: 1));
    await press(bench, words('ru', 'people.person.unblock'));
    await bench.wait(const Duration(seconds: 1));
    expect(people.isBlocked(umed.id), isFalse);
    await bench.wait(const Duration(seconds: 8));
    await bench.close();
  });

  testWidgets('nobody blocked, said in words', (tester) async {
    final bench = await Bench.open(tester, language: 'tg', size: const Size(320, 640), text: 1.5);
    await bench.show(BlockedPage(scope: bench.scope));
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(words('tg', 'you.blocked.empty_body')), findsOneWidget);
    await bench.close();
  });

  testWidgets('this phone is first, and a young sign-in changes nothing', (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    await bench.show(DevicesPage(scope: bench.scope));
    final account = bench.scope.repository.account;
    expect(_rows(tester), ['Redmi A3', 'Samsung A15', 'Samsung A05', words('ru', 'you.devices.others')]);
    final about = find.text('${words('ru', 'you.devices.this')}, Android');
    expect(about, findsOneWidget);
    expect(tester.widget<Text>(about).style!.color,
        SakinaPalette.of(tester.element(about)).ink2);
    expect(find.text(words('ru', 'you.devices.foot')), findsNothing);
    expect(find.text(words('ru', 'you.devices.others_foot')), findsOneWidget);

    await press(bench, 'Samsung A15');
    expect(find.text(words('ru', 'you.device.lost')), findsOneWidget);
    await press(bench, _end);
    await bench.wait(const Duration(seconds: 1));
    expect(find.text(words('ru', 'app.problem_code_required')), findsOneWidget);
    expect(account.devices, hasLength(3));
    await bench.close();
  });

  testWidgets('signing one out, and then the rest', (tester) async {
    var ahead = Duration.zero;
    final bench = await Bench.open(
      tester,
      size: const Size(360, 780),
      server: DemoServer(now: () => DateTime.now().add(ahead)),
    );
    // A day later the server asks for no code.
    ahead = const Duration(days: 2);
    await bench.show(DevicesPage(scope: bench.scope));
    final account = bench.scope.repository.account;

    await press(bench, 'Samsung A15');
    await press(bench, _end);
    await bench.wait(const Duration(seconds: 1));
    expect(account.devices, hasLength(2));
    expect(find.text(_end), findsNothing);
    expect(find.text(words('ru', 'you.device.done', {'name': 'Samsung A15'})), findsOneWidget);
    expect(_rows(tester), ['Redmi A3', 'Samsung A05', words('ru', 'you.devices.others')]);

    await press(bench, words('ru', 'you.devices.others'));
    expect(find.text(words('ru', 'you.device.all')), findsOneWidget);
    expect(find.text('Samsung A05'), findsWidgets);
    await press(bench, words('ru', 'you.device.end_all'));
    await bench.wait(const Duration(seconds: 1));
    expect(account.devices, hasLength(1));
    expect(_rows(tester), ['Redmi A3']);
    expect(find.text(words('ru', 'you.devices.only')), findsOneWidget);
    expect(find.text(words('ru', 'you.devices.others_foot')), findsNothing);
    await bench.wait(const Duration(seconds: 8));
    await bench.close();
  });

  testWidgets('without a connection nobody can be signed out', (tester) async {
    final bench = await Bench.open(tester, size: const Size(360, 780));
    await bench.show(DevicesPage(scope: bench.scope));
    await bench.offline(true);
    await press(bench, 'Samsung A15');
    expect(find.text(words('ru', 'you.device.offline')), findsOneWidget);
    final button = tester.widget<SakinaButton>(
      find.ancestor(of: find.text(_end), matching: find.byType(SakinaButton)),
    );
    expect(button.onPressed, isNull);
    await bench.offline(false);
    await bench.wait(const Duration(seconds: 2));
    expect(find.text(words('ru', 'you.device.lost')), findsOneWidget);
    await bench.close();
  });

  testWidgets('a phone without a name is called by its kind', (tester) async {
    expect(kindWords(const L10n(Locale('ru')), 'android'), 'Android');
    expect(kindWords(const L10n(Locale('ru')), 'ios'), 'iPhone');
    expect(kindWords(const L10n(Locale('tg')), 'web'), words('tg', 'you.device.web'));
  });

  testWidgets('about says the version the app has, and what is not written', (tester) async {
    final version = RegExp(r'^version: ([0-9.]+)', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())![1];
    expect(appVersion, version);
    final bench = await Bench.open(tester, language: 'tg', size: const Size(320, 640), text: 1.5);
    await bench.show(AboutPage(scope: bench.scope));
    expect(find.text(words('tg', 'you.about.version', {'v': appVersion})), findsOneWidget);
    for (final key in ['who', 'who_a', 'where', 'where_a', 'read', 'read_a', 'rules', 'rules_a']) {
      await tester.scrollUntilVisible(find.text(words('tg', 'you.about.$key')), 200);
      expect(find.text(words('tg', 'you.about.$key')), findsOneWidget);
    }
    await bench.close();
  });
}
