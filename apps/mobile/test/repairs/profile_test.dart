import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/photo_store.dart';
import 'package:sakina/src/ui/sections/profile/profile_section.dart';
import 'package:sakina/src/ui/sections/section.dart';

import 'support.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i += 1) {
    await tester.pump(const Duration(milliseconds: 500));
  }
}

/// The Profile section as the app builds it.
Widget profile(
  FakeRepository repository,
  VoidCallback onSignOut, {
  String? email = 'nigora@example.tj',
}) =>
    Builder(
      builder: (context) => const ProfileSection().build(
        context,
        SectionScope(
          repository: repository,
          media: FakeMedia(),
          selfName: 'Нозанин',
          selfEmail: email,
          language: 'ru',
          onLanguageChanged: (_) async {},
          themeId: null,
          onThemeChanged: (_) async {},
          onSignOut: onSignOut,
          photos: PhotoStore(silentApi()),
          onTextSizeChanged: (_) async {},
        ),
      ),
    );

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  group('12 signing out asks', () {
    testWidgets('and cancel stays signed in', (tester) async {
      var out = 0;
      phone(tester, const Size(400, 800));
      await tester.pumpWidget(frame(profile(FakeRepository(), () => out += 1)));
      await settle(tester);

      await tester.tap(find.text(ru.t('you.sign_out')));
      await settle(tester);
      expect(out, 0);
      expect(find.text(ru.t('you.out.title')), findsOneWidget);
      expect(find.text(ru.t('you.out.body_none')), findsOneWidget);
      expect(find.text(ru.t('you.out.back', {'email': 'nigora@example.tj'})),
          findsOneWidget);

      await tester.tap(find.text(ru.t('kit.cancel')));
      await settle(tester);
      expect(out, 0);

      await tester.tap(find.text(ru.t('you.sign_out')));
      await settle(tester);
      await tester.tap(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(ru.t('you.out.do'))));
      await settle(tester);
      expect(out, 1);
    });

    testWidgets(
        'and says how many messages still wait, to whom, and what becomes of them',
        (tester) async {
      var out = 0;
      phone(tester, const Size(400, 800));
      await tester.pumpWidget(
          frame(profile(
              FakeRepository()
                ..unsent = 3
                ..unsentIn = [
                  chat(title: null, kind: 'direct', members: [me, nozanin]),
                  chat(id: 'c2', title: 'Оила'),
                ],
              () => out += 1)));
      await settle(tester);

      await tester.tap(find.text(ru.t('you.sign_out')));
      await settle(tester);
      expect(find.text(ru.t('you.out.unsent_title', {'n': 3})), findsOneWidget);
      expect(
        find.text(ru.t('you.out.unsent_body',
            {'chat': '${nozanin.displayName}, Оила'})),
        findsOneWidget,
      );
      expect(find.text(ru.t('you.out.back', {'email': 'nigora@example.tj'})),
          findsOneWidget);
      expect(out, 0);

      await tester.tap(find.text(ru.t('you.out.anyway')));
      await settle(tester);
      expect(out, 1);
    });
  });

  testWidgets('the sheets of language and theme open over everything',
      (tester) async {
    phone(tester, const Size(400, 800));
    await tester.pumpWidget(frame(profile(FakeRepository(), () {})));
    await settle(tester);

    for (final row in ['you.language', 'you.theme']) {
      await tester.tap(find.text(ru.t(row)));
      await settle(tester);
      expect(find.byType(RadioListTile<String?>), findsWidgets, reason: row);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);
      expect(find.byType(RadioListTile<String?>), findsNothing, reason: row);
    }
  });
}
