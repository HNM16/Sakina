/// What the trial app says about its frames, from frames made up here.
library;

import 'dart:convert';
import 'dart:ui' show FrameTiming;

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/demo/demo_state.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/demo/frame_counter.dart';

/// A frame that began at [at] and took [work] on the way to the screen, all in
/// milliseconds.
FrameTiming _frame(int number, double at, {double work = 3}) {
  int us(double ms) => (ms * 1000).round();
  return FrameTiming(
    vsyncStart: us(at),
    buildStart: us(at),
    buildFinish: us(at + work),
    rasterStart: us(at + work),
    rasterFinish: us(at + work + 2),
    rasterFinishWallTime: us(at + work + 2),
    frameNumber: number,
  );
}

const _due = 1000 / 120;

void main() {
  late FrameCounter counter;
  setUp(() => counter = FrameCounter()..refresh = 120);

  /// Frames from [first] on that begin at [times]; the last leads to nothing.
  void moved(Movement what, int first, List<double> times) {
    for (var i = 0; i < times.length; i++) {
      counter.mark(first + i, what, follows: i < times.length - 1);
    }
    counter.read([
      for (final (i, at) in times.indexed) _frame(first + i, at),
    ]);
  }

  test('a movement with every frame in time', () {
    moved(Movement.open, 1, [for (var i = 0; i <= 36; i++) i * _due]);
    final seen = counter[Movement.open]!;
    expect(seen.rate, closeTo(120, 0.1));
    expect((seen.times, seen.frames, seen.missed), (1, 37, 0));
    expect(seen.longest.inMilliseconds, 8);
  });

  test('a pause is counted by the refreshes that passed in it', () {
    moved(Movement.open, 1, [0, _due, _due * 2, _due * 6, _due * 7]);
    final seen = counter[Movement.open]!;
    expect(seen.missed, 3);
    expect(seen.longest.inMilliseconds, 33);
    expect(seen.rate, closeTo(4 * 1000 / (_due * 7), 0.1));
  });

  test('a screen that says 120 and draws 60 is seen', () {
    moved(Movement.sheet, 1, [for (var i = 0; i < 20; i++) i * _due * 2]);
    final seen = counter[Movement.sheet]!;
    expect(seen.rate, closeTo(60, 0.1));
    expect(seen.missed, 19);
  });

  test('a finger that rests is not a pause, a long frame under it is', () {
    counter
      ..mark(1, Movement.back, follows: false)
      ..mark(2, Movement.back, follows: false)
      ..mark(3, Movement.back, follows: false)
      ..read([_frame(1, 0), _frame(2, 700), _frame(3, 1400, work: 20)]);
    final seen = counter[Movement.back]!;
    expect(seen.rate, isNull);
    expect((seen.times, seen.frames, seen.missed), (1, 3, 2));
    expect(seen.longest.inMilliseconds, 20);
  });

  test('two movements are two, also when they are the same', () {
    moved(Movement.open, 1, [0, _due]);
    counter.read([_frame(3, 500)]);
    moved(Movement.open, 4, [900, 900 + _due]);
    expect(counter[Movement.open]!.times, 2);
    expect(counter[Movement.open]!.missed, 0);
  });

  test('an app that was left in the middle did not stand still', () {
    moved(Movement.scroll, 1, [0, _due, 60000, 60000 + _due]);
    expect(counter[Movement.scroll]!.missed, 0);
  });

  test('the page is told of movements only, and can begin anew', () {
    var told = 0;
    counter
      ..addListener(() => told++)
      ..read([_frame(1, 0)]);
    expect(told, 0);
    moved(Movement.open, 2, [100, 100 + _due]);
    expect(told, 1);
    counter.clear();
    expect(counter[Movement.open], isNull);
  });

  test('the long chat is made again and not written down', () {
    final state = DemoState.fresh(DateTime(2026, 12, 27, 14));
    final long = state.chats[demoChatIds['long']]!;
    expect(long.messages, hasLength(demoLongLength));
    long.messages.add({...long.messages.last, 'seq': demoLongLength + 1});
    final written = jsonEncode(state.toJson());
    expect(written.length, lessThan(40000));

    final again = DemoState.fromJson(jsonDecode(written) as Map<String, dynamic>)
        .chats[demoChatIds['long']]!;
    expect(again.messages.map((m) => m['seq']),
        [for (var seq = 1; seq <= demoLongLength + 1; seq++) seq]);
    expect(again.messages, long.messages);
  });
}
