/// The voice message in the thread, over the trial server.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/sections/chats/voice/voice_bars.dart';
import 'package:sakina/src/ui/sections/chats/voice/voice_bubble.dart';

import 'support.dart';

/// The voice of [seconds] that somebody else sent, in the trial's chats.
Future<Message> _theirs(Stage stage, {int seconds = 42}) async {
  final repository = stage.bench.scope.repository;
  for (final chat in repository.chats) {
    await stage.bench.done(repository.openChat(chat.id));
    for (final message in repository.messagesFor(chat.id)) {
      if (message.isVoice &&
          message.senderId != repository.selfId &&
          message.durationMs == seconds * 1000) {
        return message;
      }
    }
  }
  throw StateError('the trial has no voice of $seconds s');
}

/// The button of the bubble. The bubble round it can be pressed too.
final _press = find.descendant(of: find.byType(VoiceBubble), matching: find.byType(SakinaPress));

SakinaPress _button(WidgetTester tester) => tester.widget<SakinaPress>(_press);

final _bars = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is WavePainter);

/// What lies over them and takes a finger.
final _scrubber = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Scrubber');

Future<(Stage, Message)> _open(
  WidgetTester tester, {
  int seconds = 42,
  double text = 1,
  TargetPlatform platform = TargetPlatform.android,
  Size size = const Size(375, 780),
  bool byItself = true,
}) async {
  final stage = await Stage.open(
    tester,
    show: false,
    text: text,
    platform: platform,
    size: size,
  );
  if (!byItself) {
    await stage.bench.done(stage.bench.scope.settings.setAutoLoad(AutoLoad.nothing));
    stage.bench.network.heard('mobile');
  }
  final message = await _theirs(stage, seconds: seconds);
  await stage.show(messages: [message]);
  // A file of the trial's server arrives in pieces over some seconds.
  for (var i = 0; byItself && i < 30; i++) {
    if (await stage.bench.done(stage.bench.scope.media.isCached(message.mediaKey!)) &&
        stage.bench.scope.media.stateOf(message.mediaKey!) == LoadState.here) {
      break;
    }
    await stage.bench.wait(const Duration(seconds: 1));
  }
  await stage.bench.wait(const Duration(milliseconds: 300));
  return (stage, message);
}

/// Presses the button and waits until the phone is asked to play: the file is
/// looked for first.
Future<void> _playPress(Stage stage) async {
  final asked = stage.phone.count('play');
  await stage.tester.tap(_press);
  for (var i = 0; i < 80 && stage.phone.count('play') == asked; i++) {
    await stage.bench.wait(const Duration(milliseconds: 100));
  }
  await stage.bench.wait(const Duration(milliseconds: 300));
}

/// The phone plays up to [ms].
Future<void> _sounds(Stage stage, int ms) async {
  for (var at = 100; at <= ms; at += 100) {
    await stage.phone.say('position', {'id': stage.phone.played!['id'], 'ms': at});
  }
  await stage.tester.pump();
}

void main() {
  for (final (text, width) in [(1.0, 260.0), (1.5, 278.0)]) {
    testWidgets('it is 224 and 36 times the text wide: $width at $text', (tester) async {
      final (stage, _) = await _open(tester, text: text, size: const Size(412, 800));
      expect(tester.getSize(find.byType(VoiceBubble)).width, width);
      expect(tester.getSize(_bars), const Size(158, 20));
      expect(tester.getSize(_press), const Size(48, 48));
      // The bars take a finger over 48 too.
      expect(tester.getSize(_scrubber).width, 158);
      expect(tester.getSize(_scrubber).height, greaterThanOrEqualTo(48));
      expect(_button(tester).mark, const Size.square(44));
      await stage.close();
    });
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('the button on ${platform.name}', (tester) async {
      final (stage, _) = await _open(tester, platform: platform);
      final apple = platform == TargetPlatform.iOS;
      expect(_button(tester).corner, apple ? 14 : 12);
      expect(_button(tester).label, stage.t('kit.play'));
      await _playPress(stage);
      expect(_button(tester).corner, apple ? 14 : 22,
          reason: 'round while it plays, on Android');
      expect(_button(tester).label, stage.t('kit.pause'));
      await stage.close();
    });
  }

  testWidgets('under the bars the length, and while it plays the time that has gone',
      (tester) async {
    final (stage, _) = await _open(tester);
    expect(find.text('0:42'), findsOneWidget);
    await _playPress(stage);
    await _sounds(stage, 7000);
    expect(find.text('0:07'), findsOneWidget);
    expect(find.text('0:42'), findsNothing);
    await stage.close();
  });

  testWidgets('the dot goes when it has been listened to, and opening the chat is not that',
      (tester) async {
    final (stage, message) = await _open(tester);
    final dot = find.bySemanticsLabel(stage.t('kit.unheard'));
    Finder unheard() => find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == stage.t('kit.unheard'),
        );
    expect(dot, findsNothing, reason: 'semantics are off in this test');
    expect(unheard(), findsOneWidget);
    expect(stage.bench.scope.repository.isHeard(message), isFalse);

    await _playPress(stage);
    await _sounds(stage, 31000);
    expect(stage.bench.scope.repository.isHeard(message), isFalse);
    await stage.phone.say('paused', {'id': stage.phone.played!['id'], 'ms': 31000});
    await stage.bench.wait(const Duration(milliseconds: 300));
    expect(unheard(), findsOneWidget);
    await _playPress(stage);
    await _sounds(stage, 31600);
    await stage.bench.wait(const Duration(milliseconds: 500));
    expect(stage.bench.scope.repository.isHeard(message), isTrue);
    await stage.phone.say('paused', {'id': stage.phone.played!['id'], 'ms': 31600});
    await stage.bench.wait(const Duration(milliseconds: 300));
    expect(unheard(), findsNothing);
    await stage.close();
  });

  testWidgets('a press on the bars moves it, a finger drags it, and neither starts it',
      (tester) async {
    final (stage, message) = await _open(tester);
    final voices = stage.bench.scope.voices;
    final bars = tester.getRect(_bars);
    await tester.tapAt(Offset(bars.left + bars.width / 2, bars.center.dy));
    await tester.pump();
    expect(voices.placeOf(message), 21000);
    expect(find.text('0:21'), findsOneWidget);
    expect(stage.phone.count('play'), 0);

    await tester.dragFrom(Offset(bars.left + 2, bars.center.dy), Offset(bars.width, 0));
    await tester.pump();
    expect(voices.placeOf(message), 42000);

    await tester.tapAt(Offset(bars.left + bars.width / 4, bars.center.dy));
    await _playPress(stage);
    expect(stage.phone.played!['ms'], 10500);
    await tester.tapAt(Offset(bars.left + bars.width / 2, bars.center.dy));
    await tester.pump();
    expect(stage.phone.sought, 21000);
    await stage.close();
  });

  testWidgets('without a finger it moves by five seconds: a screen reader, the arrows',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final (stage, message) = await _open(tester);
    final voices = stage.bench.scope.voices;
    final slider = find.semantics.byLabel(stage.t('kit.voice'));
    tester.semantics.increase(slider);
    await tester.pump();
    expect(voices.placeOf(message), 5000);
    tester.semantics.increase(slider);
    await tester.pump();
    tester.semantics.decrease(slider);
    await tester.pump();
    expect(voices.placeOf(message), 5000);
    expect(slider.evaluate().single.getSemanticsData().value, '0:05 / 0:42');

    Focus.of(
      tester.element(find.descendant(of: _scrubber, matching: find.byType(GestureDetector))),
    ).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(voices.placeOf(message), 10000);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(voices.placeOf(message), 5000);
    await stage.close();
    semantics.dispose();
  });

  testWidgets('not on the phone, where nothing loads by itself: the size, and the button fetches',
      (tester) async {
    final (stage, message) = await _open(tester, byItself: false);
    final media = stage.bench.scope.media;
    expect(await stage.bench.done(media.isCached(message.mediaKey!)), isFalse);
    final facts = find.textContaining('0:42, ');
    expect(facts, findsOneWidget);
    expect(_button(tester).label, startsWith(stage.words.t('kit.download', {'size': ''})));

    await _playPress(stage);
    expect(await stage.bench.done(media.isCached(message.mediaKey!)), isTrue);
    expect(stage.phone.count('play'), 1);
    await stage.close();
  });

  testWidgets('where it may, it comes by itself', (tester) async {
    final (stage, message) = await _open(tester);
    expect(await stage.bench.done(stage.bench.scope.media.isCached(message.mediaKey!)), isTrue);
    expect(find.textContaining('0:42, '), findsNothing);
    expect(stage.phone.count('play'), 0);
    await stage.close();
  });

  testWidgets('while it comes the button says what a press does', (tester) async {
    // Asked for: a second press takes that back, and nothing sounds later.
    final (stage, message) = await _open(tester, byItself: false);
    await tester.tap(_press);
    await stage.bench.wait(const Duration(milliseconds: 200));
    expect(stage.bench.scope.voices.now!.loading, isTrue);
    expect(_button(tester).label, startsWith('${stage.t('kit.cancel')}. '));
    expect(_button(tester).label, isNot(contains(stage.t('kit.loading'))));
    await tester.tap(_press);
    await stage.bench.wait(const Duration(seconds: 20));
    expect(stage.phone.count('play'), 0);
    await stage.close();

    // On its way by itself: a press plays it.
    final other = await Stage.open(tester, show: false);
    final coming = await _theirs(other, seconds: 42);
    await other.show(messages: [coming]);
    expect(other.bench.scope.media.stateOf(coming.mediaKey!), LoadState.loading);
    expect(_button(tester).label, '${other.t('kit.play')}. ${other.t('kit.loading')}');
    await _playPress(other);
    expect(other.phone.count('play'), 1);
    await other.close();
  });

  testWidgets('one that does not come says so, and a press asks again', (tester) async {
    final (stage, message) = await _open(tester, byItself: false);
    await stage.bench.offline(true);
    await tester.tap(_press);
    await stage.bench.wait(const Duration(seconds: 5));
    final failed = stage.t('kit.retry');
    expect(find.text(failed), findsOneWidget);
    expect(_button(tester).label, '${stage.t('kit.not_downloaded')}. $failed');

    await stage.bench.offline(false);
    await _playPress(stage);
    expect(find.text(failed), findsNothing);
    expect(stage.phone.count('play'), 1);
    await stage.close();
  });

  testWidgets('one on its way up has a cross, which takes it back', (tester) async {
    final stage = await Stage.open(tester);
    await stage.bench.offline(true);
    await stage.stopped(const Duration(seconds: 2));
    await tester.tap(stage.send);
    await stage.bench.wait(const Duration(seconds: 1));
    final message = stage.voices.single;
    await stage.show(messages: [message]);

    expect(_button(tester).label, startsWith('${stage.t('kit.cancel')}. '));
    await tester.tap(_press);
    await stage.bench.wait(const Duration(seconds: 1));
    expect(stage.voices, isEmpty);
    await stage.close();
  });

  testWidgets('while it plays only the bars are painted, and nothing is built', (tester) async {
    final (stage, _) = await _open(tester);
    await _playPress(stage);
    await _sounds(stage, 1200);

    final built = <String>[];
    final painted = <String>[];
    debugOnRebuildDirtyWidget = (e, _) => built.add(e.widget.runtimeType.toString());
    debugOnProfilePaint = (object) => painted.add(switch (object) {
          RenderCustomPaint(:final painter?) => painter.runtimeType.toString(),
          _ => object.runtimeType.toString(),
        });
    // Within one second: the words stay.
    for (var at = 1300; at <= 1800; at += 100) {
      await stage.phone.say('position', {'id': stage.phone.played!['id'], 'ms': at});
      await tester.pump(const Duration(milliseconds: 50));
    }
    debugOnRebuildDirtyWidget = null;
    debugOnProfilePaint = null;
    expect(built, isEmpty);
    expect(painted.toSet(), {'WavePainter'});
    expect(painted, hasLength(6));
    await stage.close();
  });
}
