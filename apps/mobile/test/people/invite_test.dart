// Inviting somebody: the code, what is left of it, and no link while there is
// no address.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/sections/chats/people/invite_page.dart';

import '../data/support.dart' show answer;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

FakeServer world({int left = 4}) {
  final server = FakeServer();
  server.onRequest = (request) => switch ((request.method, request.url.path)) {
        ('GET', '/v1/auth/invites') => answer({
            'invites': [
              {'code': 'TEST2345', 'remaining_uses': left, 'note': null, 'created_at': 1},
            ],
          }),
        ('POST', '/v1/auth/invites') => answer({'code': 'TEST2345', 'remaining_uses': left}, 201),
        _ => null,
      };
  return server;
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);
  useTestDatabases();

  /// What was handed to the phone: copied, and shared.
  List<MethodCall> listen(WidgetTester tester) {
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    for (final channel in [SystemChannels.platform, const MethodChannel('sakina/phone')]) {
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    return calls;
  }

  Future<Sheet> open(WidgetTester tester, FakeServer server) async {
    final page = await openPhone(tester, server);
    await page.open((scope) => InvitePage(scope: scope));
    return page;
  }

  SakinaButton button(WidgetTester tester, String key) =>
      tester.widget<SakinaButton>(find.widgetWithText(SakinaButton, ru.t(key)));

  dataTest('the code in fours, copied and sent', (tester) async {
    final calls = listen(tester);
    final page = await open(tester, world());
    expect(find.text('TEST'), findsOneWidget);
    expect(find.text('2345'), findsOneWidget);
    expect(find.text(ru.t('people.invite.left', {'n': 4})), findsOneWidget);
    expect(find.text(ru.t('people.invite.app_note')), findsOneWidget);
    expect(find.textContaining('sakina.tj'), findsNothing);
    expect(find.text(ru.t('people.invite.send')), findsNothing);
    expect(find.text(ru.t('people.invite.replace')), findsNothing);

    await page.tap(find.text(ru.t('app.invite_copy')));
    expect(
      calls.where((call) => call.method == 'Clipboard.setData').single.arguments,
      {'text': 'TEST2345'},
    );
    await page.tap(find.text(ru.t('app.invite_send')));
    expect(
      '${calls.last.arguments}',
      contains(ru.t('app.invite_text', {'code': 'TEST2345'})),
    );
    await page.close();
  });

  dataTest('none left: said, and nothing to hand on', (tester) async {
    final page = await open(tester, world(left: 0));
    expect(
      find.text(ru.problem(const ApiException('forbidden', '', details: {'invite': 'used'}))),
      findsOneWidget,
    );
    expect(button(tester, 'app.invite_copy').onPressed, isNull);
    expect(button(tester, 'app.invite_send').onPressed, isNull);
    await page.close();
  });

  dataTest('not had: why, and a way to ask again', (tester) async {
    final server = world();
    final held = server.onRequest!;
    var fails = true;
    server.onRequest = (request) =>
        fails && request.url.path == '/v1/auth/invites' ? answer(const {}, 500) : held(request);
    final page = await open(tester, server);
    expect(button(tester, 'app.invite_send').onPressed, isNull);
    fails = false;
    await page.tap(find.text(ru.t('kit.retry')));
    expect(find.text('TEST'), findsOneWidget);
    await page.close();
  });
}
