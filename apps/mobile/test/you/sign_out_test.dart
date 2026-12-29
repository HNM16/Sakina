import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/dialog.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/profile/you/sign_out_dialog.dart';
import 'package:sakina/src/ui/shell.dart';

import 'support.dart';

const _email = 'nekruz@example.com';

Finder _button(String key) =>
    find.widgetWithText(SakinaButton, ru.t(key)).hitTestable();

/// The question over the profile, with [onSignOut] in place of the real way
/// out.
Future<void> _ask(Bench bench, Future<void> Function() onSignOut) async {
  await openProfile(bench);
  final context = bench.tester.element(find.text(ru.t('you.sign_out')));
  askToSignOut(context, scopeLike(bench.scope, onSignOut: onSignOut)).ignore();
  await bench.wait(const Duration(seconds: 1));
}

/// Writes [count] messages without a network, into the first [chats] chats.
Future<List<String>> _leaveUnsent(Bench bench, {int count = 3, int chats = 2}) async {
  final repository = bench.scope.repository;
  final ids = [for (final chat in repository.chats.take(chats)) chat.id];
  await bench.offline(true);
  for (var i = 0; i < count; i++) {
    await bench.done(repository.sendPayload(
        ids[i % ids.length], {'type': 'text', 'text': 'Салом $i'}));
  }
  return ids;
}

void main() {
  testWidgets('it says what has to be fetched again, and cancel stays signed in',
      (tester) async {
    final bench = await Bench.open(tester);
    var out = 0;
    await _ask(bench, () async => out++);

    final sums = await bench.done(bench.scope.media.onPhone());
    final onPhone = sums.values.fold(0, (sum, bytes) => sum + bytes);
    expect(find.text(ru.t('you.out.title')), findsOneWidget);
    expect(
      find.text(onPhone == 0
          ? ru.t('you.out.body_none')
          : ru.t('you.out.body', {'size': ru.size(onPhone)})),
      findsOneWidget,
    );
    expect(find.text(ru.t('you.out.back', {'email': _email})), findsOneWidget);

    await tester.tap(_button('kit.cancel'));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(SakinaDialog), findsNothing);
    expect(out, 0);
    await bench.close();
  });

  testWidgets('with something kept on the phone, its size is said',
      (tester) async {
    final bench = await Bench.open(tester);
    final photo = await bench.photo();
    final chat = bench.scope.repository.chats.first.id;
    await bench.done(bench.scope.repository.sendAttachment(chat, photo));
    await bench.wait(const Duration(seconds: 10));
    await _ask(bench, () async {});

    final sums = await bench.done(bench.scope.media.onPhone());
    final onPhone = sums.values.fold(0, (sum, bytes) => sum + bytes);
    expect(onPhone, greaterThan(0));
    expect(find.text(ru.t('you.out.body', {'size': ru.size(onPhone)})),
        findsOneWidget);
    expect(find.text(ru.t('you.out.body_none')), findsNothing);
    await bench.close();
  });

  testWidgets('it shows that it is working, and cannot be pressed twice',
      (tester) async {
    final bench = await Bench.open(tester);
    var out = 0;
    final done = Completer<void>();
    await _ask(bench, () {
      out++;
      return done.future;
    });

    await tester.tap(_button('you.out.do'));
    await bench.wait(const Duration(seconds: 1));
    expect(find.text(ru.t('app.signing_out')), findsOneWidget);
    expect(_button('kit.cancel'), findsNothing);
    await tester.tap(find.text(ru.t('app.signing_out')), warnIfMissed: false);
    // Back and the space round the question leave it where it is.
    await tester.binding.handlePopRoute();
    await tester.tapAt(const Offset(8, 8));
    await bench.wait(const Duration(seconds: 2));
    expect(find.byType(SakinaDialog), findsOneWidget);
    expect(out, 1);

    done.complete();
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(SakinaDialog), findsNothing);
    await bench.close();
  });

  testWidgets('signing out leaves the app for the sign-in pages',
      (tester) async {
    final bench = await Bench.open(tester);
    await openProfile(bench);
    await tester.tap(find.text(ru.t('you.sign_out')));
    await bench.wait(const Duration(seconds: 1));
    await tester.tap(_button('you.out.do'));
    await until(bench, () => find.byType(SakinaShell).evaluate().isEmpty);
    expect(find.byType(SakinaDialog), findsNothing);
    await bench.close();
  });

  testWidgets('what was not sent is said first, with the way to it',
      (tester) async {
    final bench = await Bench.open(tester);
    final ids = await _leaveUnsent(bench);
    var out = 0;
    await _ask(bench, () async => out++);

    expect(await bench.done(bench.scope.repository.unsentCount()), 3);
    expect(find.text(ru.t('you.out.unsent_title', {'n': 3})), findsOneWidget);
    final chats = await bench.done(bench.scope.repository.chatsWithUnsent());
    expect(chats.map((chat) => chat.id), unorderedEquals(ids));
    final body = tester.widget<Text>(find.textContaining(
        ru.t('you.out.unsent_body', {'chat': '|'}).split('|').first));
    expect(body.data, isNot(contains(_email)));
    // The name of each chat stands in it.
    for (final chat in chats) {
      final title = chat.title;
      if (title != null) expect(body.data, contains(title));
    }
    expect(find.text(ru.t('you.out.body_none')), findsNothing);

    await tester.tap(_button('you.out.open'));
    await bench.wait(const Duration(seconds: 2));
    expect(find.byType(ConversationPage), findsOneWidget);
    expect(
        tester.widget<ConversationPage>(find.byType(ConversationPage)).chatId,
        chats.first.id);
    expect(find.byType(SakinaDialog), findsNothing);
    expect(out, 0);
    await bench.close();
  });

  testWidgets('and it can be left behind', (tester) async {
    final bench = await Bench.open(tester);
    await _leaveUnsent(bench, count: 1);
    var out = 0;
    await _ask(bench, () async => out++);
    expect(find.text(ru.t('you.out.unsent_title', {'n': 1})), findsOneWidget);
    await tester.tap(_button('you.out.anyway'));
    await bench.wait(const Duration(seconds: 1));
    expect(out, 1);
    await bench.close();
  });

  testWidgets(
      'in Tajik and large letters the answers stand under each other, cancel '
      'last, and all of it is on a narrow screen', (tester) async {
    final tg = words('tg');
    final bench = await Bench.open(tester,
        language: 'tg', text: 1.5, size: const Size(320, 640));
    await _leaveUnsent(bench, count: 1);
    await openProfile(bench);
    final context = tester.element(find.byType(SakinaShell));
    askToSignOut(context, scopeLike(bench.scope, onSignOut: () async {}))
        .ignore();
    await bench.wait(const Duration(seconds: 1));

    final dialog = find.byType(SakinaDialog);
    final paper = tester.getRect(
        find.descendant(of: dialog, matching: find.byType(Material)).first);
    final answers =
        find.descendant(of: dialog, matching: find.byType(SakinaButton));
    expect(answers, findsNWidgets(3));
    final at = [for (var i = 0; i < 3; i++) tester.getRect(answers.at(i))];
    for (final answer in at) {
      expect(answer.left - paper.left, paper.right - answer.right);
      expect(answer.height, greaterThanOrEqualTo(48));
    }
    expect(at[1].top, greaterThanOrEqualTo(at[0].bottom));
    expect(at[2].top, greaterThanOrEqualTo(at[1].bottom));
    expect(
      find.descendant(of: answers.at(2), matching: find.text(tg.t('kit.cancel'))),
      findsOneWidget,
    );
    expect(paper.top, greaterThanOrEqualTo(0));
    expect(paper.bottom, lessThanOrEqualTo(640));
    expect(tester.takeException(), isNull);
    await bench.close();
  });
}
