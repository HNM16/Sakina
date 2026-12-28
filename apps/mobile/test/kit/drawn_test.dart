import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/field.dart';
import 'package:sakina/src/ui/glass.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/notice.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/sections/chats/people/people_parts.dart';
import 'package:sakina/src/ui/sheet.dart';

import 'support.dart';

const _title = SakinaTitle('Чаты');
const _page = SakinaPage(title: _title, slivers: []);

/// Where things stand on a small phone and with large words, as they are drawn.
void main() {
  setUpAll(loadFonts);

  Rect paperRound(WidgetTester tester, Finder inside) => tester.getRect(
        find
            .ancestor(
              of: inside,
              matching: find.byWidgetPredicate(
                (w) => w is Material && w.clipBehavior == Clip.antiAlias,
              ),
            )
            .first,
      );

  group('a sheet of an iPhone', () {
    const inside = ValueKey('inside');

    Future<ValueNotifier<double>> open(
      WidgetTester tester,
      double height, {
      TargetPlatform platform = iPhone,
    }) async {
      final high = ValueNotifier<double>(height);
      addTearDown(high.dispose);
      phone(tester, 390, height: 800, bottom: 34);
      await tester.pumpWidget(app(_page, platform: platform));
      unawaited(showSakinaSheet<void>(
        tester.element(find.byType(SakinaPage)),
        builder: (_) => ValueListenableBuilder(
          valueListenable: high,
          builder: (_, height, __) => SizedBox(key: inside, height: height),
        ),
      ));
      await tester.pumpAndSettle();
      return high;
    }

    testWidgets('floats 8 from the edges while it is not high', (tester) async {
      await open(tester, 480);
      final paper = paperRound(tester, find.byKey(inside));
      expect(paper.left, 8);
      expect(paper.right, 382);
      expect(paper.bottom, 792);
    });

    testWidgets('meets the edges when it takes more than 72 of 100 of the screen',
        (tester) async {
      await open(tester, 600);
      final paper = paperRound(tester, find.byKey(inside));
      expect(paper.left, 0);
      expect(paper.right, 390);
      expect(paper.bottom, 800);
      // What is in it ends over the line of the phone.
      expect(tester.getRect(find.byKey(inside)).bottom, lessThanOrEqualTo(766));
    });

    testWidgets('meets them too when it grows, and stays there', (tester) async {
      final high = await open(tester, 300);
      expect(paperRound(tester, find.byKey(inside)).bottom, 792);
      high.value = 640;
      await tester.pumpAndSettle();
      expect(paperRound(tester, find.byKey(inside)).bottom, 800);
      high.value = 300;
      await tester.pumpAndSettle();
      expect(paperRound(tester, find.byKey(inside)).bottom, 800);
    });

    testWidgets('stands where it will stay before any of it is in sight',
        (tester) async {
      phone(tester, 390, height: 800, bottom: 34);
      await tester.pumpWidget(app(_page, platform: iPhone));
      unawaited(showSakinaSheet<void>(
        tester.element(find.byType(SakinaPage)),
        builder: (_) => const SizedBox(key: inside, height: 600),
      ));
      await tester.pump();
      await tester.pump();
      while (tester.binding.hasScheduledFrame) {
        final paper = paperRound(tester, find.byKey(inside));
        if (paper.top < 800) expect(paper.width, 390);
        await tester.pump(const Duration(milliseconds: 8));
      }
    });

    testWidgets('a question that is answered with buttons has no cross',
        (tester) async {
      phone(tester, 390, height: 800);
      await tester.pumpWidget(app(_page, platform: iPhone));
      for (final cross in [true, false]) {
        unawaited(showSakinaSheet<void>(
          tester.element(find.byType(SakinaPage)),
          title: 'Сообщать, когда ответят?',
          cross: cross,
          builder: (_) => const SizedBox(height: 100),
        ));
        await tester.pumpAndSettle();
        expect(
          find.widgetWithIcon(SakinaIconButton, SakinaIcons.close),
          cross ? findsOneWidget : findsNothing,
        );
        Navigator.of(tester.element(find.byType(SakinaPage))).pop();
        await tester.pumpAndSettle();
      }
    });
  });

  group('with words half as large again', () {
    for (final (text, high) in [(1.0, 52.0), (1.5, 60.0)]) {
      testWidgets('a field is $high high at $text', (tester) async {
        phone(tester, 320);
        for (final platform in [android, iPhone]) {
          await tester.pumpWidget(app(
            const Material(
              child: Align(
                alignment: Alignment.topLeft,
                child: SakinaField(label: 'Имя'),
              ),
            ),
            platform: platform,
            text: text,
          ));
          final box = find
              .ancestor(
                of: find.byType(EditableText),
                matching: find.byType(DecoratedBox),
              )
              .last;
          expect(tester.getSize(box).height, high, reason: platform.name);
        }
      });
    }

    for (final (text, high) in [(1.0, 44.0), (1.5, 48.0)]) {
      testWidgets('the search of an iPhone is $high high at $text and 16 from the sides',
          (tester) async {
        phone(tester, 320);
        final words = TextEditingController();
        addTearDown(words.dispose);
        await tester.pumpWidget(app(
          SakinaPage(
            title: _title,
            banner: PeopleFind(
              child: SakinaSearchField(controller: words, hint: 'Имя или @имя'),
            ),
            slivers: const [],
          ),
          platform: iPhone,
          text: text,
        ));
        final glass = tester.getRect(find.descendant(
          of: find.byType(SakinaSearchField),
          matching: find.byType(SakinaGlass),
        ));
        expect(glass.height, high);
        expect(glass.left, 16);
        expect(glass.right, 304);
      });
    }

    for (final (text, side) in [(1.0, 16.0), (1.5, 12.0)]) {
      testWidgets('what is wrong stands $side from the sides at $text',
          (tester) async {
        phone(tester, 320);
        await tester.pumpWidget(app(
          const SakinaPage(
            title: _title,
            banner: SakinaBanner(text: 'Нет интернета. Обновлено в 12:58'),
            slivers: [],
          ),
          platform: iPhone,
          text: text,
        ));
        final glass = tester.getRect(find.descendant(
          of: find.byType(SakinaBanner),
          matching: find.byType(SakinaGlass),
        ));
        expect(glass.left, side);
        expect(glass.right, 320 - side);
      });
    }
  });

  testWidgets('the button at the foot of an iPhone', (tester) async {
    Future<Rect> button({
      required double width,
      required double height,
      double line = 0,
      double keys = 0,
    }) async {
      phone(tester, width, height: height, bottom: line);
      keyboard(tester, keys);
      await tester.pumpWidget(app(
        SakinaPage(
          title: _title,
          slivers: const [],
          foot: SakinaFoot(
            children: [SakinaButton(label: 'Сохранить', onPressed: () {})],
          ),
        ),
        platform: iPhone,
      ));
      return tester.getRect(find.byType(SakinaButton));
    }

    // Never nearer than 16 to the sides, and 16 over the edge where the phone
    // has no line there.
    final small = await button(width: 320, height: 568);
    expect((small.left, small.right, small.bottom), (16, 304, 552));

    // By the line of the phone.
    final large = await button(width: 390, height: 844, line: 34);
    expect((large.left, large.right, large.bottom), (16, 374, 816));

    // Over the keys by less.
    final writing = await button(width: 320, height: 568, keys: 260);
    expect(writing.bottom, 568 - 260 - 8);
  });
}
