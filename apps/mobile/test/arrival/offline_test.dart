// Without a connection at the address, at the code and at the name: it goes on
// by itself once when the connection is back, and never twice.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/auth/name_later.dart';

import 'support.dart';

/// Long enough for every try that could still be made.
Future<void> longAfter(WidgetTester tester) async {
  for (var i = 0; i < 40; i += 1) {
    await tester.pump(const Duration(seconds: 1));
  }
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  testWidgets('at the address', (tester) async {
    final server = Server()..offline = true;
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    expect(find.text(ru.t('arrival.address.offline')), findsOneWidget);
    expect(find.text(ru.t('arrival.address.waiting')), findsOneWidget);
    // Tries that do not get through change nothing.
    await longAfter(tester);
    expect(find.text(ru.t('arrival.address.offline')), findsOneWidget);

    server.offline = false;
    await longAfter(tester);
    expect(server.count('POST /v1/auth/otp/request'), 1);
    expect(find.text(ru.t('arrival.code.sent')), findsOneWidget);
  });

  testWidgets('at the address, as soon as the app is in front again', (tester) async {
    final server = Server()..offline = true;
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    server.offline = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(server.count('POST /v1/auth/otp/request'), 1);
    expect(find.text(ru.t('arrival.code.sent')), findsOneWidget);
  });

  testWidgets('at the address, not after it was changed', (tester) async {
    final server = Server()..offline = true;
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    await tester.enterText(find.byType(TextField), 'other@example.tj');
    await settle(tester);
    expect(find.text(ru.t('arrival.address.offline')), findsNothing);
    server.offline = false;
    await longAfter(tester);
    expect(server.asked, isEmpty);
  });

  testWidgets('at the code', (tester) async {
    final server = Server();
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    server.offline = true;
    await writeCode(app);
    expect(find.text(ru.t('arrival.code.offline')), findsOneWidget);
    await longAfter(tester);
    expect(app.done, isEmpty);

    server.offline = false;
    await longAfter(tester);
    expect(server.count('POST /v1/auth/otp/verify'), 1);
    expect(app.done, hasLength(1));
  });

  testWidgets('at the invitation', (tester) async {
    final server = Server()
      ..newcomer = true
      ..invitation = true;
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    await writeCode(app);
    server.offline = true;
    await tester.enterText(find.byType(TextField), 'ABCD2345');
    await press(tester, ru.t('arrival.invite.submit'));
    expect(find.text(ru.t('arrival.code.offline')), findsOneWidget);

    server.offline = false;
    await longAfter(tester);
    expect(server.count('POST /v1/auth/otp/verify'), 2);
    expect(find.text(ru.t('arrival.name.title')), findsOneWidget);
  });

  testWidgets('at the name: one goes on, and it is sent later, once', (tester) async {
    final server = Server()
      ..newcomer = true
      ..offlineAfterSignIn = true;
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    await writeCode(app);
    expect(find.text(ru.t('arrival.name.offline')), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Некруз');
    await press(tester, ru.t('arrival.name.submit'));
    expect(app.done, hasLength(1));
    expect(app.session.displayName, 'Некруз');
    expect(server.count('PATCH /v1/me'), 0);

    server.offline = false;
    await longAfter(tester);
    expect(server.bodies('PATCH /v1/me').single['display_name'], 'Некруз');
    // Nothing is left to send, also after the app was started again.
    await NameLater.send(server.api..refreshToken = 'refresh', app.session);
    expect(server.count('PATCH /v1/me'), 1);
    expect(app.done, hasLength(1));
  });
}
