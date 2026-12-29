// Why a sign-in ended, over the page of the address; and the app that is too old.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/auth/update_screen.dart';
import 'package:sakina/src/ui/button.dart';

import 'support.dart';

ApiException ended([Map<String, dynamic> details = const {}]) =>
    ApiException('unauthorized', '', status: 401, details: details);

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  testWidgets('one that ended with no reason says that it did, and that the chats are there',
      (tester) async {
    await openSignIn(tester, ended: ended());
    for (final key in [
      'arrival.ended.title',
      'arrival.ended.unknown',
      'arrival.ended.kept',
      'arrival.ended.not_you',
    ]) {
      expect(find.text(ru.t(key)), findsOneWidget, reason: key);
    }
  });

  testWidgets('after 90 days', (tester) async {
    await openSignIn(tester, ended: ended({'reason': 'expired'}));
    expect(find.text(ru.t('arrival.ended.idle')), findsOneWidget);
    // Nobody else did it.
    expect(find.text(ru.t('arrival.ended.not_you')), findsNothing);
  });

  testWidgets('by another device: today, yesterday, or on a date', (tester) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 0, 1);
    for (final (at, key, with_) in [
      (today, 'arrival.ended.device.today', <String, Object>{'time': '00:01'}),
      (
        DateTime(now.year, now.month, now.day - 1, 9, 5),
        'arrival.ended.device',
        <String, Object>{'time': '09:05'},
      ),
      (
        DateTime(2025, 3, 8, 14, 30),
        'arrival.ended.device.date',
        <String, Object>{
          'time': '14:30',
          'date': ru.t('conversations.date_3', {'d': 8}),
        },
      ),
    ]) {
      await openSignIn(
        tester,
        ended: ended({
          'reason': 'other_device',
          'device_name': 'Redmi Note 12',
          'at': at.millisecondsSinceEpoch,
        }),
      );
      expect(find.text(ru.t(key, {...with_, 'device': 'Redmi Note 12'})),
          findsOneWidget,
          reason: key);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('by another device that has no name', (tester) async {
    await openSignIn(tester, ended: ended({'reason': 'other_device'}));
    expect(find.text(ru.t('app.ended_by_other')), findsOneWidget);
  });

  testWidgets('a closed account has its own page', (tester) async {
    await openSignIn(tester, ended: ended({'reason': 'banned'}));
    expect(find.text(ru.t('arrival.code.banned.title')), findsOneWidget);
    expect(find.text(ru.t('arrival.ended.kept')), findsNothing);
  });

  testWidgets('"sign in again" leads to the address, filled in, and the reason is gone',
      (tester) async {
    await openSignIn(tester,
        ended: ended({'reason': 'expired'}), email: 'nozanin@example.tj');
    await press(tester, ru.t('arrival.ended.again'));
    expect(typed(tester), 'nozanin@example.tj');
    expect(find.text(ru.t('arrival.ended.title')), findsNothing);
  });

  testWidgets('somebody who was not signed out finds the address empty', (tester) async {
    await openSignIn(tester,
        email: 'nozanin@example.tj',
        kept: {'arrival.last_address': 'nozanin@example.tj'});
    expect(typed(tester), isEmpty);
  });

  testWidgets('a version that is too old says so, and offers no button it has not',
      (tester) async {
    await openSignIn(tester, over: const UpdateScreen());
    expect(find.text(ru.t('arrival.update.title')), findsOneWidget);
    expect(find.text(ru.t('arrival.update.body')), findsOneWidget);
    expect(find.byType(SakinaMark), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(UpdateScreen),
        matching: find.byType(SakinaButton),
      ),
      findsNothing,
    );
  });

  testWidgets('with an address it has one button, which opens it', (tester) async {
    final opened = <Object?>[];
    var takes = true;
    await openSignIn(tester,
        over: UpdateScreen(shopUrl: Uri.parse('https://shop.example/sakina')));
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('sakina/phone'),
      (call) async {
        opened.add((call.arguments as Map)['address']);
        return takes;
      },
    );
    await press(tester, ru.t('arrival.update.do'));
    expect(opened, ['https://shop.example/sakina']);
    expect(find.text(ru.t('app.link_not_opened')), findsNothing);

    takes = false;
    await press(tester, ru.t('arrival.update.do'));
    expect(find.text(ru.t('app.link_not_opened')), findsOneWidget);
  });

  for (final language in ['ru', 'tg', 'en']) {
    testWidgets('it fits at 320 in the largest letters ($language)', (tester) async {
      await openSignIn(tester,
          language: language,
          size: const Size(320, 568),
          textSize: 1.6,
          over: UpdateScreen(shopUrl: Uri.parse('https://shop.example/sakina')));
      expect(tester.takeException(), isNull);
      final button = find.descendant(
        of: find.byType(UpdateScreen),
        matching: find.byType(SakinaButton),
      );
      expect(tester.getRect(button).bottom, lessThanOrEqualTo(568));
    });
  }
}
