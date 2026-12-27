import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/session.dart';
import 'package:sakina/src/token_vault.dart';
import 'package:sakina/src/ui/auth/auth_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i += 1) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const signedIn = {
  'user': {'id': 'me', 'display_name': 'Ман'},
  'tokens': {'access_token': 'a', 'refresh_token': 'r', 'expires_in': 900},
  'is_new_user': false,
};

/// The bodies of the requests to check a code, in order.
final verified = <Map<String, dynamic>>[];
var codesAsked = 0;

/// A server that wants an invitation at the first try when [invited].
ApiClient server({bool invited = false, int resendAfter = 60}) =>
    apiWith((request) async {
      if (request.url.path.endsWith('/request')) {
        codesAsked += 1;
        return answer({'resend_after': resendAfter, 'expires_in': 600});
      }
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      verified.add(body);
      if (invited && body['invite_code'] == null) {
        return refusal('forbidden', 403, {'invite': 'required'});
      }
      return answer(signedIn);
    });

Future<Session> openSignIn(
  WidgetTester tester,
  ApiClient api, {
  String? language = 'ru',
  String shown = 'ru',
  VoidCallback? onSignedIn,
  Size size = const Size(400, 900),
  double textSize = 1,
}) async {
  SharedPreferences.setMockInitialValues(
      {if (language != null) 'language': language});
  final session = await Session.load(vault: MemoryTokenVault());
  phone(tester, size);
  await tester.pumpWidget(frame(
    AuthScreen(
      api: api,
      session: session,
      onSignedIn: onSignedIn ?? () {},
      onLanguageChanged: session.setLanguage,
    ),
    language: shown,
    textScale: textSize,
  ));
  await settle(tester);
  return session;
}

Future<void> askForCode(WidgetTester tester, [String language = 'ru']) async {
  await tester.enterText(find.byType(TextField), 'nozanin@example.tj');
  await tester.tap(find.text(words(language).t('continue')));
  await settle(tester);
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);
  setUp(() {
    verified.clear();
    codesAsked = 0;
  });

  String field(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  group('18 the way back while signing in', () {
    testWidgets('by the button: code, address, language', (tester) async {
      await openSignIn(tester, server());
      await askForCode(tester);
      expect(find.text(ru.t('code_sent_to')), findsOneWidget);

      await tester.tap(find.byTooltip(ru.t('kit.back')));
      await settle(tester);
      expect(field(tester), 'nozanin@example.tj');

      await tester.tap(find.byTooltip(ru.t('kit.back')));
      await settle(tester);
      expect(find.text('Тоҷикӣ'), findsOneWidget);

      await tester.tap(find.text('Русский'));
      await settle(tester);
      expect(field(tester), 'nozanin@example.tj');
    });

    testWidgets('by the phone\'s Back', (tester) async {
      await openSignIn(tester, server());
      await askForCode(tester);
      await tester.enterText(find.byType(TextField), '123');

      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(field(tester), 'nozanin@example.tj');

      // With a code already sent to this address, the button leads back to it,
      // and what was typed there is still there.
      await tester.tap(find.text(ru.t('continue')));
      await settle(tester);
      expect(field(tester), '123');
      expect(codesAsked, 1);

      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('Тоҷикӣ'), findsOneWidget);
    });

    testWidgets('the wait for a new code counts down', (tester) async {
      await openSignIn(tester, server());
      await askForCode(tester);
      Finder wait(String time) =>
          find.text(ru.t('arrival.code.wait', {'time': time}));

      expect(wait('1:00'), findsOneWidget);
      expect(find.text(ru.t('arrival.code.again')), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(wait('0:59'), findsOneWidget);
      for (var i = 0; i < 59; i += 1) {
        await tester.pump(const Duration(seconds: 1));
      }

      await tester.tap(find.text(ru.t('arrival.code.again')));
      await settle(tester);
      expect(codesAsked, 2);
      expect(find.text(ru.t('arrival.code.resent')), findsOneWidget);
      expect(wait('1:00'), findsOneWidget);
    });

    testWidgets('a refusal to send so soon is counted down too',
        (tester) async {
      await openSignIn(
          tester,
          apiWith((_) async =>
              refusal('rate_limited', 429, {'retry_after': 30})));
      await askForCode(tester);

      expect(find.text(ru.t('arrival.code.wait', {'time': '0:30'})),
          findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
    });
  });

  testWidgets('a code that is on its way already leads to the page for it',
      (tester) async {
    await openSignIn(
        tester,
        apiWith((request) async {
          codesAsked += 1;
          if (codesAsked == 1) throw http.ClientException('no road');
          return answer({
            'error': {
              'code': 'rate_limited',
              'message': 'a code was already sent',
              'retry_after': 45,
            },
          }, 429);
        }));
    await askForCode(tester);
    expect(find.text(ru.problem(const ApiException('network', ''))), findsOneWidget);

    await askForCode(tester);
    expect(find.text(ru.t('code_sent_to')), findsOneWidget);
    expect(find.text('nozanin@example.tj'), findsOneWidget);
    // The wait is said once.
    expect(find.textContaining('0:4'), findsOneWidget);
  });

  testWidgets('a code whose first answer was lost is not called an old one',
      (tester) async {
    await openSignIn(
        tester,
        apiWith((request) async => request.url.path.endsWith('/request')
            ? answer({'resend_after': 60})
            : answer({
                'error': {
                  'code': 'unauthorized',
                  'message': 'no pending code for this address',
                },
              }, 401)));
    await askForCode(tester);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    expect(find.text(ru.t('app.problem_code_gone')), findsOneWidget);
    expect(find.text(ru.t('arrival.code.error.expired')), findsNothing);
  });

  testWidgets('the button stands over the keyboard on the smallest phone, with large text',
      (tester) async {
    Future<void> rise() async {
      for (final height in [80.0, 160.0, 240.0, 320.0]) {
        keyboard(tester, height);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await settle(tester);
    }

    bool stands() {
      final button = tester.getRect(find.byType(FilledButton));
      final field = tester.getRect(find.byType(TextField));
      return button.bottom <= 640 - 320 && field.bottom > 80;
    }

    await openSignIn(tester, server(), size: narrow, textSize: 1.5);
    await tester.showKeyboard(find.byType(TextField));
    await rise();
    expect(stands(), isTrue);
    await tester.enterText(find.byType(TextField), 'nozanin@example.tj');
    await tester.tap(find.byType(FilledButton));
    await settle(tester);
    await rise();
    expect(find.text(ru.t('code_sent_to')), findsOneWidget);
    expect(stands(), isTrue);
  });

  testWidgets('29 the way back is named in Tajik', (tester) async {
    await openSignIn(tester, server(), language: 'tg', shown: 'tg');
    await askForCode(tester, 'tg');

    expect(find.byTooltip(words('tg').t('kit.back')), findsOneWidget);
    // The way back with the app's own words, not the system's button.
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('a needed invitation keeps the code, the phone and another try',
      (tester) async {
    var done = 0;
    await openSignIn(tester, server(invited: true), onSignedIn: () => done += 1);
    await askForCode(tester);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text(ru.t('continue')));
    await settle(tester);
    expect(find.textContaining(ru.t('arrival.invite.body')), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'ABCD2345');
    await tester.tap(find.text(ru.t('continue')));
    await settle(tester);

    expect(done, 1);
    expect(verified, hasLength(2));
    expect(verified[1]['code'], verified[0]['code']);
    expect((verified[1]['device'] as Map)['device_id'],
        (verified[0]['device'] as Map)['device_id']);
    expect(verified[1]['invite_code'], 'ABCD2345');
  });
}
