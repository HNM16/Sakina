// The question about alerts in a chat: after the first message to somebody, and
// not over what is done there next.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';

import '../bench.dart';
import '../voice/support.dart' show Recorder;
import '../you/support.dart' show AlertsOn;

void main() {
  const ru = L10n(Locale('ru'));
  final question =
      find.text(ru.t('arrival.notifications.title', {'name': 'Мадина'}));

  Future<Bench> open(WidgetTester tester, {bool known = false}) async {
    final bench = await Bench.open(tester, alerts: AlertsOn(AlertsState.notAsked));
    final chat = await bench.done(bench.scope.repository.people
        .chatWith(demoPerson(known ? 'ocha' : 'madina').id));
    await bench.show(ConversationPage(scope: bench.scope, chatId: chat.id));
    return bench;
  }

  Future<void> say(Bench bench, String words) async {
    await bench.tester.enterText(find.byType(TextField), words);
    await bench.tester.pump();
    await bench.tester.tap(find.byTooltip(ru.t('kit.send')));
    await bench.tester.pump();
  }

  testWidgets('it comes a moment after the first message', (tester) async {
    final bench = await open(tester);
    await say(bench, 'Салом, Мадина!');
    await bench.wait(const Duration(milliseconds: 400));
    expect(question, findsNothing);
    await bench.wait(const Duration(milliseconds: 700));
    expect(question, findsOneWidget);
    await bench.close();
  });

  testWidgets('it does not come where one wrote before', (tester) async {
    final bench = await open(tester, known: true);
    await say(bench, 'Салом, оча!');
    await bench.wait(const Duration(seconds: 2));
    expect(find.text(ru.t('arrival.notifications.allow')), findsNothing);
    await bench.close();
  });

  testWidgets('not over the next message, nor over a recording', (tester) async {
    final writing = await open(tester);
    await say(writing, 'Салом, Мадина!');
    await tester.enterText(find.byType(TextField), 'Чӣ');
    await writing.wait(const Duration(seconds: 2));
    expect(question, findsNothing);
    await writing.close();

    final phone = Recorder(tester);
    final speaking = await open(tester);
    await say(speaking, 'Салом, Мадина!');
    await speaking.wait(const Duration(milliseconds: 200));
    await tester.tap(find.byTooltip(ru.t('kit.record')));
    await speaking.wait(const Duration(seconds: 2));
    expect(phone.count('start'), 1);
    expect(question, findsNothing);
    await speaking.close();
    phone.dispose();
  });
}
