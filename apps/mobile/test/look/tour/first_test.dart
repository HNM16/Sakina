// The first minutes after signing in: a list with nobody in it yet, chats on
// their way back, and the question about alerts after the first message.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';

import '../../you/support.dart' show AlertsOn, FakeCamera;
import 'phones.dart';

void main() {
  for (final phone in phones) {
    testWidgets('the first list on ${phone.name}', (tester) async {
      FakeCamera();
      final bench = await openOn(tester, phone, newcomer: true);
      await look(bench, phone, 'first.invited');
      await bench.offline(true);
      await look(bench, phone, 'first.offline');
      await bench.offline(false);
      await bench.close();
    });

    testWidgets('chats after the first list on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone, alerts: AlertsOn(AlertsState.notAsked));

      // Somebody one has not written to before.
      final chat = await bench.done(
        bench.scope.repository.people.chatWith(demoPerson('madina').id),
      );
      await bench.show(ConversationPage(scope: bench.scope, chatId: chat.id));
      await tester.enterText(find.byType(TextField), 'Салом, Мадина!');
      await tester.pump();
      await tester.tap(find.byIcon(SakinaIcons.send));
      await bench.wait(const Duration(seconds: 3));
      await look(bench, phone, 'chat.alerts-question');
      await bench.close();
    });
  }
}
