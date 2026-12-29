import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/indicators.dart';
import 'package:sakina/src/ui/shell.dart';
import 'package:sakina/src/ui/tab_bar.dart';

import 'support.dart';

final _bar = find.byType(SakinaTabBar);
final _targets = find.descendant(of: _bar, matching: find.byType(InkWell));

Future<FakeRepository> _shell(
  WidgetTester tester, {
  double width = 360,
  double height = 700,
  double bottom = 0,
  TargetPlatform platform = android,
  Locale locale = const Locale('ru'),
  double? textSize,
  bool day = false,
  FakeRepository? repository,
}) async {
  screen(tester, width, height: height, bottom: bottom);
  repository ??= FakeRepository([for (var i = 0; i < 40; i += 1) chat(i)]);
  addTearDown(repository.dispose);
  await tester.pumpWidget(app(
    SakinaShell(scope: scope(repository)),
    platform: platform,
    locale: locale,
    textSize: textSize,
    day: day,
  ));
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  setUpAll(loadFonts);

  for (final platform in [android, iPhone]) {
    for (final width in widths) {
      for (final turned in [false, true]) {
        testWidgets(
            'in Tajik with text at 1.5 it fits, ${platform.name}, $width'
            '${turned ? ' turned' : ''}', (tester) async {
          // Turned, the narrow side is the height.
          await _shell(
            tester,
            width: turned ? width * 1.9 : width,
            height: turned ? width : width * 1.9,
            platform: platform,
            locale: const Locale('tg'),
            textSize: 1.5,
            repository: FakeRepository([
              for (var i = 0; i < 120; i += 1) chat(i, unread: 2),
            ]),
          );
          expect(tester.takeException(), isNull);
          expect(_targets, findsNWidgets(2));
          for (var i = 0; i < 2; i += 1) {
            final size = tester.getSize(_targets.at(i));
            expect(size.width, greaterThanOrEqualTo(48));
            expect(size.height, greaterThanOrEqualTo(48));
          }
          for (final word in tester.renderObjectList<RenderParagraph>(
            find.descendant(of: _bar, matching: find.byType(RichText)),
          )) {
            expect(word.didExceedMaxLines, isFalse, reason: '${word.text}');
          }
          final bar = tester.getRect(_bar);
          expect(bar.bottom, turned ? width : width * 1.9);
        });
      }
    }
  }

  testWidgets("Android's bar is 64 high, 60 on a narrow or a low screen",
      (tester) async {
    for (final (width, height, high) in [
      (393.0, 852.0, 64.0),
      (344.0, 700.0, 64.0),
      (343.0, 700.0, 60.0),
      (320.0, 568.0, 60.0),
      (852.0, 480.0, 60.0),
      (852.0, 481.0, 64.0),
      (834.0, 1194.0, 64.0),
    ]) {
      await _shell(tester, width: width, height: height, bottom: 24);
      expect(tester.getSize(_bar), Size(width, high + 24), reason: '$width x $height');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets("the iPhone's bar floats where the design has it", (tester) async {
    for (final (width, height, bottom, glass) in [
      (390.0, 844.0, 34.0, const Rect.fromLTWH(63, 760, 264, 60)),
      (375.0, 667.0, 0.0, const Rect.fromLTWH(55.5, 595, 264, 60)),
      (320.0, 568.0, 0.0, const Rect.fromLTWH(28, 496, 264, 60)),
      (844.0, 390.0, 21.0, const Rect.fromLTWH(290, 330, 264, 48)),
    ]) {
      await _shell(
        tester,
        width: width,
        height: height,
        bottom: bottom,
        platform: iPhone,
      );
      final seen = tester.getRect(find.byKey(const ValueKey('glass')));
      expect(seen, glass, reason: '$width x $height');
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final platform in [android, iPhone]) {
    testWidgets('it says what is chosen and what waits, ${platform.name}',
        (tester) async {
      final handle = tester.ensureSemantics();
      final repository = await _shell(
        tester,
        platform: platform,
        repository: FakeRepository([
          chat(1, unread: 3),
          chat(2, unread: 1),
          chat(3, unread: 7, muted: true),
          chat(4, unread: 2, archived: true),
          chat(5),
        ]),
      );
      SemanticsData said(String word) =>
          find.semantics.byLabel(RegExp('^$word')).evaluate()
              .map((node) => node.getSemanticsData())
              .singleWhere((data) => data.role == SemanticsRole.tab);

      expect(said('Чаты').label, 'Чаты. Непрочитанных чатов: 2');
      expect(said('Чаты').flagsCollection.isSelected, Tristate.isTrue);
      expect(said('Чаты').hasAction(SemanticsAction.tap), isTrue);
      expect(said('Профиль').label, 'Профиль');
      expect(said('Профиль').flagsCollection.isSelected, Tristate.isFalse);
      expect(
        tester
            .widget<UnreadBadge>(find.descendant(
              of: find.ancestor(of: find.text('Чаты').last, matching: find.byType(InkWell)),
              matching: find.byType(UnreadBadge),
            ))
            .count,
        2,
      );

      repository.chats = [chat(1), chat(2)];
      await tester.pump();
      expect(said('Чаты').label, 'Чаты');
      handle.dispose();
    });

    testWidgets('a keyboard goes through it and the ring is seen, '
        '${platform.name}', (tester) async {
      await _shell(
        tester,
        platform: platform,
        repository: FakeRepository([chat(1), chat(2)]),
      );
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(() => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic);
      bool on(int index) =>
          Focus.of(tester.element(find
                  .descendant(of: _targets.at(index), matching: find.byType(Icon))
                  .first))
              .hasPrimaryFocus;
      for (var i = 0; i < 60 && !on(0); i += 1) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(on(0), isTrue);
      expect(find.byType(SakinaFocusRing), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(on(1), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tester.widget<SakinaTabBar>(_bar).current, 1);
    });
  }

  testWidgets('its words stop growing at 1.2', (tester) async {
    double high() => tester
        .getSize(find.descendant(of: _bar, matching: find.text('Профиль')))
        .height;

    await _shell(tester);
    final plain = high();
    await tester.pumpWidget(const SizedBox());
    await _shell(tester, textSize: 1.5);
    expect(high(), moreOrLessEquals(plain * 1.2, epsilon: 1));
  });

  testWidgets('what is under the current tab travels with the strip',
      (tester) async {
    for (final platform in [android, iPhone]) {
      await _shell(tester, platform: platform);
      await tester.tap(find.descendant(of: _bar, matching: find.text('Профиль')));
      await tester.pump();
      await tester.pump(ms(100));
      final bar = tester.widget<SakinaTabBar>(_bar);
      expect(bar.position.value, inExclusiveRange(.1, .95));
      await tester.pumpAndSettle();
      expect(bar.position.value, 1);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the small bar is one button that a finger can hit',
      (tester) async {
    await _shell(tester, platform: iPhone, width: 390, height: 844, bottom: 34);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    final glass = tester.getRect(find.byKey(const ValueKey('glass')));
    expect(glass, const Rect.fromLTWH(16, 768, 60, 52));
    // Every tab is still there for a screen reader.
    expect(_targets, findsNWidgets(2));
  });
}
