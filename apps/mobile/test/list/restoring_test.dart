// The chats of a new phone on their way: the page is the one the list will
// stand on, and what it says about the wait is true.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/chat_repository.dart' show LineState;
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/foot_words.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/sections/chats/first/restoring_list.dart';
import 'package:sakina/src/ui/sections/chats/list/chat_row.dart';
import 'package:sakina/src/ui/sections/chats/list/chats_page.dart';
import 'package:sakina/src/ui/shell.dart';
import 'package:sakina/src/ui/skeletons.dart';
import 'package:sakina/src/ui/tab_bar.dart';

import '../fakes.dart';
import 'support.dart';

Future<ListRepository> open(
  WidgetTester tester, {
  String language = 'ru',
  TargetPlatform platform = TargetPlatform.android,
  Size size = const Size(390, 780),
  double textScale = 1,
  LineState line = LineState.fine,
  bool failed = false,
}) async {
  phone(tester, size);
  final repository = ListRepository(chats: [])
    ..loading = !failed
    ..firstLoadFailed = failed
    ..line = line
    ..arrived = const Arrival();
  repository.connection = SocketStatus.connecting;
  await tester.pumpWidget(frame(
    ChatsPage(scope: scopeWith(repository: repository, language: language)),
    language: language,
    platform: platform,
    textScale: textScale,
  ));
  await tester.pump(const Duration(milliseconds: 100));
  return repository;
}

/// The first round picture to come.
Finder get waitingFace => find
    .descendant(
      of: find.byType(ChatListSkeleton),
      matching: find.byWidgetPredicate(
        (widget) => widget is Skeleton && widget.width == 52 && widget.height == 52,
      ),
    )
    .first;

Future<void> arrive(WidgetTester tester, ListRepository repository) async {
  repository
    ..loading = false
    ..firstLoadFailed = false
    ..chats = [summary('a'), summary('b')];
  repository.change();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(loadFonts);

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final language in ['ru', 'tg']) {
      testWidgets('nothing jumps when the chats come ($platform, $language)',
          (tester) async {
        final repository =
            await open(tester, platform: platform, language: language);
        expect(find.text(words(language).t('kit.tab.chats')), findsWidgets);
        final before = tester.getTopLeft(waitingFace);
        await arrive(tester, repository);
        expect(find.byType(RestoringList), findsNothing);
        final row = find.byType(ListChatRow).first;
        final face = find.descendant(of: row, matching: find.byType(SakinaFace));
        expect(tester.getTopLeft(face), before);
        expect(find.text(words(language).t('kit.tab.chats')), findsWidgets);
      });
    }
  }

  testWidgets('what is coming is said at the foot, under the rows to come',
      (tester) async {
    await open(tester);
    final title = find.text(words('ru').t('arrival.restoring.title'));
    expect(title, findsOneWidget);
    expect(find.text(words('ru').t('arrival.restoring.note')), findsOneWidget);
    expect(tester.getTopLeft(title).dy, greaterThan(500));
    expect(find.text(words('ru').t('kit.retry')), findsNothing);
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('without internet nothing is said to come and nothing breathes',
      (tester) async {
    final repository = await open(tester, line: LineState.noInternet);
    expect(find.text(words('ru').t('arrival.restoring.title')), findsNothing);
    expect(find.text(words('ru').t('arrival.restoring.offline')), findsOneWidget);
    expect(find.text(words('ru').t('app.line_no_internet')), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.hasScheduledFrame, isFalse);
    // However long it takes, the server is not blamed for it.
    await tester.pump(const Duration(seconds: 30));
    expect(find.text(words('ru').t('app.line_no_server')), findsNothing);

    repository.line = LineState.fine;
    repository.change();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(words('ru').t('arrival.restoring.title')), findsOneWidget);
    expect(find.text(words('ru').t('arrival.restoring.offline')), findsNothing);
    expect(tester.binding.hasScheduledFrame, isTrue);
  });

  testWidgets('a try that failed leaves the page where it was', (tester) async {
    await open(tester, failed: true, line: LineState.noInternet);
    expect(find.byType(RestoringList), findsOneWidget);
    expect(find.text(words('ru').t('app.first_list_failed')), findsNothing);
  });

  testWidgets('a server that says nothing for 10 seconds is said to be silent',
      (tester) async {
    final repository = await open(tester);
    await tester.pump(const Duration(milliseconds: 9700));
    expect(find.text(words('ru').t('app.line_no_server')), findsNothing);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(words('ru').t('app.line_no_server')), findsOneWidget);
    expect(find.text(words('ru').t('arrival.restoring.title')), findsNothing);
    expect(find.byType(SakinaButton), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.tap(find.text(words('ru').t('kit.retry')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(repository.resyncs, 1);
    expect(find.text(words('ru').t('arrival.restoring.title')), findsOneWidget);
    await tester.pump(RestoringList.silentAfter);
    expect(find.text(words('ru').t('app.line_no_server')), findsOneWidget);
  });

  testWidgets('the wait is counted anew once the server has said something',
      (tester) async {
    final repository = await open(tester);
    await tester.pump(const Duration(seconds: 8));
    repository.connection = SocketStatus.connected;
    await tester.pump(const Duration(seconds: 8));
    expect(find.text(words('ru').t('app.line_no_server')), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text(words('ru').t('app.line_no_server')), findsOneWidget);
  });

  testWidgets('a server known to be silent is said so at once, with the button',
      (tester) async {
    final repository = await open(tester, line: LineState.noServer);
    expect(find.text(words('ru').t('app.line_no_server')), findsOneWidget);
    await tester.tap(find.text(words('ru').t('kit.retry')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(repository.resyncs, 1);
  });

  for (final size in [const Size(320, 568), const Size(390, 780)]) {
    testWidgets('an iPhone\'s bar of tabs covers nothing of the foot ($size)',
        (tester) async {
      // The home line of a newer iPhone; the small one has none.
      final end = size.width < 375 ? 0.0 : 34.0;
      phone(tester, size);
      tester.view
        ..padding = FakeViewPadding(top: 20, bottom: end)
        ..viewPadding = FakeViewPadding(top: 20, bottom: end);
      final repository = ListRepository(chats: [])
        ..loading = true
        ..line = LineState.noServer
        ..arrived = const Arrival();
      await tester.pumpWidget(frame(
        SakinaShell(scope: scopeWith(repository: repository, language: 'tg')),
        language: 'tg',
        platform: TargetPlatform.iOS,
        textScale: 1.6,
      ));
      await tester.pump(const Duration(milliseconds: 100));
      final bar = tester.element(find.byType(SakinaTabBar));
      final barTop = size.height - SakinaTabBar.covers(bar);
      expect(
        tester.getRect(find.byType(SakinaButton)).bottom,
        lessThanOrEqualTo(barTop),
      );
    });
  }

  testWidgets('the header has what the list has', (tester) async {
    await open(tester, platform: TargetPlatform.iOS);
    expect(find.byIcon(SakinaIcons.search), findsOneWidget);
    expect(find.byIcon(SakinaIcons.newChat), findsOneWidget);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final language in ['ru', 'tg', 'en']) {
      testWidgets('the foot fits at 320 in the largest letters ($platform, $language)',
          (tester) async {
        final repository = await open(
          tester,
          platform: platform,
          language: language,
          size: const Size(320, 568),
          textScale: 1.6,
        );
        for (final line in LineState.values) {
          repository.line = line;
          repository.change();
          await tester.pump(const Duration(milliseconds: 100));
          expect(tester.takeException(), isNull);
          final foot = tester.getRect(find.byType(FootWords));
          expect(foot.bottom, lessThanOrEqualTo(568));
          // At least one row to come is seen whole over it.
          expect(tester.getBottomLeft(waitingFace).dy, lessThan(foot.top));
          if (line == LineState.noServer) {
            expect(
              tester.getRect(find.byType(SakinaButton)).bottom,
              lessThanOrEqualTo(568),
            );
          }
        }
      });
    }
  }
}
