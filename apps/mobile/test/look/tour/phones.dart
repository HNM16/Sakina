/// The tour through the app: every screen in every state that can be reached.
///
///     SAKINA_PICTURES=/some/folder flutter test test/look/tour
///
/// writes a picture of each on every phone of the list to
/// `<folder>/<phone>/<screen>.<state>.png`. SAKINA_PHONE takes one of them.
/// Without a folder the tour goes over the two narrowest phones only and
/// checks what it passes: nothing overflows, and on Android everything that can
/// be pressed is large enough and has words for a screen reader.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/demo/demo_server.dart';

import '../../bench.dart';

export '../../bench.dart';

typedef Phone = ({
  String name,
  TargetPlatform platform,
  Size size,
  String language,
  double text,
  bool night,
});

const _android = TargetPlatform.android;
const _apple = TargetPlatform.iOS;

const List<Phone> _all = [
  (name: 'android-day', platform: _android, size: Size(360, 780), language: 'ru', text: 1, night: false),
  (name: 'iphone-day', platform: _apple, size: Size(390, 844), language: 'ru', text: 1, night: false),
  (name: 'android-night', platform: _android, size: Size(393, 852), language: 'tg', text: 1, night: true),
  (name: 'iphone-night', platform: _apple, size: Size(393, 852), language: 'en', text: 1, night: true),
  _narrow,
  (name: 'iphone-narrow', platform: _apple, size: Size(320, 568), language: 'tg', text: 1.5, night: true),
  (name: 'ipad-day', platform: _apple, size: Size(834, 1112), language: 'ru', text: 1, night: false),
];

const Phone _narrow = (
  name: 'android-narrow',
  platform: _android,
  size: Size(320, 640),
  language: 'tg',
  text: 1.5,
  night: false,
);

final _pictures = Platform.environment['SAKINA_PICTURES'] != null;
final _only = Platform.environment['SAKINA_PHONE'];

/// The phones the tour goes over this time.
final List<Phone> phones = [
  for (final phone in _all)
    if ((_pictures || phone.size.width == 320) &&
        (_only == null || _only == phone.name))
      phone,
];

/// The app on [phone], with somebody signed in.
Future<Bench> openOn(
  WidgetTester tester,
  Phone phone, {
  bool newcomer = false,
  SakinaAlerts? alerts,
  DemoServer? server,
}) =>
    Bench.open(
      tester,
      language: phone.language,
      text: phone.text,
      size: phone.size,
      platform: phone.platform,
      night: phone.night,
      newcomer: newcomer,
      alerts: alerts,
      server: server,
    );

/// Looks at what is on the screen of [bench] now, as [state]: 'list.offline'.
Future<void> look(Bench bench, Phone phone, String state) async {
  // A picture is unpacked in the phone's own time, not in that of the test.
  await bench.tester.runAsync(() async {
    await Future.wait([
      for (final one in find.byType(Image).evaluate())
        precacheImage((one.widget as Image).image, one, onError: (error, trace) {}),
    ]).timeout(const Duration(seconds: 2), onTimeout: () => const []);
    await Future<void>.delayed(const Duration(milliseconds: 20));
  });
  await bench.wait(const Duration(milliseconds: 100));
  await bench.picture('${phone.name}/$state');
  await check(bench.tester, phone, state);
}

/// A message is as tall as its words, as it is drawn. What can be done with it
/// is said to a screen reader as actions of its own.
bool _isMessage(String node) =>
    node.contains('customActions:') && node.contains('longPress');

/// What has to hold on every screen.
Future<void> check(WidgetTester tester, Phone phone, String state) async {
  expect(tester.takeException(), isNull, reason: '$state on ${phone.name}');
  if (phone != _narrow) return;
  final reader = tester.ensureSemantics();
  await tester.pump();
  try {
    for (final rule in [androidTapTargetGuideline, labeledTapTargetGuideline]) {
      final result = await rule.evaluate(tester);
      final wrong = [
        for (final one in (result.reason ?? '').split('SemanticsNode#').skip(1))
          if (!_isMessage(one)) one,
      ];
      expect(wrong, isEmpty, reason: '$state on ${phone.name}');
    }
  } finally {
    reader.dispose();
  }
}
