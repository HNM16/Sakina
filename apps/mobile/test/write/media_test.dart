// Photos, videos and files in their bubbles and on the page over them.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/sections/chats/media/file_row.dart';
import 'package:sakina/src/ui/sections/chats/media/chips.dart';
import 'package:sakina/src/ui/sections/chats/media/picture_block.dart';
import 'package:sakina/src/ui/sections/chats/media/shown_picture.dart';

import '../bench.dart';
import 'support.dart';

const _ru = L10n(Locale('ru'));
final _picture =
    find.descendant(of: find.byType(PictureBlock), matching: find.byType(Image));

Finder _close() => find.byTooltip(_ru.t('kit.close'));

/// The chip over a picture that is not here: the sign and what it costs, as it is
/// drawn. What a press does is said to who hears the screen.
Finder _get(int size) => find.descendant(
      of: find.byType(PictureBlock),
      matching: find.text(written(size)),
    );

void main() {
  group('A photo', () {
    testWidgets('has its size before anything is loaded, and on a mobile network loads only when '
        'asked', (tester) async {
      final bench = await Bench.open(tester);
      bench.network.heard('mobile');
      await talk(bench, 'Оча');
      await bench.wait(const Duration(seconds: 2));

      expect(_get(240 * 1024), findsOneWidget);
      final spoken = tester.ensureSemantics();
      await tester.pump();
      expect(
        find.bySemanticsLabel(_ru.t('kit.download', {'size': written(240 * 1024)})),
        findsOneWidget,
      );
      spoken.dispose();
      expect(_picture, findsNothing);
      final before = tester.getSize(find.byType(PictureBlock));
      expect(before.width, 260);
      expect(before.height, moreOrLessEquals(260 * 720 / 960, epsilon: .5));

      await tester.tap(_get(240 * 1024));
      await until(bench, _picture);
      await bench.wait(const Duration(seconds: 1));
      expect(_get(240 * 1024), findsNothing);
      expect(tester.getSize(find.byType(PictureBlock)), before);
      // Unpacked at the size it is shown.
      final shown = tester.widget<Image>(_picture).image as ShownPicture;
      expect(shown.box, before * tester.view.devicePixelRatio);
      await bench.close();
    });

    testWidgets('loads by itself on Wi-Fi, and not from a stranger', (tester) async {
      final bench = await Bench.open(tester);
      await talk(bench, 'Оча', covered: true);
      await bench.wait(const Duration(seconds: 2));
      expect(_picture, findsNothing);
      expect(_get(240 * 1024), findsOneWidget);

      await talk(bench, 'Оча');
      await until(bench, _picture);
      expect(_picture, findsOneWidget);
      await bench.close();
    });

    testWidgets('that is on its way out is seen from the phone, with its share and a cross',
        (tester) async {
      final bench = await Bench.open(tester);
      final mine = await picture(tester, width: 1200, height: 900, weight: 300 * 1024);
      await bench.offline(true);
      final chat = chatNamed(bench, 'Оча');
      await talk(bench, 'Оча');
      await bench.done(bench.scope.repository.sendAttachment(chat, mine));
      await until(bench, find.byType(PlateButton));
      await bench.wait(const Duration(seconds: 1));

      final block = find.byType(PictureBlock).last;
      final image = find.descendant(of: block, matching: find.byType(Image));
      final shown = tester.widget<Image>(image).image as ShownPicture;
      expect(shown.box, tester.getSize(image) * tester.view.devicePixelRatio);
      final chip = find.descendant(of: block, matching: find.byType(MiddlePlate));
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(44));
      expect(find.descendant(of: chip, matching: find.byIcon(SakinaIcons.close)), findsOneWidget);
      await bench.close();
    });
  });

  group('A download that failed', () {
    testWidgets('of a photo says so, and a press tries again', (tester) async {
      final bench = await Bench.open(tester);
      bench.network.heard('mobile');
      await talk(bench, 'Оча');
      await until(bench, _get(240 * 1024));
      bench.server.offline = true;
      await tester.tap(_get(240 * 1024));
      final failed = find.text(_ru.t('kit.not_downloaded'));
      await until(bench, failed);
      expect(failed, findsOneWidget);
      expect(
        find.bySemanticsLabel('${_ru.t('kit.not_downloaded')}. ${_ru.t('kit.retry')}'),
        findsWidgets,
      );

      bench.server.offline = false;
      await tester.tap(failed);
      await until(bench, _picture);
      expect(_picture, findsOneWidget);
      expect(failed, findsNothing);
      await bench.close();
    });

    testWidgets('of a file says so, and a press tries again', (tester) async {
      final hears = tester.ensureSemantics();
      final bench = await Bench.open(tester);
      await talk(bench, 'Оила');
      final name = find.bySemanticsLabel(RegExp('^рӯйхат_бозор.pdf'));
      await until(bench, name);
      // As much as a finger needs, with small letters too.
      expect(tester.getSemantics(name).rect.height, greaterThanOrEqualTo(48));
      hears.dispose();
      bench.server.offline = true;
      await tester.tap(name);
      // Another message of this chat has not been sent, and has the same sign.
      Finder sign(IconData icon) =>
          find.descendant(of: find.byType(FileRow), matching: find.byIcon(icon));
      await until(bench, sign(SakinaIcons.failed));
      expect(find.textContaining(_ru.t('kit.not_downloaded')), findsOneWidget);

      bench.server.offline = false;
      await tester.tap(name);
      await until(bench, sign(SakinaIcons.file));
      expect(sign(SakinaIcons.failed), findsNothing);
      await bench.close();
    });

    testWidgets('of a video says so on its page, and a press tries again', (tester) async {
      final bench = await Bench.open(tester);
      var asked = 0;
      await shelf(bench,
          [attachment(bench, 'video', key: 'chat/none/video/1.mp4', durationMs: 34000)]);
      bench.scope.media.loading.addListener(() => asked++);
      await tester.tap(find.byType(PlayRound));
      final words = find.text(_ru.t('conversations.video_failed'));
      await until(bench, words);
      expect(words, findsOneWidget);

      final before = asked;
      await tester.tap(find.text(_ru.t('kit.not_downloaded')).last);
      await bench.wait(const Duration(seconds: 1));
      expect(asked, greaterThan(before), reason: 'it is asked again');
      await until(bench, words);
      await tester.tap(_close());
      await bench.wait(const Duration(seconds: 1));
      expect(_close(), findsNothing);
      await bench.close();
    });
  });

  group('A downloaded document', () {
    for (final opens in [true, false]) {
      testWidgets(opens ? 'opens in another app' : 'says when no app can open it', (tester) async {
        final bench = await Bench.open(tester);
        final asked = <MethodCall>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('sakina/phone'), (call) async {
          asked.add(call);
          return call.method == 'openFile' ? opens : null;
        });
        await talk(bench, 'Оила');
        final name = find.bySemanticsLabel(RegExp('^рӯйхат_бозор.pdf'));
        await until(bench, name);
        await tester.tap(name);
        await until(bench, find.byIcon(SakinaIcons.file));
        await bench.wait(const Duration(seconds: 1));
        if (asked.every((call) => call.method != 'openFile')) {
          await tester.tap(name);
          await bench.wait(const Duration(seconds: 1));
        }

        final open = asked.singleWhere((call) => call.method == 'openFile');
        expect((open.arguments as Map)['mime'], 'application/pdf');
        expect(find.text(_ru.t('app.file_cannot_open', {'name': 'рӯйхат_бозор.pdf'})),
            opens ? findsNothing : findsOneWidget);
        await bench.close();
      });
    }
  });

  testWidgets('the page over a photo is the same by day and by night', (tester) async {
    for (final night in [false, true]) {
      final bench = await Bench.open(tester, night: night);
      await talk(bench, 'Оча');
      await until(bench, _picture);
      await tester.tap(_picture);
      await bench.wait(const Duration(seconds: 1));

      final palette = SakinaPalette.of(tester.element(_close()));
      expect(palette.accent, SakinaPalette.night.accent);
      final bar = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(find
          .ancestor(
              of: _close(), matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>))
          .first);
      expect(bar.value.statusBarIconBrightness, Brightness.light);

      // Unpacked whole, as far as the screen needs it.
      final large = tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => image.image)
          .whereType<ShownPicture>()
          .where((picture) => !picture.cover);
      expect(large, isNotEmpty);
      expect(large.first.box, ShownPicture.pageBox(tester.view.physicalSize));

      await tester.tap(_close());
      await bench.wait(const Duration(seconds: 1));
      expect(_close(), findsNothing);
      await bench.close();
    }
  });

  test('the size a picture is unpacked to', () {
    (int?, int?) target(int w, int h, ui.Size box, {bool cover = true}) {
      final size = ShownPicture.target(w, h, box, cover: cover);
      return (size.width, size.height);
    }

    const box = ui.Size(600, 400);
    // To cover its place the side that has less to give decides.
    expect(target(4000, 3000, box), (600, 450));
    expect(target(3000, 4000, box), (600, 800));
    expect(target(4000, 1000, box), (1600, 400));
    // Not larger than it is.
    expect(target(300, 200, box), (null, null));
    // However long it is, its longer side has an end.
    expect(target(1000, 20000, box).$2, ShownPicture.longestSide);
    // Whole on its page: within the box.
    expect(target(4000, 3000, box, cover: false), (533, 400));
    expect(target(300, 200, box, cover: false), (null, null));
    // The page is no larger than the screen twice, or 4096 a side.
    expect(ShownPicture.pageBox(const ui.Size(720, 1600)), const ui.Size(1440, 3200));
    expect(ShownPicture.pageBox(const ui.Size(1284, 2778)), const ui.Size(2568, 4096));
  });
}
