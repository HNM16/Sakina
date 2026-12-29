import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/profile/settings/alerts_page.dart';

import '../bench.dart';
import 'support.dart';

/// The phone's alerts as a test wants them to be.
class _Alerts extends SakinaAlerts {
  _Alerts(this._state);

  AlertsState _state;
  @override
  AlertsState get state => _state;

  /// What a refresh finds.
  AlertsState? found;

  /// The server does not hear that alerts are off.
  bool unheard = false;

  final asked = <String>[];

  void set(AlertsState state) {
    _state = state;
    notifyListeners();
  }

  @override
  Future<AlertsState> ask() async {
    asked.add('ask');
    set(AlertsState.on);
    return state;
  }

  @override
  Future<void> turnOn() async {
    asked.add('turnOn');
    set(AlertsState.on);
  }

  @override
  Future<void> turnOff() async {
    asked.add('turnOff');
    if (unheard) throw const ApiException('network', 'unreachable');
    set(AlertsState.off);
  }

  @override
  Future<void> refresh() async {
    asked.add('refresh');
    if (found case final state?) set(state);
  }

  @override
  String? takeOpened() => null;
}

Future<Bench> _open(WidgetTester tester, _Alerts alerts) async {
  final bench = await Bench.open(tester, size: const Size(360, 780), alerts: alerts);
  await bench.show(AlertsPage(scope: bench.scope));
  alerts.asked.removeWhere((call) => call != 'refresh');
  return bench;
}

SakinaSwitchRow _switch(WidgetTester tester) =>
    tester.widget<SakinaSwitchRow>(find.byType(SakinaSwitchRow));

void main() {
  testWidgets('not asked yet: the switch is off, and pressing it asks', (tester) async {
    final alerts = _Alerts(AlertsState.notAsked);
    final bench = await _open(tester, alerts);
    expect(_switch(tester).value, isFalse);
    expect(find.text(words('ru', 'you.notify.sound')), findsNothing);
    expect(alerts.asked, isNot(contains('ask')));
    await press(bench, words('ru', 'you.notify.show'));
    expect(alerts.asked, contains('ask'));
    expect(_switch(tester).value, isTrue);
    await bench.close();
  });

  testWidgets('on: the switch, and one row to the phone\'s own page', (tester) async {
    final alerts = _Alerts(AlertsState.on);
    final bench = await _open(tester, alerts);
    expect(_switch(tester).value, isTrue);
    expect(find.text('Личные чаты, группы, каналы'), findsOneWidget);
    // Nothing that would do nothing.
    expect(find.text(words('ru', 'you.notify.night')), findsNothing);
    expect(find.text(words('ru', 'you.notify.lock')), findsNothing);
    bench.phone.clear();
    await press(bench, words('ru', 'you.notify.settings'));
    expect(bench.phone.map((call) => call.method), contains('openAlertSettings'));

    await press(bench, words('ru', 'you.notify.show'));
    expect(alerts.asked, contains('turnOff'));
    expect(find.text(words('ru', 'you.notify.off_title')), findsOneWidget);
    await press(bench, words('ru', 'you.notify.turn_on'));
    expect(alerts.asked, contains('turnOn'));
    expect(_switch(tester).value, isTrue);
    await bench.close();
  });

  testWidgets('they are not shown as off when the server was not told', (tester) async {
    final alerts = _Alerts(AlertsState.on)..unheard = true;
    final bench = await _open(tester, alerts);
    await press(bench, words('ru', 'you.notify.show'));
    expect(_switch(tester).value, isTrue);
    expect(find.text(words('ru', 'app.problem_network')), findsOneWidget);
    await bench.wait(const Duration(seconds: 8));
    await bench.close();
  });

  testWidgets('refused by the phone: its settings, looked at again on coming back',
      (tester) async {
    final alerts = _Alerts(AlertsState.denied);
    final bench = await _open(tester, alerts);
    expect(find.text(words('ru', 'you.notify.denied_title')), findsOneWidget);
    expect(find.text(words('ru', 'you.notify.denied_body')), findsOneWidget);
    expect(find.byType(SakinaSwitchRow), findsNothing);
    bench.phone.clear();
    await press(bench, words('ru', 'you.notify.settings'));
    expect(bench.phone.map((call) => call.method), contains('openAlertSettings'));

    alerts
      ..found = AlertsState.on
      ..asked.clear();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await bench.wait(const Duration(milliseconds: 500));
    expect(alerts.asked, contains('refresh'));
    expect(_switch(tester).value, isTrue);
    await bench.close();
  });

  testWidgets('a build that cannot ring offers nothing to press', (tester) async {
    final alerts = _Alerts(AlertsState.unavailable);
    final bench = await _open(tester, alerts);
    expect(find.text(words('ru', 'you.notify.off_title')), findsOneWidget);
    expect(find.byType(SakinaButton), findsNothing);
    await bench.close();
  });
}
