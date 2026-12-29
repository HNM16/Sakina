// Every question the app asks in the middle of the screen: its answers stand
// under each other and are read to the end on the smallest phone.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/dialog.dart';
import 'package:sakina/src/ui/person.dart';
import 'package:sakina/src/ui/sections/chats/conversation/delete_message.dart';
import 'package:sakina/src/ui/sections/chats/conversation/link_text.dart';
import 'package:sakina/src/ui/sections/chats/conversation/links.dart';
import 'package:sakina/src/ui/from_phone.dart';
import 'package:sakina/src/ui/sections/chats/people/leave_dialog.dart';
import 'package:sakina/src/ui/sections/profile/you/sign_out_dialog.dart';

import '../fakes.dart' show FakeMedia, FakeRepository, FakeSettings, chat, scopeWith;
import 'support.dart';

/// A phone with nothing on it but photos.
class _Files extends FakeMedia {
  @override
  Future<Map<LoadSort, int>> onPhone() async => {LoadSort.values.first: 120 << 20};
}

final _long = 'Маҳаллаи Гулистони навини шаҳри Хуҷанд ва гирду атроф';

final Map<String, void Function(BuildContext)> _questions = {
  'deleting a message for everybody': (context) =>
      askToDelete(context, mine: true, direct: false).ignore(),
  'deleting somebody else\'s message': (context) =>
      askToDelete(context, mine: false, direct: false).ignore(),
  'the camera is not allowed': (context) => showNoAccess(context, camera: true).ignore(),
  'the photos are not allowed': (context) => showNoAccess(context, camera: false).ignore(),
  'a site and a program on it': (context) => openLink(
        context,
        findLinks('https://дӯст-example.com/a.apk').single,
        settings: FakeSettings(),
      ).ignore(),
  'leaving a group': (context) =>
      askToLeave(context, scopeWith(), chat(title: _long)).ignore(),
  'leaving a channel': (context) => askToLeave(
        context,
        scopeWith(),
        chat(kind: 'channel', title: _long, username: 'a_very_long_name_of_32_letters_x'),
      ).ignore(),
  'signing out': (context) => askToSignOut(
        context,
        scopeWith(media: _Files(), selfEmail: 'a.very.long.address.of.somebody@example.tj'),
      ).ignore(),
  'signing out with unsent messages': (context) {
    final repository = FakeRepository()..unsent = 12;
    repository.unsentIn = [chat(title: _long)];
    unawaited(askToSignOut(context, scopeWith(repository: repository, media: _Files())));
  },
};

/// A page with one button that asks.
Widget _asks(void Function(BuildContext) ask) => Builder(
      builder: (context) => Scaffold(
        body: TextButton(onPressed: () => ask(context), child: const Text('ask')),
      ),
    );

void main() {
  setUpAll(loadFonts);
  final tg = words('tg');
  final dialog = find.byType(SakinaDialog);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  for (final platform in [android, iPhone]) {
    for (final MapEntry(key: name, value: ask) in _questions.entries) {
      testWidgets('$name, ${platform.name}: the answers stand under each other, the way '
          'out last', (tester) async {
        phone(tester, 320, height: 640);
        await tester.pumpWidget(app(_asks(ask), platform: platform, language: 'tg', text: 1.5));
        await tester.tap(find.text('ask'));
        await settle(tester);
        expect(dialog, findsOneWidget);

        final paper =
            tester.getRect(find.descendant(of: dialog, matching: find.byType(Material)).first);
        final answers = find.descendant(of: dialog, matching: find.byType(SakinaButton));
        expect(answers.evaluate().length, inInclusiveRange(2, 3));
        Rect? above;
        for (final element in answers.evaluate()) {
          final at = tester.getRect(find.byElementPredicate((e) => e == element));
          expect(at.left - paper.left, 20);
          expect(paper.right - at.right, 20);
          expect(at.height, greaterThanOrEqualTo(48));
          if (above != null) expect(at.top - above.bottom, 8);
          above = at;
        }
        expect(
          find.descendant(of: answers.last, matching: find.text(tg.t('kit.cancel'))),
          findsOneWidget,
        );
        expect(paper.top, greaterThanOrEqualTo(0));
        expect(paper.bottom, lessThanOrEqualTo(640));

        await tester.ensureVisible(answers.last);
        await settle(tester);
        await tester.tap(answers.last);
        await settle(tester);
        expect(dialog, findsNothing);
      });
    }
  }

  testWidgets('a question takes the time it is given, and none with less movement',
      (tester) async {
    phone(tester, 360);
    double seen() => tester
        .widget<FadeTransition>(
            find.descendant(of: dialog, matching: find.byType(FadeTransition)).first)
        .opacity
        .value;
    Future<void> ask() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(_asks((context) => showNoAccess(context, camera: true))));
      await tester.tap(find.text('ask'));
      await tester.pump();
    }

    await ask();
    await tester.pump(const Duration(milliseconds: 60));
    expect(seen(), inExclusiveRange(0, 1));
    await tester.pump(SakinaMotion.quick - const Duration(milliseconds: 60));
    expect(seen(), 1);

    lessMovement(tester);
    await ask();
    await tester.pump();
    expect(seen(), 1);
  });

  test('the first letter of a name', () {
    expect(initialOf('  нозанин'), 'Н');
    expect(initialOf('@umed'), 'U');
    expect(initialOf('👨‍👩‍👧 Оила'), '👨‍👩‍👧');
    expect(initialOf(' '), '?');
  });
}
