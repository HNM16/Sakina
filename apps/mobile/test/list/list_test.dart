// The first page: what it shows before there is a list, what a row says, and
// the order the rows stand in.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart'
    show CustomSemanticsAction, debugOnProfilePaint;
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/indicators.dart';
import 'package:sakina/src/ui/sections/chats/first/first_list.dart';
import 'package:sakina/src/ui/sections/chats/first/restoring_list.dart';
import 'package:sakina/src/ui/sections/chats/list/chat_row.dart';
import 'package:sakina/src/ui/sections/chats/list/chats_page.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/ui/skeletons.dart';

import '../fakes.dart';
import 'support.dart';

final ru = words('ru');

Future<SectionScope> open(
  WidgetTester tester,
  ListRepository repository, {
  Size size = const Size(400, 800),
  double textScale = 1,
  String language = 'ru',
  TargetPlatform platform = TargetPlatform.android,
  Widget Function(Widget child)? around,
}) async {
  phone(tester, size);
  final scope = scopeWith(repository: repository, language: language);
  await tester.pumpWidget(frame(
    ChatsPage(scope: scope),
    language: language,
    textScale: textScale,
    platform: platform,
    around: around,
  ));
  await tester.pump(const Duration(milliseconds: 100));
  return scope;
}

/// The names of the rows from the top down.
List<String> order(WidgetTester tester) {
  final rows = find.byType(ListChatRow).evaluate().toList()
    ..sort((a, b) => _top(a).compareTo(_top(b)));
  return [for (final row in rows) (row.widget as ListChatRow).data.id];
}

double _top(Element element) =>
    (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy;

/// The part of a row's words that begins with [start].
TextSpan? spanStarting(WidgetTester tester, String start) {
  TextSpan? found;
  for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
    text.text.visitChildren((span) {
      if (span is TextSpan && (span.text ?? '').startsWith(start)) found = span;
      return true;
    });
  }
  return found;
}

void main() {
  setUpAll(loadFonts);

  group('before there is a list', () {
    testWidgets('a first list that did not come is not called empty',
        (tester) async {
      final repository = ListRepository(chats: [])..firstLoadFailed = true;
      await open(tester, repository);

      expect(find.text(ru.t('app.first_list_failed')), findsOneWidget);
      expect(find.byType(FirstList), findsNothing);
      expect(find.byType(SakinaFab), findsNothing);
      await tester.tap(find.text(ru.t('kit.retry')));
      await tester.pump();
      expect(repository.resyncs, 1);
    });

    testWidgets('one on its way is eight rows, still for a second',
        (tester) async {
      await open(tester, ListRepository(chats: [])..loading = true);

      final skeleton = find.byType(ChatListSkeleton);
      expect(skeleton, findsOneWidget);
      expect(tester.widget<ChatListSkeleton>(skeleton).rows, 8);
      expect(find.byType(FirstList), findsNothing);
      bool breathes() => TickerMode.valuesOf(tester.element(skeleton)).enabled;
      await tester.pump(const Duration(milliseconds: 700));
      expect(breathes(), isFalse);
      await tester.pump(const Duration(milliseconds: 500));
      expect(breathes(), isTrue);
    });

    testWidgets('whoever comes back is told that the chats are coming',
        (tester) async {
      await open(
        tester,
        ListRepository(chats: [])
          ..loading = true
          ..arrived = const Arrival(),
      );
      expect(find.byType(RestoringList), findsOneWidget);
      expect(
        find.descendant(
            of: find.byType(RestoringList), matching: find.byType(ChatListSkeleton)),
        findsOneWidget,
      );
    });

    testWidgets('a newcomer waits under the skeleton', (tester) async {
      await open(
        tester,
        ListRepository(chats: [])
          ..loading = true
          ..arrived = const Arrival(newcomer: true),
      );
      expect(find.byType(RestoringList), findsNothing);
      expect(find.byType(ChatListSkeleton), findsOneWidget);
    });

    testWidgets('no chats at all is the first list', (tester) async {
      await open(tester, ListRepository(chats: []));
      expect(find.byType(FirstList), findsOneWidget);
    });

    testWidgets('all put aside is said, with the way to them', (tester) async {
      await open(
        tester,
        ListRepository(chats: [summary('a', archived: true)]),
      );
      expect(find.text(ru.t('conversations.all_archived_title')), findsOneWidget);
      expect(find.text(ru.t('conversations.all_archived_body')), findsOneWidget);
      expect(find.text(ru.t('conversations.archive')), findsOneWidget);
      // One button for one action.
      expect(find.text(ru.t('conversations.new_chat')), findsOneWidget);
      expect(find.byType(SakinaFab), findsNothing);
    });
  });

  testWidgets('the archive stands on top with the number of its unread chats',
      (tester) async {
    final repository = ListRepository(chats: [summary('a')]);
    await open(tester, repository);
    expect(find.text(ru.t('conversations.archive')), findsNothing);

    repository.chats = [
      summary('a'),
      summary('b', archived: true, unread: 7),
      summary('c', archived: true, unread: 1),
      summary('d', archived: true),
    ];
    repository.change();
    await tester.pump();
    expect(find.text(ru.t('conversations.archive')), findsOneWidget);
    expect(tester.widget<UnreadBadge>(find.byType(UnreadBadge)).count, 2);
    expect(
      tester.getTopLeft(find.text(ru.t('conversations.archive'))).dy,
      lessThan(tester.getTopLeft(find.byType(ListChatRow)).dy),
    );
    expect(order(tester), ['a']);
  });

  testWidgets('the list ends with room for the bar that covers its foot',
      (tester) async {
    final repository = ListRepository(chats: [
      for (var i = 0; i < 20; i += 1)
        summary('c$i', title: 'Чат $i', last: said('c$i', 'x', minute: -i)),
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

    expect(
      tester.widget<CustomScrollView>(find.byType(CustomScrollView)).primary,
      isTrue,
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(rowOf('c19')).dy, lessThan(800 - 90));
  });

  testWidgets('a name of one emoji keeps it whole', (tester) async {
    await open(
      tester,
      ListRepository(chats: [summary('a', title: '👨‍👩‍👧')]),
    );
    // In the face and as the name.
    expect(find.text('👨‍👩‍👧'), findsNWidgets(2));
  });

  testWidgets('the page is not painted again under the menu of a row',
      (tester) async {
    await open(
      tester,
      ListRepository(chats: [summary('Оила'), summary('Оча')]),
    );
    await tester.longPress(rowOf('Оила'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    final painted = <RenderObject>{};
    debugOnProfilePaint = painted.add;
    for (var i = 0; i < 8; i += 1) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    debugOnProfilePaint = null;
    expect(painted, isNotEmpty);
    expect(
      painted,
      isNot(contains(tester.renderObject(find.text(ru.t('kit.tab.chats')).first))),
    );
    await tester.pumpAndSettle();
  });

  group('the order', () {
    testWidgets('pinned first, then by the last message or what was typed',
        (tester) async {
      final repository = ListRepository(chats: [
        summary('old', last: said('old', 'a', minute: 1)),
        summary('new', last: said('new', 'b', minute: 9)),
        summary('pin', pinned: true, last: said('pin', 'c', minute: 0)),
        summary('typed', last: said('typed', 'd', minute: 2)),
      ]);
      await open(tester, repository);
      expect(order(tester), ['pin', 'new', 'typed', 'old']);

      repository.drafts['old'] =
          Draft(text: 'e', at: noon.add(const Duration(minutes: 20)));
      repository.change();
      await tester.pumpAndSettle();
      expect(order(tester), ['pin', 'old', 'new', 'typed']);
    });

    testWidgets('no row changes places under a finger', (tester) async {
      final repository = ListRepository(chats: [
        summary('a', last: said('a', 'x', minute: 5)),
        summary('b', last: said('b', 'y', minute: 1)),
      ]);
      await open(tester, repository);
      final finger = await tester.startGesture(tester.getCenter(rowOf('a')));
      await tester.pump();

      repository.replace(summary('b', last: said('b', 'z', minute: 9)));
      await tester.pumpAndSettle();
      expect(order(tester), ['a', 'b']);
      // What it says is new all the same.
      expect(spanStarting(tester, 'z'), isNotNull);

      await finger.cancel();
      await tester.pumpAndSettle();
      expect(order(tester), ['b', 'a']);
    });

    testWidgets('a row that goes up only moves: nothing is built on the way',
        (tester) async {
      final repository = ListRepository(chats: [
        summary('a', last: said('a', 'x', minute: 5)),
        summary('b', last: said('b', 'y', minute: 1)),
      ]);
      await open(tester, repository);
      final below = tester.getTopLeft(rowOf('b')).dy;

      repository.replace(summary('b', last: said('b', 'z', minute: 9)));
      await tester.pump();
      // It sets out from where it was.
      expect(tester.getTopLeft(rowOf('b')).dy, closeTo(below, 1));
      final built = await builds(() async {
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pump(const Duration(milliseconds: 60));
      });
      expect(built[ListChatRow], isNull);
      expect(built[ChatRowBody], isNull);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(rowOf('b')).dy, lessThan(below));
    });
  });

  testWidgets('a message that comes builds its own row and no other',
      (tester) async {
    final repository = ListRepository(chats: [
      for (var i = 0; i < 8; i += 1)
        summary('c$i', last: said('c$i', 'x', minute: -i)),
    ]);
    await open(tester, repository);

    final built = await builds(() async {
      repository.replace(
        summary('c0', unread: 1, last: said('c0', 'салом', minute: 1, seq: 2)),
      );
      await tester.pump();
    });
    expect(built[ListChatRow], 1);
    expect(built[ChatRowBody], 1);
    await tester.pumpAndSettle();
  });

  testWidgets('a change of language reaches the words a row keeps',
      (tester) async {
    final repository =
        ListRepository(chats: [summary('a', last: said('a', 'x'))]);
    final scope = await open(tester, repository);
    expect(find.text(ru.t('conversations.to_archive')), findsOneWidget);

    await tester.pumpWidget(frame(ChatsPage(scope: scope), language: 'tg'));
    await tester.pumpAndSettle();
    expect(find.text(words('tg').t('conversations.to_archive')), findsOneWidget);
    expect(find.text(ru.t('conversations.to_archive')), findsNothing);
  });

  testWidgets('Back is free again when the last chosen chat has left',
      (tester) async {
    final repository = ListRepository(chats: [summary('a'), summary('b')]);
    await open(tester, repository);
    await tester.longPress(rowOf('a'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(ru.t('conversations.pick_more')));
    await tester.pumpAndSettle();
    bool free() => (tester.widget(find.descendant(
          of: find.byType(ChatsPage),
          matching: find.byWidgetPredicate((widget) => widget is PopScope),
        )) as PopScope)
            .canPop;
    expect(free(), isFalse);

    repository.chats = [summary('b')];
    repository.change();
    await tester.pumpAndSettle();
    expect(free(), isTrue);
  });

  testWidgets('a thousand chats build only the rows near the screen',
      (tester) async {
    await open(
      tester,
      ListRepository(chats: [
        for (var i = 0; i < 1000; i += 1)
          summary('c$i', last: said('c$i', 'x', minute: -i)),
      ]),
    );
    expect(find.byType(ListChatRow, skipOffstage: false).evaluate().length,
        lessThan(30));
  });

  group('what a row says', () {
    testWidgets('what was typed and not sent, in the colour of loss',
        (tester) async {
      final repository = ListRepository(
        chats: [summary('a', last: said('a', 'x'))],
      );
      repository.drafts['a'] = Draft(text: 'ман меоям', at: noon);
      await open(tester, repository);

      final who = spanStarting(tester, '${ru.t('conversations.draft')}:')!;
      final context = tester.element(find.byType(ListChatRow));
      expect(who.style!.color, SakinaPalette.of(context).lossInk);
      expect(spanStarting(tester, 'ман меоям'), isNotNull);
    });

    testWidgets('a message that was not sent has its sign and says so',
        (tester) async {
      await open(
        tester,
        ListRepository(chats: [
          summary('a',
              last: said('a', 'x', from: 'me', state: MessageState.failed)),
        ]),
      );
      expect(find.byIcon(SakinaIcons.failed), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(ru.t('kit.not_sent'))), findsOneWidget);
    });

    testWidgets('the ticks of an own last message', (tester) async {
      final repository = ListRepository(chats: [
        summary('wait',
            last: said('wait', 'x', from: 'me', state: MessageState.pending)),
        summary('sent', last: said('sent', 'x', from: 'me', seq: 3)),
        summary('read',
            othersReadUpToSeq: 3, last: said('read', 'x', from: 'me', seq: 3)),
        summary('theirs', last: said('theirs', 'x', from: 'u-theirs')),
      ]);
      await open(tester, repository);

      Finder of(String id, IconData icon) =>
          find.descendant(of: rowOf(id), matching: find.byIcon(icon));
      expect(of('wait', SakinaIcons.waiting), findsOneWidget);
      expect(of('sent', SakinaIcons.sent), findsOneWidget);
      expect(of('read', SakinaIcons.readTicks), findsOneWidget);
      for (final icon in [
        SakinaIcons.waiting,
        SakinaIcons.sent,
        SakinaIcons.readTicks,
      ]) {
        expect(of('theirs', icon), findsNothing);
      }
    });

    for (final scale in [1.0, 1.5]) {
      testWidgets('its signs stand in the middle of the words beside them, at $scale',
          (tester) async {
        final repository = ListRepository(chats: [
          summary('a',
              title: 'Гульнора',
              muted: true,
              othersReadUpToSeq: 3,
              last: said('a', 'x', from: 'me', seq: 3)),
        ]);
        await open(tester, repository, textScale: scale);
        Rect of(Finder what) =>
            tester.getRect(find.descendant(of: rowOf('a'), matching: what).first);
        final ticks = of(find.byIcon(SakinaIcons.readTicks));
        final time = of(find.textContaining(RegExp(r'\d[:.]\d')));
        expect(ticks.center.dy, closeTo(time.center.dy, 1));
        final name = of(find.text('Гульнора'));
        final line = name.top + 22 * scale / 2;
        expect(of(find.byIcon(SakinaIcons.mute)).center.dy, closeTo(line, 1));
      });
    }

    testWidgets('a photo, a voice, a deleted message', (tester) async {
      await open(
        tester,
        ListRepository(chats: [
          summary('photo',
              last: said('photo', '',
                  payload: {'type': 'media', 'kind': 'image', 'key': 'k'})),
          summary('voice',
              last: said('voice', '',
                  payload: {'type': 'voice', 'key': 'k', 'duration_ms': 7000})),
          summary('gone', last: said('gone', 'тайна', deleted: true)),
        ]),
      );
      Finder of(String id, IconData icon) =>
          find.descendant(of: rowOf(id), matching: find.byIcon(icon));
      expect(of('photo', SakinaIcons.photo), findsOneWidget);
      expect(spanStarting(tester, ru.t('kit.photo')), isNotNull);
      expect(of('voice', SakinaIcons.mic), findsOneWidget);
      expect(spanStarting(tester, ru.t('kit.voice')), isNotNull);
      expect(spanStarting(tester, ru.t('conversations.message_deleted')),
          isNotNull);
      expect(spanStarting(tester, 'тайна'), isNull);
    });

    testWidgets('muted and pinned', (tester) async {
      await open(
        tester,
        ListRepository(chats: [
          summary('a',
              muted: true, pinned: true, unread: 3, last: said('a', 'x')),
        ]),
      );
      expect(find.byIcon(SakinaIcons.mute), findsOneWidget);
      expect(find.byIcon(SakinaIcons.pinned), findsOneWidget);
      expect(tester.widget<UnreadBadge>(find.byType(UnreadBadge)).quiet, isTrue);
      // The sign stands right after the name.
      final name = tester.getRect(
          find.descendant(of: find.byType(ListChatRow), matching: find.text('a')));
      expect(tester.getTopLeft(find.byIcon(SakinaIcons.mute)).dx,
          closeTo(name.right + 4, 1));
    });

    for (final scale in [1.0, 1.5]) {
      testWidgets('somebody typing is words only, and the row is no higher, '
          'at $scale', (tester) async {
        final repository = ListRepository(chats: [
          summary('a',
              unread: 2,
              last: said('a', 'Салом, очаҷон, имрӯз бозор меравӣ?')),
        ]);
        await open(tester, repository, size: const Size(320, 640), textScale: scale);
        final height = tester.getSize(find.byType(ListChatRow)).height;

        repository.typing['a'] = ['u-a'];
        repository.change();
        await tester.pump();
        expect(find.text(ru.t('typing')), findsOneWidget);
        expect(tester.getSize(find.byType(ListChatRow)).height, height);
        expect(find.bySemanticsLabel(RegExp(ru.t('typing'))), findsOneWidget);
      });
    }

    testWidgets('a row is 72 high', (tester) async {
      await open(
        tester,
        ListRepository(chats: [summary('a', last: said('a', 'x'))]),
      );
      expect(tester.getSize(find.byType(ListChatRow)).height, 72);
      expect(tester.getSize(find.byType(SakinaFace)), const Size(52, 52));
    });

    testWidgets('it is one sentence, and the menu is spoken', (tester) async {
      final semantics = tester.ensureSemantics();
      await open(
        tester,
        ListRepository(chats: [
          summary('room',
              kind: 'group',
              title: 'Оила',
              unread: 2,
              muted: true,
              pinned: true,
              last: said('room', 'салом', from: 'u1')),
        ]),
      );

      final node = tester.getSemantics(find.byType(SakinaPress).at(
          find.byType(SakinaPress).evaluate().toList().indexWhere((e) =>
              e.findAncestorWidgetOfExactType<ListChatRow>() != null)));
      expect(
        node.label,
        'Оила, ${ru.t('kit.unread', {'n': 2})}, Нозанин: салом, '
        '${node.label.split(', ')[3]}, ${ru.t('kit.muted')}, '
        '${ru.t('kit.pinned')}',
      );
      final spoken = [
        for (final id
            in node.getSemanticsData().customSemanticsActionIds ?? const <int>[])
          CustomSemanticsAction.getAction(id)!.label,
      ];
      expect(
        spoken,
        unorderedEquals([
          ru.t('conversations.unpin'),
          ru.t('conversations.unmute'),
          ru.t('conversations.mark_read'),
          ru.t('conversations.to_archive'),
          ru.t('conversations.pick_more'),
          ru.t('conversations.leave_group'),
        ]),
      );
      semantics.dispose();
    });
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('320 wide in Tajik at 1.5 on ${platform.name}: nothing runs '
        'over and every target is 48', (tester) async {
      final repository = ListRepository(chats: [
        summary('a',
            title: 'Маҳаллаи Гулистони навини шаҳри Хуҷанд',
            kind: 'group',
            muted: true,
            pinned: true,
            unread: 1200,
            last: said('a', 'Суханҳои дароз дар бораи об ва барқ', from: 'u1')),
        summary('b', archived: true, unread: 4),
        summary('c', last: said('c', 'x', from: 'me', seq: 2)),
      ]);
      repository.drafts['c'] =
          Draft(text: 'Ман ҳам меоям, соати чанд?', at: noon);
      await open(tester, repository,
          size: const Size(320, 640),
          textScale: 1.5,
          language: 'tg',
          platform: platform);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      for (final element in find.byType(SakinaPress).evaluate()) {
        final size = element.size!;
        expect(size.height, greaterThanOrEqualTo(48), reason: '$element');
      }
    });
  }
}
