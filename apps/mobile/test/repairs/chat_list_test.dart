import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show debugOnProfilePaint;
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/ui/sections/chats/chat_list_screen.dart';
import 'package:sakina/src/ui/skeletons.dart';

import 'support.dart';

Future<void> open(
  WidgetTester tester,
  FakeRepository repository, {
  Widget Function(Widget child)? around,
}) async {
  phone(tester, const Size(400, 800));
  await tester.pumpWidget(frame(
    ChatListScreen(repository: repository, media: FakeMedia()),
    around: around,
  ));
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  group('26 the first list', () {
    testWidgets('that did not come is not called empty', (tester) async {
      final repository = FakeRepository(chats: [])..firstLoadFailed = true;
      await open(tester, repository);

      expect(find.text(ru.t('app.first_list_failed')), findsOneWidget);
      expect(find.text(ru.t('no_chats')), findsNothing);
      await tester.tap(find.text(ru.t('kit.retry')));
      await tester.pump();
      expect(repository.resyncs, 1);
    });

    testWidgets('that is on its way keeps the skeleton', (tester) async {
      await open(tester, FakeRepository(chats: [])..loading = true);

      expect(find.byType(ChatListSkeleton), findsOneWidget);
      expect(find.text(ru.t('no_chats')), findsNothing);
    });
  });

  testWidgets('a version that is too old is said over the list',
      (tester) async {
    await open(
        tester,
        FakeRepository()
          ..mustUpdate = true
          ..connection = SocketStatus.mustUpdate);

    expect(find.text(ru.t('arrival.update.title')), findsOneWidget);
    expect(find.text(ru.t('arrival.update.body')), findsOneWidget);
    expect(find.text('Оила'), findsOneWidget);
  });

  testWidgets('the list ends with room for the bar that covers its foot',
      (tester) async {
    final repository = FakeRepository(chats: [
      for (var i = 0; i < 20; i += 1) chat(id: 'c$i', title: 'Чат $i'),
    ]);
    await open(
      tester,
      repository,
      around: (child) => Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(padding: const EdgeInsets.only(bottom: 90)),
          child: child,
        ),
      ),
    );

    expect(tester.widget<CustomScrollView>(find.byType(CustomScrollView)).primary,
        isTrue);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.text('Чат 19')).dy, lessThan(800 - 90));
  });

  testWidgets('the rows arrive with the list, and one that is scrolled to is there',
      (tester) async {
    phone(tester, const Size(400, 800));
    await tester.pumpWidget(frame(ChatListScreen(
      repository: FakeRepository(chats: [
        for (var i = 0; i < 60; i += 1) chat(id: 'c$i', title: 'Чат $i'),
      ]),
      media: FakeMedia(),
    )));
    double strength(String title) => tester
        .widgetList<FadeTransition>(
            find.ancestor(of: find.text(title), matching: find.byType(FadeTransition)))
        .fold(1, (all, fade) => all * fade.opacity.value);
    expect(strength('Чат 0'), 0);
    await tester.pumpAndSettle();
    expect(strength('Чат 0'), 1);

    final list = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    for (final (at, title) in [(2000.0, 'Чат 30'), (0.0, 'Чат 0')]) {
      list.jumpTo(at);
      await tester.pump();
      expect(strength(title), 1, reason: title);
    }
  });

  testWidgets('the page is not painted again under the sheet for a new chat',
      (tester) async {
    await open(tester, FakeRepository());
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final painted = <RenderObject>{};
    debugOnProfilePaint = painted.add;
    for (var i = 0; i < 12; i += 1) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    debugOnProfilePaint = null;
    expect(painted, isNotEmpty);
    expect(painted, isNot(contains(tester.renderObject(find.text(ru.t('kit.tab.chats'))))));
    expect(painted, isNot(contains(tester.renderObject(find.text('Оила')))));
  });

  testWidgets('a name of one emoji keeps it whole', (tester) async {
    await open(
      tester,
      FakeRepository(chats: [
        chat(kind: 'direct', title: '👨‍👩‍👧 Оила'),
      ]),
    );

    expect(find.text('👨‍👩‍👧'), findsOneWidget);
  });
}
