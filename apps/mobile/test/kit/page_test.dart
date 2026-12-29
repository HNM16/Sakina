import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/field.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/row.dart';

import 'support.dart';

// The frame of every page: its header, what is scrolled under it, what stands
// at its foot, and the column of a wide screen.

void _nothing() {}

List<Widget> _rows(int count) => [
      SliverList.list(
        children: [
          for (var i = 0; i < count; i++)
            SakinaRow(title: 'Сатр $i', sub: 'дуюм', onTap: _nothing),
        ],
      ),
    ];

Widget _list({
  ScrollController? controller,
  Widget? foot,
  bool large = true,
  int rows = 30,
}) =>
    SakinaPage(
      title: const SakinaTitle('Чаты'),
      large: large,
      controller: controller,
      actions: const [
        SakinaIconButton(
          icon: SakinaIcons.search,
          label: 'Поиск',
          onPressed: _nothing,
        ),
      ],
      slivers: _rows(rows),
      foot: foot,
    );

/// How far the farthest pixel of [part] is from the colour in its corner.
Future<double> _ink(WidgetTester tester, Rect part) async {
  final view = tester.binding.renderViews.first;
  final across = view.flutterView.physicalSize.width.round();
  final bytes = (await tester.runAsync(() async {
    final image = await (view.debugLayer! as OffsetLayer)
        .toImage(Offset.zero & view.flutterView.physicalSize);
    final bytes = await image.toByteData();
    image.dispose();
    return bytes;
  }))!;
  int green(int x, int y) => bytes.getUint8((y * across + x) * 4 + 1);
  final ground = green(part.left.round(), part.top.round());
  var most = 0;
  for (var y = part.top.round(); y < part.bottom; y++) {
    for (var x = part.left.round(); x < part.right; x++) {
      most = math.max(most, (green(x, y) - ground).abs());
    }
  }
  return most / 255;
}

Finder _button(String label) => find.byWidgetPredicate(
      (widget) => widget is SakinaIconButton && widget.label == label,
    );

void main() {
  setUpAll(loadFonts);

  for (final platform in [android, iPhone]) {
    testWidgets(
        'the large title gives way to the small one with nothing built or '
        'laid out, ${platform.name}', (tester) async {
      phone(tester, 375, top: 24);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        // As many rows as are there from the beginning: another one that comes
        // near is built, and is not what is looked at here.
        app(_list(controller: controller, rows: 15), platform: platform),
      );
      await tester.pump(const Duration(milliseconds: 300));

      final built = <String>[];
      final laidOut = <String>[];
      final print = debugPrint;
      debugOnRebuildDirtyWidget =
          (element, _) => built.add('${element.widget}');
      debugPrintLayouts = true;
      debugPrint = (message, {wrapWidth}) {
        // The list itself has to know where its rows are. Nothing else does.
        if ('$message'.contains('RenderViewport') ||
            '$message'.contains('RenderSliver')) {
          return;
        }
        laidOut.add('$message');
      };
      try {
        for (var gone = 1.0; gone <= 60; gone += 1) {
          controller.jumpTo(gone);
          await tester.pump(const Duration(milliseconds: 8));
        }
      } finally {
        debugPrint = print;
        debugPrintLayouts = false;
        debugOnRebuildDirtyWidget = null;
      }
      expect(controller.offset, 60);
      expect(built, isEmpty);
      expect(laidOut, isEmpty);
    });
  }

  testWidgets(
      'on an iPhone the large title is gone when the small one is there',
      (tester) async {
    phone(tester, 375);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    Widget page() => app(
          SakinaPage(
            title: const SakinaTitle('Чаты'),
            large: true,
            controller: controller,
            slivers: const [SliverToBoxAdapter(child: SizedBox(height: 2000))],
          ),
          platform: iPhone,
        );
    await tester.pumpWidget(page());
    const large = Rect.fromLTRB(16, 0, 100, 64);
    const small = Rect.fromLTRB(150, 20, 225, 44);
    Future<(double, double)> at(double gone) async {
      controller.jumpTo(gone);
      await tester.pump();
      return (await _ink(tester, large), await _ink(tester, small));
    }

    final (full, none) = await at(0);
    expect(full, greaterThan(.6));
    expect(none, 0);
    expect((await at(11)).$1, closeTo(full, .02));
    final (half, _) = await at(24);
    expect(half, lessThan(full * .5));
    expect(half, greaterThan(0));
    expect((await at(27)).$2, 0);
    expect((await at(36)).$1, 0);
    final (_, coming) = await at(40);
    expect(coming, greaterThan(.2));
    expect((await at(52)).$2, closeTo(full, .1));

    // With less movement one is there or the other, and nothing in between.
    lessMovement(tester);
    await tester.pumpWidget(page());
    final before = await at(31);
    expect(before.$1, closeTo(full, .02));
    expect(before.$2, 0);
    final after = await at(33);
    expect(after.$1, 0);
    expect(after.$2, closeTo(full, .1));
  });

  testWidgets('the header is as high as it was drawn', (tester) async {
    Future<Rect> title(double width, TargetPlatform platform,
        {bool large = false}) async {
      phone(tester, width, top: 24);
      await tester.pumpWidget(app(_list(large: large), platform: platform));
      await tester.pump(const Duration(milliseconds: 300));
      return tester.getRect(find.byType(SakinaRow).first);
    }

    // The first row begins where the header ends.
    expect((await title(412, android)).top, 24 + 64);
    expect((await title(343, android)).top, 24 + 56);
    expect((await title(320, android, large: true)).top, 24 + 56);
    expect((await title(412, iPhone)).top, 24 + 56);
    expect((await title(320, iPhone, large: true)).top, 24 + 64);
  });

  for (final platform in [android, iPhone]) {
    testWidgets(
        'the field that is written in stands clear of the header and the foot, '
        '${platform.name}', (tester) async {
      phone(tester, 320, height: 568, bottom: 20);
      final written = [for (var i = 0; i < 8; i++) TextEditingController()];
      final wrong = ValueNotifier<int?>(null);
      const said = 'Имя занято. Добавьте город или профессию, например '
          'guliston_mahalla_dushanbe';
      addTearDown(() {
        wrong.dispose();
        for (final one in written) {
          one.dispose();
        }
      });
      await tester.pumpWidget(app(
        SakinaPage(
          title: const SakinaTitle('Новый канал'),
          slivers: [
            // All of them there from the beginning.
            SliverToBoxAdapter(
              child: ValueListenableBuilder<int?>(
                valueListenable: wrong,
                builder: (context, wrong, _) => Column(
                  spacing: 40,
                  children: [
                    for (final (i, one) in written.indexed)
                      SakinaField(
                        controller: one,
                        label: 'Поле $i',
                        error: i == wrong ? said : null,
                      ),
                  ],
                ),
              ),
            ),
          ],
          foot: const SakinaButton(label: 'Готово', onPressed: _nothing),
        ),
        platform: platform,
      ));
      final top = tester.getRect(find.text('Новый канал')).bottom;
      final foot = tester.getRect(find.byType(SakinaButton)).top;
      for (final i in [3, 5, 7, 4, 0]) {
        final caret = find.descendant(
          of: find.widgetWithText(SakinaField, 'Поле $i'),
          matching: find.byType(EditableText),
        );
        await tester.showKeyboard(caret);
        await tester.pumpAndSettle();
        final box = tester.getRect(caret);
        expect(box.bottom, lessThanOrEqualTo(foot), reason: '$i');
        expect(box.top, greaterThanOrEqualTo(top), reason: '$i');
        // And so does what is said to be wrong with it.
        wrong.value = i;
        await tester.pumpAndSettle();
        final note = tester.getRect(find.text(said));
        expect(note.bottom, lessThanOrEqualTo(foot), reason: '$i');
        wrong.value = null;
        await tester.pumpAndSettle();
      }
    });
  }

  testWidgets(
      'on an iPhone the ground of a chat thickens by the home line only, that '
      'of any other page over the whole foot', (tester) async {
    phone(tester, 375, height: 780, bottom: 34);
    // How dark the page is so many pixels over the foot.
    Future<double> light(SakinaGround ground, double over) async {
      await tester.pumpWidget(app(
        SakinaPage.fixed(
          title: const SakinaTitle('Чат'),
          ground: ground,
          body: const ColoredBox(color: Color(0xFFFF0000)),
          foot: const SizedBox(height: 100),
        ),
        platform: iPhone,
      ));
      await tester.pumpAndSettle();
      final view = tester.binding.renderViews.first;
      return (await tester.runAsync(() async {
        final image = await (view.debugLayer! as OffsetLayer)
            .toImage(Rect.fromLTWH(180, 780 - 100 - over, 1, 1));
        final bytes = await image.toByteData();
        image.dispose();
        return bytes!.getUint8(0) / 255;
      }))!;
    }

    expect(await light(SakinaGround.chat, 4), 1);
    expect(await light(SakinaGround.chat, -40), 1);
    expect(await light(SakinaGround.chat, -99), lessThan(.2));
    expect(await light(SakinaGround.list, 4), lessThan(.5));
  });

  testWidgets(
      'the header of a list takes the tone of a bar once a row is '
      'under it, and only then', (tester) async {
    phone(tester, 375);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(app(_list(controller: controller, large: false)));
    Future<int> tone() async {
      final view = tester.binding.renderViews.first;
      return (await tester.runAsync(() async {
        final image = await (view.debugLayer! as OffsetLayer)
            .toImage(const Rect.fromLTWH(200, 4, 1, 1));
        final bytes = await image.toByteData();
        image.dispose();
        return bytes!.getUint32(0) >> 8;
      }))!;
    }

    int rgb(Color colour) => colour.toARGB32() & 0xffffff;
    const night = SakinaPalette.night;
    expect(await tone(), rgb(night.ground));
    controller.jumpTo(30);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(await tone(), rgb(night.bar));
    controller.jumpTo(0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(await tone(), rgb(night.ground));
  });

  for (final platform in [android, iPhone]) {
    testWidgets(
        'what stands at the foot stands over the keyboard, '
        '${platform.name}', (tester) async {
      phone(tester, 375, height: 780, bottom: 24);
      await tester.pumpWidget(app(
        _list(
          foot: const SakinaButton(
            label: 'Готово',
            kind: SakinaButtonKind.filled,
            onPressed: _nothing,
          ),
        ),
        platform: platform,
      ));
      await tester.pump(const Duration(milliseconds: 300));
      final button = find.byType(SakinaButton);
      final apple = platform == iPhone;
      expect(tester.getSize(button).height, apple ? 50 : 56);
      expect(tester.getRect(button).left, 16);
      expect(
        tester.getRect(button).bottom,
        780 - (apple ? 24 - 6 : 24 + 16),
      );
      keyboard(tester, 300);
      await tester.pump();
      expect(tester.getRect(button).bottom, 780 - 300 - (apple ? 8 : 16));

      // The last row can be brought out from under it.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.text('Сатр 29')).bottom,
        lessThan(tester.getRect(button).top),
      );
    });

    testWidgets('a body of its own is told what covers it, ${platform.name}',
        (tester) async {
      phone(tester, 375, top: 24, bottom: 24);
      late EdgeInsets covered;
      late Size room;
      Widget page({Widget? foot, Widget? banner}) => app(
            SakinaPage.fixed(
              title: const SakinaTitle('Оча'),
              banner: banner,
              foot: foot,
              body: LayoutBuilder(
                builder: (context, constraints) {
                  covered = MediaQuery.paddingOf(context);
                  room = constraints.biggest;
                  return const SizedBox.expand();
                },
              ),
            ),
            platform: platform,
          );
      final apple = platform == iPhone;
      final header = 24 + (apple ? 56.0 : 64.0);

      await tester.pumpWidget(page());
      expect(covered.top, apple ? header : 0);
      expect(covered.bottom, 24);
      expect(room.height, apple ? 780 : 780 - header);

      await tester.pumpWidget(page(
        banner: const SizedBox(height: 40),
        foot: const SizedBox(height: 70),
      ));
      await tester.pump();
      expect(covered.top, apple ? header + 40 : 0);
      expect(covered.bottom, apple ? 70 : 0);
      expect(room.height, apple ? 780 : 780 - header - 40 - 70);
    });

    testWidgets(
        'from 640 on everything stands in a column of 600, '
        '${platform.name}', (tester) async {
      phone(tester, 834, height: 1112);
      await tester.pumpWidget(app(
        _list(
          large: false,
          foot: const SakinaButton(label: 'Готово', onPressed: _nothing),
        ),
        platform: platform,
      ));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getRect(find.text('Сатр 0')).left, (834 - 600) / 2);
      final button = tester.getRect(find.byType(SakinaButton));
      expect((button.left, button.width), ((834 - 600) / 2, 600));
    });

    testWidgets(
        'there is an arrow back where there is a page below, '
        '${platform.name}', (tester) async {
      phone(tester, 375);
      final meaning = tester.ensureSemantics();
      await tester.pumpWidget(app(_list(large: false), platform: platform));
      expect(_button('Назад'), findsNothing);
      tester.state<NavigatorState>(find.byType(Navigator)).push(
            SakinaPageRoute<void>(
              builder: (_) => const SakinaPage(
                title: SakinaTitle('Оча'),
                slivers: [],
              ),
            ),
          );
      await tester.pumpAndSettle();
      final back = tester.getRect(_button('Назад'));
      expect(back.size, const Size(48, 48));
      await tester.tap(_button('Назад'));
      await tester.pumpAndSettle();
      expect(find.text('Оча'), findsNothing);
      expect(find.text('Чаты'), findsWidgets);
      meaning.dispose();
    });
  }

  testWidgets('a name in the header gives way and the word after it never does',
      (tester) async {
    for (final platform in [android, iPhone]) {
      phone(tester, 320);
      await tester.pumpWidget(app(
        const SakinaPage(
          title: SakinaTitle(
            'Маҳаллаи Гулистон',
            sub: 'Абдураҳмонҷон-Муҳаммадраҷаб\u00a0печатает…',
            face: SizedBox.square(dimension: 36),
            onTap: _nothing,
          ),
          slivers: [],
        ),
        platform: platform,
      ));
      final word = renders<RenderParagraph>(tester).singleWhere(
        (words) => words.text.toPlainText() == '\u00a0печатает…',
      );
      expect(word.didExceedMaxLines, isFalse);
      expect(
        word.size.width,
        greaterThanOrEqualTo(word.getMaxIntrinsicWidth(100)),
      );
      final edge = word.localToGlobal(Offset(word.size.width, 0)).dx;
      expect(edge, lessThanOrEqualTo(320));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
      'the title of a page is never cut on the narrowest phone, in large '
      'letters', (tester) async {
    phone(tester, 320, top: 24);
    for (final platform in [android, iPhone]) {
      for (final words in ['QR-кодро скан кардан', 'Аъзоёни нав чиро мебинанд']) {
        await tester.pumpWidget(app(
          SakinaPage(
            title: SakinaTitle(words),
            leading: const SakinaIconButton(
              icon: SakinaIcons.back,
              label: 'Ба қафо',
              onPressed: _nothing,
            ),
            actions: const [
              SakinaIconButton(
                icon: SakinaIcons.search,
                label: 'Ҷустуҷӯ',
                onPressed: _nothing,
              ),
            ],
            slivers: const [],
          ),
          platform: platform,
          text: 1.5,
        ));
        final title = tester.renderObject<RenderParagraph>(find.descendant(
          of: find.text(words),
          matching: find.byType(RichText),
        ));
        expect(title.didExceedMaxLines, isFalse, reason: '$words $platform');
        final arrow = tester.getRect(find.byType(SakinaIconButton).first);
        final at = tester.getRect(find.text(words));
        expect(at.left, greaterThanOrEqualTo(arrow.right - 4));
        expect(at.right, lessThanOrEqualTo(320));
        expect(at.top, greaterThanOrEqualTo(24));
        expect(tester.takeException(), isNull, reason: '$words $platform');
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('what is brought into view comes clear of the bars, and is just '
      'there where movement is not wanted', (tester) async {
    phone(tester, 375, height: 600);
    for (final still in [false, true]) {
      if (still) lessMovement(tester);
      await tester.pumpWidget(app(SakinaPage(
        key: ValueKey(still),
        title: const SakinaTitle('Чаты'),
        slivers: [
          SliverList.list(children: [
            for (var i = 0; i < 40; i++) SizedBox(height: 50, child: Text('ряд $i')),
          ]),
        ],
        foot: const SizedBox(key: ValueKey('foot'), height: 80),
      )));
      final row = find.text('ряд 12', skipOffstage: false);
      double at() => tester.getBottomLeft(row).dy;
      final from = at();
      tester
          .renderObject(row)
          .showOnScreen(duration: const Duration(milliseconds: 500));
      await tester.pump();
      if (!still) {
        expect(at(), from);
        await tester.pump(SakinaMotion.base ~/ 2);
        expect(at(), lessThan(from));
        await tester.pump(SakinaMotion.base ~/ 2);
      }
      expect(at(), lessThan(from));
      expect(
        at(),
        lessThanOrEqualTo(
            tester.getTopLeft(find.byKey(const ValueKey('foot'))).dy),
      );
      final there = at();
      await tester.pump(const Duration(seconds: 1));
      expect(at(), there);
    }
  });

  testWidgets('the phone is told what its own signs stand on', (tester) async {
    phone(tester, 375);
    for (final day in [false, true]) {
      await tester.pumpWidget(app(_list(), day: day));
      await tester.pumpAndSettle();
      expect(
        SystemChrome.latestStyle?.statusBarIconBrightness,
        day ? Brightness.dark : Brightness.light,
      );
    }
  });
}
