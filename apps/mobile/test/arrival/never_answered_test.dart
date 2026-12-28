// A server that is reached and says nothing: signing in comes back once the app
// has waited long enough, says so, and goes on by itself when it is answered.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/ui/button.dart';

import 'support.dart';

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  /// Longer than the client waits for an answer.
  Future<void> giveUp(WidgetTester tester) async {
    await tester.pump(ApiClient.patience + const Duration(seconds: 1));
    await settle(tester);
  }

  testWidgets('at the address and at the code', (tester) async {
    final server = Server()..silent = true;
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    expect(find.text(ru.t('arrival.address.offline')), findsNothing);
    await giveUp(tester);
    expect(find.text(ru.t('arrival.address.offline')), findsOneWidget);
    expect(tester.widget<SakinaButton>(find.byType(SakinaButton)).onPressed, isNotNull);

    server.silent = false;
    await giveUp(tester);
    await giveUp(tester);
    expect(find.text(ru.t('arrival.code.sent')), findsOneWidget);

    server.silent = true;
    await writeCode(app);
    await giveUp(tester);
    expect(find.text(ru.t('arrival.code.offline')), findsOneWidget);
    expect(app.done, isEmpty);

    server.silent = false;
    await giveUp(tester);
    await giveUp(tester);
    expect(app.done, hasLength(1));
    await tester.pumpWidget(const SizedBox());
    await giveUp(tester);
  });
}
