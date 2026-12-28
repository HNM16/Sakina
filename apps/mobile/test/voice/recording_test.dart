/// Recording: the press, the finger, the row and what is left of it.
///
/// The phone's microphone is stood in for and the clock is the test's own.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/sections/chats/list/chat_row.dart';
import 'package:sakina/src/ui/sections/chats/voice/voice_bars.dart';
import 'package:sakina/src/voice/voice_desk.dart';

import 'support.dart';

const _ms = Duration(milliseconds: 1);
Duration ms(int count) => _ms * count;

StripPainter _strip(WidgetTester tester) => tester
    .widget<CustomPaint>(
      find.byWidgetPredicate((w) => w is CustomPaint && w.painter is StripPainter),
    )
    .painter! as StripPainter;

void main() {
  testWidgets('the first press asks for the microphone, not before, and records nothing',
      (tester) async {
    final stage = await Stage.open(tester);
    stage.phone.permitted = false;
    expect(stage.phone.asked, isEmpty, reason: 'nothing is asked before a press');

    final finger = await stage.press();
    await finger.up();
    await stage.bench.wait(ms(500));
    expect(stage.phone.count('askPermission'), 1);
    expect(stage.phone.count('start'), 0);
    expect(find.text(stage.t('conversations.no_mic_title')), findsNothing);

    await stage.handsFree();
    expect(stage.phone.count('start'), 1);
    await stage.close();
  });

  testWidgets('refused: the sheet says why and opens the settings, and back from them it records',
      (tester) async {
    final stage = await Stage.open(tester);
    stage.phone
      ..permitted = false
      ..allows = false;

    final finger = await stage.press();
    await finger.up();
    await stage.bench.wait(const Duration(seconds: 1));
    expect(find.text(stage.t('conversations.no_mic_title')), findsOneWidget);
    expect(find.text(stage.t('conversations.no_mic_body')), findsOneWidget);
    expect(stage.phone.count('start'), 0);

    await tester.tap(find.text(stage.t('conversations.open_settings')));
    await stage.bench.wait(const Duration(seconds: 1));
    expect(stage.bench.phone.map((c) => c.method), contains('openSettings'));
    expect(find.text(stage.t('conversations.no_mic_title')), findsNothing);

    // Allowed there; nothing is started anew.
    stage.phone.permitted = true;
    await stage.handsFree();
    expect(stage.phone.count('start'), 1);
    await stage.close();
  });

  testWidgets('it records from the moment of the press', (tester) async {
    final stage = await Stage.open(tester);
    final finger = await stage.press();
    expect(stage.phone.count('start'), 1);
    await finger.up();
    await stage.close();
  });

  for (final (held, sends) in [(699, false), (700, true)]) {
    testWidgets('let go after $held ms it ${sends ? 'is sent' : 'records on hands-free'}',
        (tester) async {
      final stage = await Stage.open(tester);
      final finger = await stage.press();
      await tester.pump(ms(held));
      await stage.lift(finger, after: ms(held));
      await stage.bench.wait(const Duration(seconds: 1));

      expect(stage.sent, hasLength(sends ? 1 : 0));
      expect(stage.voices, hasLength(sends ? 1 : 0));
      expect(stage.button('app.voice_stop'), sends ? findsNothing : findsOneWidget);
      expect(stage.phone.count('stop'), sends ? 1 : 0);
      await stage.close();
    });
  }

  testWidgets('a short press records hands-free, however long the microphone takes to start',
      (tester) async {
    final stage = await Stage.open(tester);
    final finger = await stage.press();
    // The app was busy for a second and hears of the finger only now.
    await tester.pump(const Duration(seconds: 1));
    await stage.lift(finger, after: ms(80));
    await stage.bench.wait(const Duration(seconds: 1));
    expect(stage.voices, isEmpty);
    expect(stage.button('app.voice_stop'), findsOneWidget);
    await stage.close();
  });

  testWidgets('what the phone says is shorter than half a second is not sent',
      (tester) async {
    final stage = await Stage.open(tester);
    stage.phone.recorded = 40;
    final finger = await stage.press();
    await tester.pump(const Duration(seconds: 1));
    await stage.lift(finger, after: const Duration(seconds: 1));
    await stage.bench.wait(const Duration(seconds: 1));
    expect(stage.voices, isEmpty);
    await stage.close();
  });

  testWidgets('the length is counted from when the microphone listens', (tester) async {
    final stage = await Stage.open(tester);
    final starting = stage.phone.starting = Completer<void>();
    final finger = await stage.press();
    await tester.pump(const Duration(seconds: 2));
    starting.complete();
    await tester.pump();
    await tester.pump(ms(300));
    expect(find.text('0:00'), findsOneWidget);
    await stage.lift(finger, after: ms(2300));
    await stage.bench.wait(const Duration(seconds: 1));
    expect(stage.voices, isEmpty, reason: 'there is a third of a second in the file');
    await stage.close();
  });

  // A third of the row, and never more than 140.
  for (final width in [375.0, 834.0]) {
    testWidgets('slid left by a third it is thrown away, at $width', (tester) async {
      final stage = await Stage.open(tester, size: Size(width, 780));
      final third = tester.getSize(stage.row).width / 3;
      final far = width < 500 ? third : 140.0;

      final finger = await stage.press();
      await tester.pump(const Duration(seconds: 1));
      await finger.moveBy(Offset(-(far - 1), 0));
      await stage.bench.wait(ms(200));
      expect(stage.phone.count('stop'), 0);

      await finger.moveBy(const Offset(-2, 0));
      await stage.bench.wait(ms(200));
      expect(stage.phone.count('stop'), 1);
      await finger.up();
      await stage.bench.wait(const Duration(seconds: 1));
      expect(stage.sent, isEmpty);
      expect(stage.voices, isEmpty);
      expect(stage.button('app.voice_stop'), findsNothing);
      await stage.close();
    });
  }

  testWidgets('slid up by 64 it goes on hands-free', (tester) async {
    final stage = await Stage.open(tester);
    final finger = await stage.press();
    await tester.pump(const Duration(seconds: 1));
    await finger.moveBy(const Offset(0, -63));
    await tester.pump();
    expect(stage.button('app.voice_stop'), findsNothing);
    await finger.moveBy(const Offset(0, -1));
    await tester.pump();
    expect(stage.button('app.voice_stop'), findsOneWidget);

    await finger.up();
    await stage.bench.wait(const Duration(seconds: 1));
    expect(stage.sent, isEmpty);
    expect(stage.phone.count('stop'), 0, reason: 'it goes on');
    await stage.close();
  });

  for (final (long, sends) in [(499, false), (500, true)]) {
    testWidgets('after $long ms Send ${sends ? 'sends' : 'sends nothing'}', (tester) async {
      final stage = await Stage.open(tester);
      final finger = await stage.press();
      await finger.moveBy(const Offset(0, -64));
      await finger.up();
      await tester.pump(SakinaMotionGuard.done);
      await tester.pump(ms(long) - SakinaMotionGuard.done);
      await tester.tap(stage.send);
      await stage.bench.wait(const Duration(seconds: 1));

      expect(stage.voices, hasLength(sends ? 1 : 0));
      expect(stage.phone.count('throwAway'), sends ? 0 : 1);
      await stage.close();
    });
  }

  testWidgets('a second press on Stop loses nothing', (tester) async {
    final stage = await Stage.open(tester);
    await stage.handsFree();
    await tester.pump(const Duration(seconds: 4));
    final at = tester.getRect(stage.stop);
    await tester.tapAt(at.center);
    await tester.pump(ms(50));

    // Nothing that loses or sends it stands where Stop was.
    expect(tester.getRect(stage.delete).overlaps(at.deflate(1)), isFalse);
    expect(tester.getRect(stage.send).overlaps(at.deflate(1)), isFalse);

    for (final later in [ms(50), ms(400), const Duration(seconds: 2)]) {
      await tester.pump(later);
      await tester.tapAt(at.center);
      await stage.bench.wait(ms(200));
      expect(stage.delete, findsOneWidget);
      expect(stage.voices, isEmpty);
      expect(find.text(stage.t('app.voice_gone')), findsNothing);
    }
    await stage.close();
  });

  testWidgets('a row that has just come takes no presses for a third of a second',
      (tester) async {
    final stage = await Stage.open(tester);
    await stage.handsFree();
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(stage.stop);
    await tester.pump();
    await tester.pump(ms(300));
    await tester.tapAt(tester.getCenter(stage.play));
    await stage.bench.wait(ms(10));
    expect(stage.phone.count('play'), 0);
    await tester.pump(ms(40));
    await tester.tapAt(tester.getCenter(stage.play));
    await stage.bench.wait(ms(200));
    expect(stage.phone.count('play'), 1);
    await stage.close();
  });

  for (final (long, offered) in [(3000, false), (3100, true)]) {
    testWidgets('thrown away after $long ms it can${offered ? '' : 'not'} be brought back',
        (tester) async {
      final stage = await Stage.open(tester);
      await stage.stopped(ms(long));
      await tester.tap(stage.delete);
      await stage.bench.wait(ms(500));

      expect(stage.button('conversations.delete'), findsNothing);
      expect(find.text(stage.t('app.voice_gone')), offered ? findsOneWidget : findsNothing);
      await stage.close();
    });
  }

  testWidgets('what was thrown away stays for ten seconds', (tester) async {
    final stage = await Stage.open(tester);
    await stage.stopped(ms(3100));
    await tester.tap(stage.delete);
    await tester.pump();
    await stage.bench.wait(ms(9700));
    expect(find.text(stage.t('app.voice_back')), findsOneWidget);
    await stage.bench.wait(const Duration(seconds: 1));
    expect(find.text(stage.t('app.voice_back')), findsNothing);
    await stage.close();
  });

  testWidgets('brought back it waits as before, also after the microphone was touched',
      (tester) async {
    final stage = await Stage.open(tester);
    await stage.stopped(ms(3100));
    await tester.tap(stage.delete);
    await stage.bench.wait(ms(500));

    // A short one, slid away: there is nothing of it to bring back, and the
    // one before stays.
    final finger = await stage.press();
    await tester.pump(const Duration(seconds: 1));
    await finger.moveBy(const Offset(-200, 0));
    await finger.up();
    await stage.bench.wait(ms(500));

    // And one that is being recorded meanwhile.
    await stage.handsFree();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(stage.t('app.voice_back')));
    await stage.bench.wait(ms(800));

    await tester.tap(stage.send);
    await stage.bench.wait(const Duration(seconds: 1));
    expect(stage.voices.single.durationMs, 3100);
    // What was recorded meanwhile waits behind it.
    expect(stage.delete, findsOneWidget);
    await stage.close();
  });

  testWidgets('after three seconds of silence the words stand in the place of the bars',
      (tester) async {
    final stage = await Stage.open(tester);
    await stage.handsFree();
    // 400 ms have gone since the start.
    await stage.phone.hears(0, ms(2500));
    expect(find.text(stage.t('app.voice_unheard')), findsNothing);
    await stage.phone.hears(0, ms(300));
    expect(find.text(stage.t('app.voice_unheard')), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is StripPainter),
        findsNothing);
    await stage.phone.hears(.5, ms(100));
    await tester.pump(ms(200));
    expect(find.text(stage.t('app.voice_unheard')), findsNothing);
    await stage.close();
  });

  testWidgets('the bars are the levels the recorder gave and nothing else', (tester) async {
    final stage = await Stage.open(tester);
    await stage.handsFree();
    expect(_strip(tester).levels, isEmpty);
    const peaks = [0.0, 1.0, 0.1, 0.01, 0.001, 0.5];
    for (final peak in peaks) {
      await stage.phone.say('level', {'peak': peak});
    }
    await tester.pump();
    expect(_strip(tester).levels, [for (final p in peaks) VoiceDesk.loudnessOf(p)]);
    expect(_strip(tester).levels, [0, 31, 19, 6, 0, 27]);

    await tester.pump(const Duration(seconds: 1));
    await tester.tap(stage.stop);
    await stage.bench.wait(ms(500));
    await tester.tap(stage.send);
    await stage.bench.wait(const Duration(seconds: 1));
    expect(stage.voices.single.waveform, [0, 31, 19, 6, 0, 27]);
    await stage.close();
  });

  group('what is said is kept', () {
    for (final (name, happens) in <(String, Future<void> Function(Stage))>[
      ('a call, or another app that takes the microphone',
          (stage) => stage.phone.say('interrupted')),
      ('the app going to the back', (stage) async {
        for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
          stage.tester.binding.handleAppLifecycleStateChanged(state);
        }
        await stage.bench.wait(ms(300));
        for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
          stage.tester.binding.handleAppLifecycleStateChanged(state);
        }
      }),
      ('the chat closed', (stage) async {
        await stage.bench.show(const SizedBox());
        await stage.show();
      }),
    ]) {
      testWidgets(name, (tester) async {
        final stage = await Stage.open(tester);
        await stage.handsFree();
        await tester.pump(const Duration(seconds: 5));
        await happens(stage);
        await stage.bench.wait(const Duration(seconds: 1));

        expect(stage.phone.count('stop'), 1);
        expect(stage.delete, findsOneWidget);
        expect(stage.voices, isEmpty);
        await tester.tap(stage.send);
        await stage.bench.wait(const Duration(seconds: 1));
        expect(stage.voices.single.durationMs, greaterThanOrEqualTo(5000));
        await stage.close();
      });
    }

    testWidgets('the stopped recording is still there when the chat is left and opened again',
        (tester) async {
      final stage = await Stage.open(tester);
      await stage.stopped(const Duration(seconds: 2));
      await stage.bench.show(const SizedBox());
      await stage.show();
      expect(stage.delete, findsOneWidget);
      expect(stage.phone.count('stop'), 1);
      await stage.close();
    });
  });

  testWidgets('what waits stands in the list, and is there again after the app was closed',
      (tester) async {
    final stage = await Stage.open(tester);
    final scope = stage.bench.scope;
    final repository = scope.repository;
    ChatRowData row() => ChatRowData.of(
          stage.words,
          repository,
          repository.chats.firstWhere((chat) => chat.id == stage.chat),
        );
    expect(row().draft, isFalse);

    await stage.stopped(const Duration(seconds: 5));
    await stage.bench.wait(const Duration(seconds: 1));
    final note = scope.voices.desk.barOf(stage.chat)!;
    final length = '0:${(note.durationMs ~/ 1000).toString().padLeft(2, '0')}';
    expect(row().draft, isTrue);
    expect(row().who, stage.t('conversations.draft'));
    expect(row().icon, SakinaIcons.mic);
    expect(row().text, '${stage.t('kit.voice')}, $length');

    // The app is closed and opened: another desk over the same store. What is
    // in the folder and waits nowhere goes.
    final lost = File(p.join(note.file.parent.path, 'r1-0.m4a'))..writeAsBytesSync([7]);
    await stage.bench.show(const SizedBox());
    final again = VoiceDesk(
      repository: repository,
      beforeRecording: () async {},
      gone: (_) {},
    );
    await stage.bench.wait(const Duration(seconds: 1));
    final left = again.barOf(stage.chat)!;
    expect(left.id, note.id);
    expect(left.durationMs, note.durationMs);
    expect(left.loudness, note.loudness);
    expect(left.file.existsSync(), isTrue);
    expect(lost.existsSync(), isFalse);

    // Sent, it waits no longer: not here, not in the list, not the next time.
    expect(await stage.bench.done(again.send(left)), isNotNull);
    await stage.bench.wait(const Duration(seconds: 1));
    expect(again.barOf(stage.chat), isNull);
    expect(row().draft, isFalse);
    expect(await stage.bench.done(repository.recordingsLeft()), isEmpty);
    expect(left.file.existsSync(), isFalse);
    again.dispose();
    await stage.close();
  });

  testWidgets('of somebody who signs out no recording stays', (tester) async {
    final stage = await Stage.open(tester);
    final desk = stage.bench.scope.voices.desk;
    await stage.stopped(const Duration(seconds: 2));
    final file = desk.barOf(stage.chat)!.file;
    expect(file.existsSync(), isTrue);
    desk.forgetAll();
    await stage.bench.wait(const Duration(seconds: 1));
    expect(file.existsSync(), isFalse);
    expect(desk.barOf(stage.chat), isNull);
    await stage.close();
  });

  testWidgets('after thirty minutes it stops by itself', (tester) async {
    final stage = await Stage.open(tester);
    await stage.handsFree();
    await tester.pump(const Duration(minutes: 29, seconds: 59));
    expect(stage.phone.count('stop'), 0);
    await tester.pump(const Duration(seconds: 1));
    await stage.bench.wait(ms(500));
    expect(stage.phone.count('stop'), 1);
    expect(stage.delete, findsOneWidget);
    await stage.close();
  });

  testWidgets('the answer it was recorded for goes with it, and the composer is told',
      (tester) async {
    final stage = await Stage.open(tester, show: false);
    await stage.show(replyToSeq: 1);
    expect(stage.busy, isEmpty);
    await stage.stopped(const Duration(seconds: 2));
    expect(stage.busy, [true]);
    await tester.tap(stage.send);
    await stage.bench.wait(const Duration(seconds: 1));
    expect(stage.busy, [true, false]);
    expect(stage.voices.single.replyToSeq, 1);
    expect(stage.sent, [stage.voices.single.clientId]);
    await stage.close();
  });

  testWidgets('while something is recorded no voice plays', (tester) async {
    final stage = await Stage.open(tester);
    final voices = stage.bench.scope.voices;
    Future<void> play() => voices.playFile('one', File('one.m4a'), durationMs: 5000);
    await play();
    expect(voices.now!.playing, isTrue);

    await stage.handsFree();
    expect(voices.now!.playing, isFalse);
    expect(stage.phone.asked.indexOf('pause'), lessThan(stage.phone.asked.indexOf('start')));
    await play();
    expect(stage.phone.count('play'), 1);
    await stage.close();
  });
}

/// A row that has just come takes no presses until then.
abstract final class SakinaMotionGuard {
  static const done = Duration(milliseconds: 340);
}
