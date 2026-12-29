// Every refusal the server knows on the way in has its sentence: for an address,
// for a code, for an invitation and for a new account. The messages are the
// server's own words, which a screen never shows.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sakina/src/ui/button.dart';

import 'support.dart';

typedef _Case = ({
  String code,
  String message,
  int status,
  Map<String, Object> more,
  String said,
  Map<String, Object> with_,
});

_Case _case(String code, String message, int status, String said,
        {Map<String, Object> more = const {}, Map<String, Object> with_ = const {}}) =>
    (code: code, message: message, status: status, more: more, said: said, with_: with_);

http.Response _refused(_Case one) =>
    refusal(one.code, one.message, status: one.status, more: one.more);

/// What the server answers when a code is asked for.
final _address = [
  _case('bad_request', 'that does not look like an email address', 400,
      'arrival.address.error.format'),
  _case('forbidden', 'that email domain is not accepted right now', 403,
      'arrival.address.error.refused'),
  _case('forbidden', 'disposable email addresses are not accepted', 403,
      'arrival.address.error.refused'),
  _case('internal', 'could not deliver verification code', 500,
      'arrival.address.error.failed'),
  _case('internal', 'not available right now; try again later', 500,
      'app.problem_internal'),
  _case('rate_limited', 'too many codes requested; try again later', 429,
      'app.problem_rate'),
  _case('rate_limited', 'too many code requests from this network; try again later', 429,
      'app.problem_rate_wait',
      more: {'retry_after': 1800}, with_: {'time': '30 минут'}),
];

/// What it answers when a code is checked.
final _codes = [
  _case('unauthorized', 'invalid code', 401, 'arrival.code.error.wrong'),
  _case('unauthorized', 'code expired', 401, 'arrival.code.error.expired'),
  _case('unauthorized', 'no pending code for this address', 401, 'app.problem_code_gone'),
  _case('rate_limited', 'too many attempts; request a new code', 429,
      'arrival.code.error.many'),
  _case('rate_limited', 'too many attempts; try again later', 429,
      'app.problem_rate_wait',
      more: {'retry_after': 1800}, with_: {'time': '30 минут'}),
  _case('rate_limited', 'too many accounts created from this device; try again tomorrow', 429,
      'arrival.code.error.device'),
  _case('rate_limited', 'too many accounts created from this network; try again tomorrow', 429,
      'arrival.code.error.network'),
  _case('forbidden', 'this account has been suspended', 403, 'arrival.code.banned.title',
      more: {'reason': 'banned'}),
  _case('forbidden', 'this device is not allowed to use Sakina', 403,
      'arrival.code.banned.title',
      more: {'reason': 'banned'}),
];

/// What it answers when an invitation is checked with the code.
final _invitations = [
  _case('forbidden', 'that invite code is not valid', 403, 'arrival.invite.error.unknown',
      more: {'invite': 'unknown'}),
  _case('forbidden', 'that invite code has been used up', 403, 'arrival.invite.error.used',
      more: {'invite': 'used'}),
  _case('forbidden', 'that invite code has expired', 403, 'arrival.invite.error.expired',
      more: {'invite': 'expired'}),
  _case('rate_limited', 'too many invite codes tried; try again later', 429,
      'app.problem_rate_wait',
      more: {'retry_after': 1800}, with_: {'time': '30 минут'}),
  _case('rate_limited', 'too many accounts created from this device; try again tomorrow', 429,
      'arrival.code.error.device'),
  _case('forbidden', 'this device is not allowed to use Sakina', 403,
      'arrival.code.banned.title',
      more: {'reason': 'banned'}),
];

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  /// The sentence of [one] stands on the page, and the server's words do not.
  void said(_Case one) {
    expect(find.text(ru.t(one.said, one.with_)), findsOneWidget,
        reason: '${one.code}: ${one.message}');
    expect(find.textContaining(one.message), findsNothing);
  }

  testWidgets('for an address', (tester) async {
    final server = Server();
    final app = await openSignIn(tester, server: server);
    for (final one in _address) {
      server.refuseRequest = _refused(one);
      await toCode(app, email: 'a${_address.indexOf(one)}@example.tj');
      said(one);
    }
  });

  for (final one in _codes) {
    testWidgets('for a code: ${one.message}', (tester) async {
      final server = Server()..refuseVerify = _refused(one);
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      await writeCode(app);
      said(one);
      expect(app.done, isEmpty);
      if (one.said == 'arrival.code.banned.title') {
        // Its own page, with no address to write to that does not exist.
        expect(find.text(ru.t('arrival.code.banned.body')), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.textContaining('@'), findsNothing);
      }
    });
  }

  for (final one in _invitations) {
    testWidgets('for an invitation: ${one.message}', (tester) async {
      final server = Server()
        ..newcomer = true
        ..invitation = true;
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      await writeCode(app);
      server.refuseVerify = _refused(one);
      await tester.enterText(find.byType(TextField), 'ABCD2345');
      await press(tester, ru.t('arrival.invite.submit'));
      said(one);
      expect(app.done, isEmpty);
    });
  }

  testWidgets('for an account there is no making of from here, nothing is left to press',
      (tester) async {
    final server = Server()
      ..refuseVerify = _refused(_codes[5]);
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    await writeCode(app);
    expect(find.byType(SakinaButton), findsNothing);
  });

  testWidgets('the same page whether an address has an account or not', (tester) async {
    for (final newcomer in [false, true]) {
      final server = Server()..newcomer = newcomer;
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      expect(
        [for (final text in tester.widgetList<Text>(find.byType(Text))) text.data],
        contains(ru.t('arrival.code.sent')),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });
}
