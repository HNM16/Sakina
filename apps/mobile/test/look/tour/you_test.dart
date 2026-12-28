// The profile, one's own name, @name, code, look and language, reading codes,
// and signing out, in every state.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/sections/profile/scan/scan_page.dart';
import 'package:sakina/src/ui/sections/profile/you/appearance_page.dart';
import 'package:sakina/src/ui/sections/profile/you/language_page.dart';
import 'package:sakina/src/ui/sections/profile/you/my_code_page.dart';
import 'package:sakina/src/ui/sections/profile/you/profile_page.dart';
import 'package:sakina/src/ui/sections/profile/you/sign_out_dialog.dart';
import 'package:sakina/src/ui/sections/profile/you/username_page.dart';
import 'package:sakina/src/ui/shell.dart';

import '../../you/support.dart';
import 'phones.dart';

/// Back, as the phone does it.
Future<void> _back(Bench bench) async {
  await bench.tester.binding.handlePopRoute();
  await bench.wait(const Duration(seconds: 1));
}

void main() {
  for (final phone in phones) {
    final l10n = words(phone.language);

    testWidgets('the profile on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone, alerts: AlertsOn());
      Future<void> shot(String state) => look(bench, phone, state);
      await openProfile(bench);
      await bench.wait(const Duration(seconds: 2));
      await shot('profile.default');
      final list = tester
          .state<ScrollableState>(find
              .descendant(of: find.byType(ProfilePage), matching: find.byType(Scrollable))
              .first)
          .position;
      list.jumpTo(list.maxScrollExtent);
      await bench.wait(const Duration(milliseconds: 500));
      await shot('profile.default-foot');
      final question = tester.element(find.byType(SakinaShell));
      askToSignOut(question, scopeLike(bench.scope, onSignOut: () async {})).ignore();
      await bench.wait(const Duration(seconds: 1));
      await shot('sign-out.default');
      await _back(bench);
      list.jumpTo(0);
      await bench.offline(true);
      await bench.wait(const Duration(seconds: 5));
      await shot('profile.offline');
      await bench.offline(false);

      await bench.done(bench.scope.repository.account.change(username: ''));
      await bench.wait(const Duration(seconds: 1));
      await shot('profile.no-handle');

      await bench.offline(true);
      final repository = bench.scope.repository;
      for (final chat in repository.chats.take(2)) {
        await bench.done(
          repository.sendPayload(chat.id, {'type': 'text', 'text': 'Салом'}),
        );
      }
      askToSignOut(question, scopeLike(bench.scope, onSignOut: () async {})).ignore();
      await bench.wait(const Duration(seconds: 1));
      await shot('sign-out.unsent');
      await _back(bench);
      await bench.close();
    });

    testWidgets('the profile of somebody new on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone, newcomer: true);
      await openProfile(bench);
      await look(bench, phone, 'profile.unnamed');
      await bench.close();
    });

    testWidgets('one\'s own name on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      Future<void> shot(String state) => look(bench, phone, state);
      await bench.done(bench.scope.repository.account.loadMe());
      await openProfile(bench);
      await tester.tap(find.bySemanticsLabel(l10n.t('you.profile.edit')));
      await bench.wait(const Duration(seconds: 1));
      await shot('edit.default');
      final file = (await bench.photo('lola')).file.path;
      pickerGives(() => file);
      final pick = find.text(l10n.t('you.edit.pick'));
      await tester.ensureVisible(pick);
      await tester.tap(pick);
      await bench.wait(const Duration(seconds: 1));
      await shot('edit.photo-from');
      await tester.tap(find.text(l10n.t('from_gallery')));
      await bench.wait(const Duration(seconds: 1));
      await shot('edit.photo-chosen');
      await tester.enterText(field(label: l10n.t('you.edit.name')), '');
      final save = find.text(l10n.t('you.save'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await bench.wait(const Duration(seconds: 1));
      await shot('edit.no-name');
      await tester.enterText(field(label: l10n.t('you.edit.name')), 'Некруз Р.');
      await bench.offline(true);
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await shot('edit.saving');
      await bench.wait(const Duration(seconds: 5));
      await shot('edit.failed');
      await bench.offline(false);
      await _back(bench);
      await shot('profile.not-saved');
      await bench.wait(const Duration(seconds: 15));

      await bench.show(UsernamePage(scope: bench.scope));
      await shot('username.default');
      final name = field(prefix: '@');
      for (final (state, typed) in [
        ('short', 'ne'),
        ('taken', 'zarina_rah'),
        ('free', 'nekruz_nonvoy'),
      ]) {
        await tester.enterText(name, typed);
        await bench.wait(const Duration(seconds: 2));
        await shot('username.$state');
      }
      await tester.enterText(name, 'nekruz_non');
      await bench.wait(const Duration(milliseconds: 200));
      await bench.picture('${phone.name}/username.checking');
      await bench.offline(true);
      await bench.wait(const Duration(seconds: 2));
      await shot('username.offline');
      await bench.close();
    });

    testWidgets('look, language and code on ${phone.name}', (tester) async {
      FakeCamera();
      final bench = await openOn(tester, phone);
      Future<void> shot(String state) => look(bench, phone, state);
      await bench.show(LanguagePage(scope: bench.scope));
      await shot('my-language.default');
      await bench.show(MyCodePage(scope: bench.scope));
      await bench.wait(const Duration(seconds: 1));
      await shot('my-code.default');
      await bench.show(AppearancePage(scope: bench.scope));
      await shot('appearance.default');
      final slider = tester.widget<Slider>(find.byType(Slider));
      slider.onChanged!(slider.max);
      slider.onChangeEnd!(slider.max);
      await bench.wait(const Duration(seconds: 1));
      await shot('appearance.largest');
      slider.onChanged!(slider.min);
      slider.onChangeEnd!(slider.min);
      await bench.wait(const Duration(seconds: 1));
      await shot('appearance.smallest');
      await bench.close();
    });

    testWidgets('reading a code on ${phone.name}', (tester) async {
      final camera = FakeCamera();
      final bench = await openOn(tester, phone);
      Future<void> shot(String state) => look(bench, phone, state);
      Future<void> see(String code) async {
        await bench.show(ScanPage(scope: bench.scope));
        await camera.see(code);
        await bench.wait(const Duration(seconds: 3));
      }

      await bench.show(ScanPage(scope: bench.scope));
      await shot('scan.default');
      await see('https://example.com/menu');
      await shot('scan.other');
      await see('sakina:nobody_here');
      await shot('scan.nobody');
      await see('sakina:nekruz_r');
      await shot('scan.own');
      await bench.offline(true);
      await see('sakina:umed_k');
      await shot('scan.offline');
      await bench.offline(false);
      camera
        ..access = 'no'
        ..grants = false;
      await bench.show(ScanPage(scope: bench.scope));
      await shot('scan.denied');
      await bench.close();
    });
  }
}
