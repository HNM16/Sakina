import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/demo/demo_alerts.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/models.dart';

import '../bench.dart';
import 'support.dart';

/// The app stops being looked at, as on a phone.
void _leave(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

void _return(WidgetTester tester) {
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(state);
  }
}

/// The direct chat with [person].
ChatSummary _with(Bench bench, String person) => bench.scope.repository.chats.firstWhere(
      (chat) => chat.isDirect && chat.members.any((m) => m.id == demoPerson(person).id),
    );

Future<(Bench, DemoAlerts, Shade, List<String>)> _open(
  WidgetTester tester, {
  String language = 'ru',
  bool allowed = true,
}) async {
  final shade = Shade(allowed: allowed);
  addTearDown(shade.dispose);
  final left = <String>[];
  final alerts = DemoAlerts(onAway: () => left.add('away'));
  final bench = await Bench.open(tester, language: language, alerts: alerts);
  // main.dart does this once somebody is signed in.
  alerts.follow(bench.scope.repository);
  await bench.wait(const Duration(seconds: 1));
  return (bench, alerts, shade, left);
}

void main() {
  testWidgets('a message that comes while nobody looks is one line, with no name and no text',
      (tester) async {
    final (bench, alerts, shade, left) = await _open(tester, language: 'tg');
    expect(alerts.state, AlertsState.on);
    final chat = _with(bench, 'ocha');

    // In front there is no alert.
    await bench.done(bench.scope.repository.sendText(chat.id, 'салом'));
    await bench.wait(const Duration(seconds: 8));
    expect(shade.named('show'), isEmpty);

    _leave(tester);
    expect(left, ['away']);
    for (var i = 0; i < 5; i++) {
      await bench.done(bench.scope.repository.sendText(chat.id, 'савол $i'));
      await bench.wait(const Duration(seconds: 8));
    }
    // The trial server may have written in another chat meanwhile.
    final shown = [
      for (final line in shade.named('show'))
        if (line['payload'] == chat.id) line,
    ];
    expect(shown.length, greaterThanOrEqualTo(5));
    expect(shade.lines.keys.where((tag) => tag == chat.id), hasLength(1));
    expect({for (final line in shown) line['id']}, hasLength(1));
    for (final line in shown) {
      expect(line['title'], words('tg', 'arrival.app_name'));
      expect(line['body'], words('tg', 'push_new_message'));
      expect(line['payload'], chat.id);
      final android = line['platformSpecifics']! as Map;
      expect(android['channelId'], 'sakina_people');
      expect(android['tag'], chat.id);
      expect(line.toString(), isNot(contains(demoPerson('ocha').name)));
      for (final answer in demoPerson('ocha').answers) {
        expect(line.toString(), isNot(contains(answer)));
      }
    }

    // Read, and the line goes.
    _return(tester);
    await bench.wait(const Duration(seconds: 1));
    // Coming back passes through the same states, and is not leaving again.
    expect(left, ['away']);
    final now = _with(bench, 'ocha');
    bench.scope.repository.markRead(now.id, now.lastSeq);
    await bench.wait(const Duration(seconds: 1));
    expect(shade.lines.keys, isNot(contains(chat.id)));
    await bench.close();
  });

  testWidgets('the kinds carry the chosen language, and the one before them is taken away',
      (tester) async {
    final (bench, _, shade, _) = await _open(tester, language: 'tg');
    final made = shade.named('createNotificationChannel');
    expect([for (final kind in made) kind['id']], ['sakina_people', 'sakina_groups', 'sakina_channels']);
    expect([for (final kind in made) kind['name']], [
      words('tg', 'you.notify.personal'),
      words('tg', 'you.notify.groups'),
      words('tg', 'you.notify.channels'),
    ]);
    expect(shade.calls.any((call) => call.method == 'deleteNotificationChannel'), isTrue);
    await bench.close();
  });

  testWidgets('turned off in the phone’s settings is refused, not never asked', (tester) async {
    final (bench, alerts, shade, _) = await _open(tester);
    expect(alerts.state, AlertsState.on);
    shade.allowed = false;
    await bench.done(alerts.refresh());
    expect(alerts.state, AlertsState.denied);
    await bench.close();
  });

  testWidgets('a press opens the chat, also when the app was closed', (tester) async {
    final shade = Shade()..launched = 'chat-of-the-line';
    addTearDown(shade.dispose);
    final alerts = DemoAlerts();
    final opened = <String>[];
    final bench = await Bench.open(tester, alerts: alerts);
    // main.dart asks for the state and then for what opened the app.
    await bench.done(alerts.refresh());
    expect(alerts.takeOpened(), isNull, reason: 'main.dart took it at the start');
    alerts.onOpenChat = opened.add;
    await bench.done(shade.tap('chat-7'));
    expect(opened, ['chat-7']);
    await bench.close();
  });

  testWidgets('the phone is asked only when somebody says so, and no means no', (tester) async {
    final (bench, alerts, shade, _) = await _open(tester, allowed: false);
    expect(alerts.state, AlertsState.notAsked);
    expect(shade.named('requestNotificationsPermission'), isEmpty);
    shade.granted = false;
    await bench.done(alerts.turnOn());
    expect(alerts.state, AlertsState.denied);
    shade.allowed = true;
    await bench.done(alerts.refresh());
    expect(alerts.state, AlertsState.on);
    await bench.done(alerts.turnOff());
    expect(alerts.state, AlertsState.off);
    _leave(tester);
    await bench.done(bench.scope.repository.sendText(_with(bench, 'ocha').id, 'салом'));
    await bench.wait(const Duration(seconds: 8));
    expect(shade.named('show'), isEmpty);
    _return(tester);
    await bench.close();
  });
}
