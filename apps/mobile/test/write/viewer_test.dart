// The page over a photo or a video: what fingers do there, the buttons that do
// the same, what it costs while it moves, and a video that plays.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show debugPrintLayouts;
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/sections/chats/media/chips.dart';
import 'package:sakina/src/ui/sections/chats/media/picture_block.dart';
import 'package:sakina/src/ui/sections/chats/media/viewer_bars.dart';
import 'package:sakina/src/ui/sections/chats/media/viewer_stage.dart';
import 'package:sakina/src/ui/sections/chats/media/viewer_video.dart';
import 'package:sakina/src/ui/themes/themes.dart';
// Only a test stands in for the phone's video.
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../bench.dart';
import '../movement/work.dart';
import 'support.dart';

const _ru = L10n(Locale('ru'));
final _picture = find.descendant(
    of: find.byType(PictureBlock), matching: find.byType(Image));
final _stage = find.byType(ViewerStage);
final _close = find.byTooltip(_ru.t('kit.close'));

ViewerView _view(WidgetTester tester) =>
    tester.widget<ViewerStage>(_stage).view;

/// The app with the photo of the chat with Оча open over it.
Future<Bench> _open(WidgetTester tester,
    {TargetPlatform platform = TargetPlatform.android}) async {
  final bench = await Bench.open(tester, platform: platform);
  await talk(bench, 'Оча');
  await until(bench, _picture);
  await bench.wait(const Duration(seconds: 1));
  await tester.tap(_picture);
  await bench.wait(const Duration(seconds: 1));
  return bench;
}

/// A finger that goes down in the middle of the picture, moves by each of
/// [steps] with [apart] between them, and is lifted.
Future<void> _drag(WidgetTester tester, List<double> steps,
    {Duration apart = const Duration(milliseconds: 4)}) async {
  final finger = await tester.startGesture(tester.getCenter(_stage));
  var at = Duration.zero;
  for (final step in steps) {
    at += apart;
    await finger.moveBy(Offset(0, step), timeStamp: at);
  }
  await finger.up(timeStamp: at + apart);
}

void main() {
  group('A pull', () {
    testWidgets('of 23 pixels does not close, however fast', (tester) async {
      final bench = await _open(tester);
      await _drag(tester, [6, 6, 6, 5]);
      await bench.wait(const Duration(seconds: 1));
      expect(_stage, findsOneWidget);
      expect(_view(tester).pull, 0);
      await bench.close();
    });

    testWidgets('of 24 pixels with a flick closes, down or up', (tester) async {
      for (final way in [1.0, -1.0]) {
        final bench = await _open(tester);
        await _drag(tester, [6 * way, 6 * way, 6 * way, 6 * way]);
        await bench.wait(const Duration(seconds: 1));
        expect(_stage, findsNothing, reason: 'a flick of $way');
        await bench.close();
      }
    });

    testWidgets('that is slow closes only after a third of the height',
        (tester) async {
      final bench = await _open(tester);
      const slow = Duration(milliseconds: 200);
      await _drag(tester, [11, 30, 30, 30], apart: slow);
      await bench.wait(const Duration(seconds: 1));
      expect(_stage, findsOneWidget);

      final third = tester.getSize(_stage).height / 3;
      await _drag(tester, [11, third / 2, third / 2], apart: slow);
      await bench.wait(const Duration(seconds: 1));
      expect(_stage, findsNothing);
      await bench.close();
    });

    testWidgets('taken back stays, however far it had gone', (tester) async {
      final bench = await _open(tester);
      final third = tester.getSize(_stage).height / 3;
      await _drag(tester, [11, third, third, -40]);
      await bench.wait(const Duration(seconds: 1));
      expect(_stage, findsOneWidget);
      expect(_view(tester).pull, 0);
      await bench.close();
    });
  });

  testWidgets('two presses enlarge at that point, and two more go back',
      (tester) async {
    final bench = await _open(tester);
    final middle = tester.getCenter(_stage);
    final point = middle + const Offset(60, 20);
    Future<void> twice() async {
      await tester.tapAt(point);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(point);
      await bench.wait(const Duration(seconds: 1));
    }

    await twice();
    expect(_view(tester).scale, ViewerView.near);
    // What was under the finger is under it still, as far as the picture reaches.
    expect(_view(tester).pan.dx,
        moreOrLessEquals(60 * (1 - ViewerView.near), epsilon: .5));
    await twice();
    expect(_view(tester).scale, 1);
    expect(_view(tester).pan, Offset.zero);
    await bench.close();
  });

  testWidgets(
      'two fingers enlarge and never close, and the one that stays only moves',
      (tester) async {
    final bench = await _open(tester);
    final middle = tester.getCenter(_stage);
    final one =
        await tester.startGesture(middle - const Offset(0, 40), pointer: 1);
    final two =
        await tester.startGesture(middle + const Offset(0, 40), pointer: 2);
    await one.moveBy(const Offset(0, -40),
        timeStamp: const Duration(milliseconds: 4));
    await two.moveBy(const Offset(0, 40),
        timeStamp: const Duration(milliseconds: 8));
    expect(_view(tester).scale, moreOrLessEquals(2, epsilon: .01));
    await two.up();
    for (var i = 0; i < 6; i++) {
      await one.moveBy(const Offset(0, 60),
          timeStamp: Duration(milliseconds: 12 + 4 * i));
    }
    await one.up(timeStamp: const Duration(milliseconds: 40));
    await bench.wait(const Duration(seconds: 1));
    expect(_stage, findsOneWidget);
    expect(_view(tester).pull, 0);
    expect(_view(tester).enlarged, isTrue);

    // Pinched back and pulled hard in the same touch, it stays.
    final a =
        await tester.startGesture(middle - const Offset(0, 80), pointer: 3);
    final b =
        await tester.startGesture(middle + const Offset(0, 80), pointer: 4);
    await a.moveBy(const Offset(0, 60),
        timeStamp: const Duration(milliseconds: 4));
    await b.moveBy(const Offset(0, -60),
        timeStamp: const Duration(milliseconds: 8));
    await b.up();
    for (var i = 0; i < 6; i++) {
      await a.moveBy(const Offset(0, 90),
          timeStamp: Duration(milliseconds: 12 + 4 * i));
    }
    await a.up(timeStamp: const Duration(milliseconds: 40));
    await bench.wait(const Duration(seconds: 1));
    expect(_stage, findsOneWidget);
    expect(_view(tester).scale, 1);
    await bench.close();
  });

  testWidgets('enlarged, one finger moves the picture and does not close',
      (tester) async {
    final bench = await _open(tester);
    await tester.tap(find.byTooltip(_ru.t('conversations.zoom_in')));
    await bench.wait(const Duration(seconds: 1));
    expect(_view(tester).scale, ViewerView.near);
    await _drag(tester, [11, 60, 60, 60]);
    await bench.wait(const Duration(seconds: 1));
    expect(_stage, findsOneWidget);
    expect(_view(tester).pan.dy, greaterThan(0));
    expect(_view(tester).pull, 0);
    await tester.tap(find.byTooltip(_ru.t('conversations.zoom_out')));
    await bench.wait(const Duration(seconds: 1));
    expect(_view(tester).scale, 1);
    await bench.close();
  });

  group('On an iPhone', () {
    Future<Bench> open(WidgetTester tester, Size size, double text) async {
      final bench = await Bench.open(
        tester,
        platform: TargetPlatform.iOS,
        language: 'tg',
        size: size,
        text: text,
      );
      await talk(bench, 'Оча');
      await until(bench, _picture);
      await bench.wait(const Duration(seconds: 1));
      await tester.ensureVisible(_picture);
      await tester.tap(_picture);
      await bench.wait(const Duration(seconds: 1));
      return bench;
    }

    Rect picture(WidgetTester tester) {
      final box = tester.renderObject<RenderBox>(
          find.descendant(of: _stage, matching: find.byType(Image)));
      return box.localToGlobal(Offset.zero) & box.size;
    }

    testWidgets('words never lie on a photo that has room between the bars',
        (tester) async {
      final bench = await open(tester, const Size(320, 568), 1.5);
      final above = tester.getRect(find.byType(ViewerHeader));
      final below = tester.getRect(find.byType(ViewerFoot));
      final here = picture(tester);
      expect(here.bottom, lessThanOrEqualTo(below.top));
      expect(here.top, greaterThanOrEqualTo(above.bottom));
      expect(here.center.dy,
          moreOrLessEquals((above.bottom + below.top) / 2, epsilon: .5));
      await bench.close();
    });

    testWidgets(
        'a photo that no bar would touch is in the middle of the screen',
        (tester) async {
      final bench = await open(tester, const Size(390, 844), 1);
      expect(picture(tester).center.dy, moreOrLessEquals(422, epsilon: .5));
      await bench.close();
    });

    testWidgets('on a wide one the bars keep to the column of every page',
        (tester) async {
      final bench = await open(tester, const Size(834, 1112), 1);
      // What is seen of a round button is 44 of its 48.
      final back = find.descendant(
          of: find.byType(ViewerHeader),
          matching: find.byType(SakinaIconButton));
      expect(tester.getRect(back.first).left + 2, 117);
      expect(
        tester.getRect(find.byType(SakinaButton).first).left,
        117,
      );
      expect(tester.getRect(find.byType(SakinaButton).last).right, 834 - 117);
      await bench.close();
    });
  });

  testWidgets('a photo that is not here yet keeps the room of its buttons',
      (tester) async {
    double words() => tester
        .getBottomLeft(find.descendant(
            of: find.byType(ViewerFoot),
            matching: find.text('Имрӯз нон пухтам')))
        .dy;
    final bench = await _open(tester);
    final here = words();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MaterialApp(
      theme: SakinaThemes.of(SakinaThemes.systemDark),
      home: Material(
        child: Align(
            alignment: Alignment.bottomCenter,
            child: ViewerFoot(
              caption: 'Имрӯз нон пухтам',
              shown: false,
              actions: [
                for (final key in [
                  'conversations.save',
                  'conversations.forward'
                ])
                  SakinaButton(label: _ru.t(key), onPressed: null),
              ],
            )),
      ),
    ));
    expect(words(), here);
    expect(find.byType(SakinaButton).hitTestable(), findsNothing);
    await bench.close();
  });

  testWidgets('nothing larger than a bar is faded as one picture',
      (tester) async {
    final bench = await Bench.open(tester, platform: TargetPlatform.iOS);
    await talk(bench, 'Оча');
    await until(bench, _picture);
    await bench.wait(const Duration(seconds: 2));
    await tester.tap(_picture);
    for (final frame in await watch(tester, count: 30)) {
      expect(frame.faded, lessThan(.35), reason: '$frame');
    }
    await bench.wait(const Duration(seconds: 1));
    // The photo is unpacked for the page once it has arrived.
    final photo = find.descendant(of: _stage, matching: find.byType(Image)).last;
    await tester.runAsync(() =>
        precacheImage(tester.widget<Image>(photo).image, tester.element(photo)));
    await bench.wait(const Duration(milliseconds: 100));
    final finger = await tester.startGesture(tester.getCenter(_stage));
    final pulled = await watch(tester,
        count: 12, before: (i) => finger.moveBy(const Offset(0, 12)));
    for (final frame in pulled) {
      expect(frame.faded, lessThan(.35), reason: '$frame');
      expect(frame.builds, 0, reason: '$frame');
      expect(frame.layouts, 0, reason: '$frame');
    }
    await finger.up();
    await bench.wait(const Duration(seconds: 1));
    await bench.close();
  });

  testWidgets('one press hides the bars and shows them', (tester) async {
    final bench = await _open(tester);
    expect(
        find.text(_ru.t('conversations.save')).hitTestable(), findsOneWidget);
    await tester.tapAt(tester.getCenter(_stage));
    await bench.wait(const Duration(seconds: 1));
    expect(find.text(_ru.t('conversations.save')).hitTestable(), findsNothing);
    expect(_close.hitTestable(), findsNothing);
    await tester.tapAt(tester.getCenter(_stage));
    await bench.wait(const Duration(seconds: 1));
    expect(
        find.text(_ru.t('conversations.save')).hitTestable(), findsOneWidget);
    await bench.close();
  });

  testWidgets('who wrote it and when stand over it, and the words under it',
      (tester) async {
    final bench = await _open(tester);
    final header = find.byType(ViewerHeader);
    expect(find.descendant(of: header, matching: find.text('Оча')),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(ViewerFoot),
            matching: find.text('Имрӯз нон пухтам')),
        findsOneWidget);
    await bench.close();
  });

  testWidgets('Save puts it in the gallery and says so', (tester) async {
    final bench = await _open(tester);
    await tester.tap(find.text(_ru.t('conversations.save')));
    await bench.wait(const Duration(seconds: 1));
    final saved =
        bench.phone.singleWhere((call) => call.method == 'saveToGallery');
    expect((saved.arguments as Map)['mime'], 'image/png');
    expect(find.text(_ru.t('conversations.photo_saved')), findsOneWidget);
    await bench.close();
  });

  testWidgets('where less movement is asked for it only fades', (tester) async {
    final bench = await Bench.open(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await talk(bench, 'Оча');
    await until(bench, _picture);
    await tester.tap(_picture);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final box = tester.renderObject<RenderBox>(
        find.descendant(of: _stage, matching: find.byType(Image)));
    final wide = tester.getSize(_stage).width;
    expect(box.localToGlobal(Offset(box.size.width, 0)).dx,
        moreOrLessEquals(wide, epsilon: 1),
        reason: 'the picture stands where it will stand');
    await bench.wait(const Duration(seconds: 1));
    await bench.close();
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
        'nothing is built, laid out or unpacked while it opens and closes on $platform',
        (tester) async {
      final bench = await Bench.open(tester, platform: platform);
      await talk(bench, 'Оча');
      await until(bench, _picture);
      await bench.wait(const Duration(seconds: 2));
      final cache = PaintingBinding.instance.imageCache;
      int unpacked() => cache.currentSize + cache.pendingImageCount;

      // [before]: what was unpacked while nothing moved yet.
      Future<void> moving(int frames, int before) async {
        final built = <String>[];
        final laidOut = <String>[];
        final print = debugPrint;
        debugOnRebuildDirtyWidget =
            (element, _) => built.add('${element.widget}');
        debugPrintLayouts = true;
        debugPrint = (message, {wrapWidth}) => laidOut.add('$message');
        try {
          for (var i = 0; i < frames; i++) {
            await tester.pump(const Duration(milliseconds: 8));
          }
        } finally {
          debugPrint = print;
          debugPrintLayouts = false;
          debugOnRebuildDirtyWidget = null;
        }
        // The framework builds two things of its own for every route on its way:
        // the one that hands the movement over and the one that holds fingers
        // off. Both give back the page that was made already.
        final ours = built.where((widget) =>
            !(widget.startsWith(
                    'ListenableBuilder(listenable: Listenable.merge([Animation') &&
                widget.contains('_ViewerRoute')) &&
            !widget.startsWith(
                'ListenableBuilder(listenable: ValueNotifier<bool>'));
        expect(ours, isEmpty);
        expect(laidOut, isEmpty);
        expect(unpacked(), before, reason: 'no picture is unpacked on the way');
      }

      final still = unpacked();
      await tester.tap(_picture);
      // The frame the page is made in.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      await moving(30, still);
      await bench.wait(const Duration(seconds: 1));
      expect(_stage, findsOneWidget);

      final open = unpacked();
      await tester.tap(_close);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
      await moving(30, open);
      await bench.wait(const Duration(seconds: 1));
      expect(_stage, findsNothing);
      await bench.close();
    });
  }

  testWidgets(
      'a video that is here plays, holds the screen on and stops at the back',
      (tester) async {
    final phone = FakeVideo();
    final before = VideoPlayerPlatform.instance;
    VideoPlayerPlatform.instance = phone;
    addTearDown(() => VideoPlayerPlatform.instance = before);

    final bench = await Bench.open(tester);
    final file = (await tester.runAsync(() async {
      final folder = await Directory.systemTemp.createTemp('sakina_write_');
      addTearDown(() => folder.delete(recursive: true));
      return File('${folder.path}/видео.mp4')
          .writeAsBytes(List.filled(4096, 1));
    }))!;
    final chat = chatNamed(bench, 'Оча');
    await talk(bench, 'Оча');
    await bench.done(bench.scope.repository.sendAttachment(
        chat,
        PickedMedia(
            file: file,
            name: 'видео.mp4',
            mime: 'video/mp4',
            size: 4096,
            width: 640,
            height: 360,
            durationMs: 34000)));
    await until(bench, find.byType(PlayRound));
    await bench.wait(const Duration(seconds: 2));

    await tester.tap(find.byType(PlayRound));
    await until(bench, find.byType(VideoLine));
    await bench.wait(const Duration(seconds: 1));
    expect(phone.playing, isTrue);
    expect(find.text('0:00 / 0:34'), findsOneWidget);
    List<Object?> held() => [
          for (final call in bench.phone)
            if (call.method == 'keepScreenOn') (call.arguments as Map)['on']
        ];
    expect(held(), [true]);

    await tester.tap(find.byTooltip(_ru.t('kit.pause')));
    await bench.wait(const Duration(seconds: 1));
    expect(phone.playing, isFalse);
    expect(held(), [true, false]);
    await tester.tap(find.byTooltip(_ru.t('conversations.watch')));
    await bench.wait(const Duration(seconds: 1));
    expect(phone.playing, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await bench.wait(const Duration(seconds: 1));
    expect(phone.playing, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await bench.wait(const Duration(seconds: 1));

    await tester.tap(_close);
    await bench.wait(const Duration(seconds: 1));
    expect(held().last, isFalse);
    expect(phone.disposed, isTrue);
    await bench.close();
  });
}
