import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/session.dart';
import 'package:sakina/src/token_vault.dart';
import 'package:sakina/src/ui/auth/auth_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  testWidgets('why the last sign-in ended is said once above the title',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final session = await Session.load(vault: MemoryTokenVault());
    const ended = ApiException('unauthorized', '',
        status: 401, details: {'reason': 'expired'});
    phone(tester, const Size(400, 900));
    await tester.pumpWidget(frame(AuthScreen(
      api: apiWith((_) async => answer(const {'resend_after': 60})),
      session: session,
      onSignedIn: () {},
      onLanguageChanged: session.setLanguage,
      ended: ended,
    )));
    await tester.pumpAndSettle();

    final sentence = find.text(ru.problem(ended));
    expect(sentence, findsOneWidget);
    expect(tester.getBottomLeft(sentence).dy,
        lessThan(tester.getTopLeft(find.text(ru.t('arrival.app_name'))).dy));

    await tester.enterText(find.byType(TextField), 'a@example.tj');
    await tester.tap(find.text(ru.t('continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(ru.t('kit.back')));
    await tester.pumpAndSettle();
    expect(sentence, findsNothing);
  });

  testWidgets('one that ended with no reason says that it did, and that the chats are there',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final session = await Session.load(vault: MemoryTokenVault());
    phone(tester, const Size(400, 900));
    await tester.pumpWidget(frame(AuthScreen(
      api: apiWith((_) async => answer(const {'resend_after': 60})),
      session: session,
      onSignedIn: () {},
      onLanguageChanged: session.setLanguage,
      ended: const ApiException('unauthorized', '', status: 401),
    )));
    await tester.pumpAndSettle();
    for (final key in [
      'arrival.ended.title',
      'arrival.ended.unknown',
      'arrival.ended.kept',
    ]) {
      expect(find.text(ru.t(key)), findsOneWidget, reason: key);
    }
  });
}
