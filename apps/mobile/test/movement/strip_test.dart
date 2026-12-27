import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show debugPrintLayouts;
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/ui/sections/chats/chat_list_screen.dart';
import 'package:sakina/src/ui/sections/profile/profile_screen.dart';
import 'package:sakina/src/ui/sections/sections.dart';
import 'package:sakina/src/ui/shell.dart';
import 'package:sakina/src/ui/tab_bar.dart';

import 'support.dart';

final _chats = find.byType(ChatListScreen, skipOffstage: false);
final _profile = find.byType(ProfileScreen, skipOffstage: false);

double _x(WidgetTester tester, Finder section) => tester.getTopLeft(section).dx;

Finder _tab(String word) => find.descendant(
      of: find.byType(SakinaTabBar),
      matching: find.text(word),
    );

ScrollPosition _list(WidgetTester tester, Finder section) => tester
    .state<ScrollableState>(find
        .descendant(
          of: section,
          matching: find.byType(Scrollable, skipOffstage: false),
          skipOffstage: false,
        )
        .first)
    .position;

int _current(WidgetTester tester) =>
    tester.widget<SakinaTabBar>(find.byType(SakinaTabBar)).current;

Future<FakeRepository> _shell(
  WidgetTester tester, {
  double width = 360,
  double height = 700,
  TargetPlatform platform = android,
  int chats = 40,
  TextDirection direction = TextDirection.ltr,
}) async {
  screen(tester, width, height: height);
  final repository = FakeRepository([for (var i = 0; i < chats; i += 1) chat(i)]);
  addTearDown(repository.dispose);
  await tester.pumpWidget(app(
    SakinaShell(scope: scope(repository)),
    platform: platform,
    direction: direction,
  ));
  await tester.pumpAndSettle();
  return repository;
}

double _curve(double t) => SakinaMotion.stripCurve.transform(t);

void main() {
  for (final width in widths) {
    testWidgets('the strip moves one section in 280 ms, $width wide',
        (tester) async {
      await _shell(tester, width: width);
      expect(_x(tester, _chats), 0);
      expect(_x(tester, _profile), width);
      final bar = tester.getRect(find.byType(SakinaTabBar));

      await tester.tap(_tab('Профиль'));
      await tester.pump();
      for (var time = 0; time < 280; time += 70) {
        final at = _curve(time / 280);
        expect(_x(tester, _chats), moreOrLessEquals(-at * width, epsilon: width * .01));
        expect(
          _x(tester, _profile) - _x(tester, _chats),
          moreOrLessEquals(width, epsilon: .01),
          reason: 'side by side all the way',
        );
        expect(tester.getRect(find.byType(SakinaTabBar)), bar);
        await tester.pump(ms(70));
      }
      expect(_x(tester, _profile), 0);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });
  }

  testWidgets('it moves the other way where words go from right to left',
      (tester) async {
    await _shell(tester, direction: TextDirection.rtl);
    expect(_x(tester, _profile), -360);
    await tester.tap(_tab('Профиль'));
    await tester.pumpAndSettle();
    expect(_x(tester, _chats), 360);
  });

  testWidgets('turned round at 40% it goes back from where it is',
      (tester) async {
    await _shell(tester);
    await tester.tap(_tab('Профиль'));
    await tester.pump();
    var time = 0;
    while (_x(tester, _chats) > -.4 * 360) {
      await tester.pump(ms(4));
      time += 4;
    }
    expect(time, lessThan(280));
    final at = _x(tester, _chats);

    await tester.tap(_tab('Чаты'));
    await tester.pump();
    expect(_x(tester, _chats), moreOrLessEquals(at, epsilon: .01));
    var last = at;
    for (var i = 0; i < 16; i += 1) {
      await tester.pump(ms(8));
      final now = _x(tester, _chats);
      expect(now, greaterThanOrEqualTo(last - .01));
      expect(now - last, lessThan(60), reason: 'no jump');
      last = now;
    }
    await tester.pumpAndSettle();
    expect(_x(tester, _chats), 0);
    expect(_current(tester), 0);
  });

  testWidgets('both sections keep the place they were left at', (tester) async {
    await _shell(tester, width: 640, height: 320);
    _list(tester, _chats).jumpTo(500);
    await tester.pumpAndSettle();
    await tester.tap(_tab('Профиль'));
    await tester.pumpAndSettle();
    expect(_list(tester, _profile).maxScrollExtent, greaterThan(60));
    _list(tester, _profile).jumpTo(60);
    await tester.pumpAndSettle();

    await tester.tap(_tab('Чаты'));
    await tester.pumpAndSettle();
    expect(_list(tester, _chats).pixels, 500);
    await tester.tap(_tab('Профиль'));
    await tester.pumpAndSettle();
    expect(_list(tester, _profile).pixels, 60);
  });

  testWidgets('a tap on the tab one is in goes to the top of its list only',
      (tester) async {
    await _shell(tester, width: 640, height: 320);
    _list(tester, _chats).jumpTo(1800);
    await tester.pumpAndSettle();
    await tester.tap(_tab('Профиль'));
    await tester.pumpAndSettle();
    _list(tester, _profile).jumpTo(60);
    await tester.pumpAndSettle();
    await tester.tap(_tab('Профиль'));
    await tester.pumpAndSettle();
    expect(_list(tester, _profile).pixels, 0);
    expect(_list(tester, _chats).pixels, 1800);

    await tester.tap(_tab('Чаты'));
    await tester.pumpAndSettle();
    await tester.tap(_tab('Чаты'));
    await tester.pump();
    await tester.pump(ms(80));
    expect(_list(tester, _chats).pixels, inExclusiveRange(0, 1800));
    await tester.pumpAndSettle();
    expect(_list(tester, _chats).pixels, 0);
    expect(_x(tester, _chats), 0);
  });

  testWidgets('the second section is there before anybody moves to it',
      (tester) async {
    screen(tester, 360, height: 700);
    final repository = FakeRepository([chat(1)]);
    addTearDown(repository.dispose);
    await tester.pumpWidget(app(SakinaShell(scope: scope(repository))));
    expect(_chats, findsOneWidget);
    expect(_profile, findsNothing, reason: 'the first frame is the first section');
    await tester.pump();
    expect(_profile, findsOneWidget);
  });

  testWidgets('out of sight a section is not read out, does not tick and '
      'takes no focus', (tester) async {
    final handle = tester.ensureSemantics();
    await _shell(tester);
    bool ticks(Finder section) => TickerMode.valuesOf(tester.element(section)).enabled;
    // Its own title, beside the word on the tab.
    int said(String word) => find.semantics.byLabel(word).evaluate().length;

    expect(ticks(_chats), isTrue);
    expect(ticks(_profile), isFalse);
    expect(said('Язык'), 0);
    await tester.tap(_tab('Профиль'));
    await tester.pump();
    await tester.pump(ms(100));
    expect(ticks(_chats), isTrue);
    expect(ticks(_profile), isTrue);
    await tester.pumpAndSettle();
    expect(ticks(_chats), isFalse);
    expect(ticks(_profile), isTrue);
    expect(find.semantics.byLabel(RegExp('Чат 1')).evaluate(), isEmpty);
    expect(
      tester
          .widgetList<ExcludeFocus>(find.ancestor(
            of: _chats,
            matching: find.byType(ExcludeFocus, skipOffstage: false),
          ))
          .any((w) => w.excluding),
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('Back goes to Chats first and then to the system', (tester) async {
    await _shell(tester);
    await tester.tap(_tab('Профиль'));
    await tester.pumpAndSettle();
    expect(
      ModalRoute.of(tester.element(find.byType(SakinaTabBar)))!.popDisposition,
      RoutePopDisposition.doNotPop,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_current(tester), 0);
    expect(_x(tester, _chats), 0);
    expect(
      ModalRoute.of(tester.element(find.byType(SakinaTabBar)))!.popDisposition,
      RoutePopDisposition.bubble,
    );
  });

  group('Calls and Explore', () {
    test('are in the code and not on the strip', () {
      expect(sakinaSections.map((s) => s.id), ['chats', 'profile']);
      expect(closedSections.map((s) => s.id), ['calls', 'explore']);
    });

    for (final platform in [android, iPhone]) {
      testWidgets('are opened by nothing, ${platform.name}', (tester) async {
        await _shell(tester, platform: platform);
        expect(find.text('Звонки', skipOffstage: false), findsNothing);
        expect(find.text('Обзор', skipOffstage: false), findsNothing);
        // A finger across the sections or the bar moves nothing.
        for (final y in [300.0, 690.0]) {
          for (final way in [-300.0, 300.0]) {
            await tester.dragFrom(Offset(180 - way / 2.2, y), Offset(way, 0));
            await tester.pumpAndSettle();
            expect(_x(tester, _chats), 0);
          }
        }
      });
    }
  });

  testWidgets('no section is built or laid out while the strip moves, and none '
      'has a layer that fades or filters it', (tester) async {
    await _shell(tester);
    await tester.tap(_tab('Профиль'));

    final built = <String>[];
    final laidOut = <String>[];
    final print = debugPrint;
    // The frame of the tap: the bar has another current tab, the strip has not
    // moved.
    await tester.pump();
    debugOnRebuildDirtyWidget = (element, _) {
      var inside = false;
      element.visitAncestorElements((above) {
        inside = above.widget is ChatListScreen || above.widget is ProfileScreen;
        return !inside;
      });
      if (inside) built.add('${element.widget}');
    };
    debugPrintLayouts = true;
    debugPrint = (message, {wrapWidth}) => laidOut.add('$message');
    try {
      for (var time = 0; time < 280; time += 8) {
        await tester.pump(ms(8));
        for (final section in [_chats, _profile]) {
          expect(layersOver(tester, section), isEmpty);
        }
      }
    } finally {
      debugPrint = print;
      debugPrintLayouts = false;
      debugOnRebuildDirtyWidget = null;
    }
    expect(_x(tester, _profile), 0);
    expect(built, isEmpty);
    expect(laidOut, isEmpty);
  });

  group('the iPhone bar makes room', () {
    ValueNotifier<bool> small(WidgetTester tester) =>
        tester.widget<SakinaTabBar>(find.byType(SakinaTabBar)).small
            as ValueNotifier<bool>;

    testWidgets('after 24 px of reading on, and is back after 12', (tester) async {
      await _shell(tester, platform: iPhone);
      final finger = await tester.startGesture(const Offset(180, 500));
      await finger.moveBy(const Offset(0, -20));
      await finger.moveBy(const Offset(0, -5));
      await finger.moveBy(const Offset(0, -15));
      await tester.pump();
      expect(_list(tester, _chats).pixels, inExclusiveRange(8, 24));
      expect(small(tester).value, isFalse);
      await finger.moveBy(const Offset(0, -40));
      await tester.pump();
      expect(small(tester).value, isTrue);
      await finger.moveBy(const Offset(0, 8));
      await tester.pump();
      expect(small(tester).value, isTrue);
      await finger.moveBy(const Offset(0, 8));
      await tester.pump();
      expect(small(tester).value, isFalse);
      await finger.moveBy(const Offset(0, -40));
      await tester.pump();
      expect(small(tester).value, isTrue);
      await finger.moveBy(const Offset(0, 200));
      await tester.pump();
      expect(small(tester).value, isFalse);
      await finger.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the first tap brings it back and changes nothing',
        (tester) async {
      await _shell(tester, platform: iPhone);
      await tester.drag(_chats, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(small(tester).value, isTrue);
      final at = _list(tester, _chats).pixels;
      final bar = tester.getRect(find.byType(SakinaTabBar));
      await tester.tapAt(Offset(16 + 30, bar.top + 30));
      await tester.pumpAndSettle();
      expect(small(tester).value, isFalse);
      expect(_current(tester), 0);
      expect(_list(tester, _chats).pixels, at);
      await tester.tap(_tab('Профиль'));
      await tester.pumpAndSettle();
      expect(_current(tester), 1);
    });

    testWidgets('never over a list that has hardly anything to scroll',
        (tester) async {
      await _shell(tester, platform: iPhone, chats: 3);
      await tester.drag(_chats, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(small(tester).value, isFalse);
    });
  });

  testWidgets('a section knows how much of it the bar covers', (tester) async {
    await _shell(tester);
    var media = MediaQuery.of(tester.element(_chats));
    expect(media.padding.bottom, 0);
    expect(media.viewPadding.bottom, 0);
    expect(tester.getRect(_chats).bottom, 700 - 64);
    await tester.pumpWidget(const SizedBox());

    screen(tester, 390, height: 844, bottom: 34);
    final repository = FakeRepository([chat(1)]);
    addTearDown(repository.dispose);
    await tester.pumpWidget(app(
      SakinaShell(scope: scope(repository)),
      platform: iPhone,
    ));
    await tester.pumpAndSettle();
    media = MediaQuery.of(tester.element(_chats));
    expect(media.padding.bottom, 60 + 24);
    expect(media.viewPadding.bottom, 60 + 24);
    expect(tester.getRect(_chats).bottom, 844);
  });
}
