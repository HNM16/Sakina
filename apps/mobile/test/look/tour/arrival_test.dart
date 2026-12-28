// The way in, in every state.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/ui/auth/name_later.dart';
import 'package:sakina/src/ui/auth/update_screen.dart';

import '../../arrival/support.dart';
import '../../pictures.dart';
import 'phones.dart';

Future<Opened> open(
  WidgetTester tester,
  Phone phone, {
  Server? server,
  bool chosen = true,
  ApiException? ended,
  String? email,
}) =>
    openSignIn(
      tester,
      server: server,
      language: chosen ? phone.language : null,
      shown: phone.language,
      size: phone.size,
      textSize: phone.text,
      platform: phone.platform,
      night: phone.night,
      ended: ended,
      email: email,
    );

/// How to get to each state.
final states = <String, Future<void> Function(WidgetTester, Phone)>{
  'update.default': (tester, phone) async {
    await openSignIn(
      tester,
      language: phone.language,
      size: phone.size,
      textSize: phone.text,
      platform: phone.platform,
      night: phone.night,
      over: const UpdateScreen(),
    );
  },
  'language.default': (tester, phone) async {
    await open(tester, phone, chosen: false);
  },
  'address.default': (tester, phone) async {
    await open(tester, phone);
  },
  'address.error': (tester, phone) async {
    final app = await open(tester, phone);
    await toCode(app, email: 'nekruz@example');
  },
  'address.sending': (tester, phone) async {
    final app = await open(tester, phone, server: Server()..silent = true);
    await toCode(app, email: 'nekruz@example.com');
  },
  'address.offline': (tester, phone) async {
    final app = await open(tester, phone, server: Server()..offline = true);
    await toCode(app, email: 'nekruz@example.com');
  },
  'code.default': (tester, phone) async {
    final app = await open(tester, phone);
    await toCode(app, email: 'nekruz@example.com');
  },
  'code.again': (tester, phone) async {
    final app = await open(tester, phone, server: Server()..resendAfter = 1);
    await toCode(app, email: 'nekruz@example.com');
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
  },
  'code.wrong': (tester, phone) async {
    final server = Server()
      ..refuseVerify = refusal('unauthorized', 'invalid code', status: 401);
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app, '000000');
  },
  'code.wait': (tester, phone) async {
    final server = Server()
      ..refuseVerify = refusal('unauthorized', 'invalid code', status: 401);
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    for (final digits in ['000001', '000002', '000003', '000004', '000000']) {
      await writeCode(app, digits);
    }
  },
  'code.expired': (tester, phone) async {
    final server = Server()
      ..resendAfter = 0
      ..refuseVerify = refusal('unauthorized', 'code expired', status: 401);
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app, '482913');
  },
  'code.sending': (tester, phone) async {
    final server = Server();
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    server.silent = true;
    await writeCode(app, '482913');
  },
  'code.offline': (tester, phone) async {
    final server = Server();
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    server.offline = true;
    await writeCode(app, '482913');
  },
  'code.banned': (tester, phone) async {
    final server = Server()
      ..refuseVerify = refusal('forbidden', 'this account has been suspended',
          status: 403, more: {'reason': 'banned'});
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app);
  },
  'invite.default': (tester, phone) async {
    final app = await open(tester, phone, server: Server()..invitation = true);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app);
  },
  'invite.error': (tester, phone) async {
    final server = Server()..invitation = true;
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app);
    server.refuseVerify = refusal('forbidden', 'this invite code does not exist',
        status: 403, more: {'invite': 'unknown'});
    await tester.enterText(find.byType(TextField), 'KH7PQ2MX');
    await press(tester, words(phone.language).t('arrival.invite.submit'));
  },
  'invite.sending': (tester, phone) async {
    final server = Server()..invitation = true;
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app);
    server.silent = true;
    await tester.enterText(find.byType(TextField), 'KH7PQ2MX');
    await press(tester, words(phone.language).t('arrival.invite.submit'));
  },
  'invite.offline': (tester, phone) async {
    final server = Server()..invitation = true;
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app);
    server.offline = true;
    await tester.enterText(find.byType(TextField), 'KH7PQ2MX');
    await press(tester, words(phone.language).t('arrival.invite.submit'));
  },
  'name.default': (tester, phone) async {
    final app = await open(tester, phone, server: Server()..newcomer = true);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app);
  },
  'name.filled': (tester, phone) async {
    final app = await open(tester, phone, server: Server()..newcomer = true);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app);
    await tester.enterText(find.byType(TextField), 'Некруз');
    await settle(tester);
  },
  'name.sending': (tester, phone) async {
    final server = Server()..newcomer = true;
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app);
    server.silent = true;
    await tester.enterText(find.byType(TextField), 'Некруз');
    await press(tester, words(phone.language).t('arrival.name.submit'));
  },
  'name.offline': (tester, phone) async {
    final server = Server()
      ..newcomer = true
      ..offlineAfterSignIn = true;
    final app = await open(tester, phone, server: server);
    await toCode(app, email: 'nekruz@example.com');
    await writeCode(app);
    await tester.enterText(find.byType(TextField), 'Некруз');
    await settle(tester);
  },
  'ended.unknown': (tester, phone) async {
    await open(tester, phone,
        ended: const ApiException('unauthorized', '', status: 401),
        email: 'nekruz@example.com');
  },
  'ended.device': (tester, phone) async {
    final at = DateTime.now().subtract(const Duration(days: 1));
    await open(tester, phone,
        ended: ApiException('unauthorized', '', status: 401, details: {
          'reason': 'other_device',
          'at': DateTime(at.year, at.month, at.day, 21, 14).millisecondsSinceEpoch,
          'device_name': 'Redmi 14C',
        }),
        email: 'nekruz@example.com');
  },
  'ended.idle': (tester, phone) async {
    await open(tester, phone,
        ended: const ApiException('unauthorized', '',
            status: 401, details: {'reason': 'expired'}),
        email: 'nekruz@example.com');
  },
};

void main() {
  setUpAll(loadFonts);

  for (final MapEntry(key: state, value: reach) in states.entries) {
    for (final phone in phones) {
      testWidgets('$state on ${phone.name}', (tester) async {
        debugDisableShadows = false;
        try {
          await reach(tester, phone);
          await takePicture(tester, '${phone.name}/$state');
          await check(tester, phone, state);
        } finally {
          debugDisableShadows = true;
          await tester.pumpWidget(const SizedBox());
          // Whatever was asked and not answered gives up, and so does what
          // was asked because of that.
          for (var i = 0; i < 3; i += 1) {
            await tester.pump(const Duration(seconds: 30));
          }
          NameLater.forget();
        }
      });
    }
  }
}
