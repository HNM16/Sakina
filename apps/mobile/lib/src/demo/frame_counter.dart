/// Counts the frames of every movement on the phone the trial app runs on.
///
/// It changes no movement and draws nothing: it is told by the engine, about
/// once a second, when each frame began and how long it took.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FramePhase;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../ui/shell.dart';

/// What can be moving, in the order it is asked to be tried.
enum Movement { open, back, sections, sheet, scroll }

/// What was counted of one movement.
class MovementFrames {
  /// How many times it was seen.
  int times = 0;
  int frames = 0;

  /// Refreshes of the screen that passed without a new picture.
  int missed = 0;

  /// The longest one picture stayed where the next was due.
  Duration longest = Duration.zero;

  /// The steps from one frame to the next that followed by themselves, and the
  /// time they took. A frame that waited for the finger is not among them.
  int steps = 0;
  Duration moving = Duration.zero;

  /// Frames a second while it moved by itself, or null when it never did.
  double? get rate => steps == 0 || moving == Duration.zero
      ? null
      : steps * Duration.microsecondsPerSecond / moving.inMicroseconds;
}

/// The name of the page with the results, which is not itself counted.
const framesPageName = 'frames';

typedef _Mark = ({Movement what, bool follows, double refresh});

class FrameCounter extends ChangeNotifier {
  late final NavigatorObserver observer = _Pages(this);

  final Map<Movement, MovementFrames> _seen = {};

  /// What was moving in each frame the engine has not reported yet.
  final Map<int, _Mark> _marks = {};

  /// The pages and sheets that are open or on their way out.
  final List<TransitionRoute<dynamic>> _routes = [];
  Animation<double>? _strip;
  bool _finger = false;
  bool _scrolling = false;
  Movement? _last;

  FrameTiming? _before;
  _Mark? _beforeMark;

  /// How often the screen says it draws.
  double refresh = 60;

  MovementFrames? operator [](Movement what) => _seen[what];

  bool _counting = false;

  void start() {
    if (_counting) return;
    _counting = true;
    SchedulerBinding.instance
      ..addPersistentFrameCallback((_) => _onFrame())
      ..addTimingsCallback(read);
  }

  void clear() {
    _seen.clear();
    _marks.clear();
    _before = null;
    _beforeMark = null;
    notifyListeners();
  }

  // --------------------------------------------------------------- what moves

  /// What moves at this moment, or null when nothing does.
  @visibleForTesting
  Movement? get now {
    for (final route in _routes.reversed) {
      final animation = route.animation;
      if (animation == null || !animation.isAnimating && !_finger) continue;
      if (route is! PageRoute) return Movement.sheet;
      return _finger || animation.status == AnimationStatus.reverse
          ? Movement.back
          : Movement.open;
    }
    if (_strip?.isAnimating ?? false) return Movement.sections;
    return _scrolling ? Movement.scroll : null;
  }

  bool onNotification(Notification notification) {
    switch (notification) {
      case SectionLeaves(:final strip):
        _strip = strip;
      case ScrollStartNotification(:final metrics):
        _scrolling = metrics.axis == Axis.vertical;
      case ScrollEndNotification():
        _scrolling = false;
    }
    return false;
  }

  void _onFrame() {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view != null && view.display.refreshRate > 0) refresh = view.display.refreshRate;

    // The frame after the last step belongs to it too: what was put off until
    // the movement was over is done there.
    final now = this.now;
    final what = now ?? _last;
    _last = now;
    if (what == null) return;
    mark(
      WidgetsBinding.instance.platformDispatcher.frameData.frameNumber,
      what,
      follows: SchedulerBinding.instance.hasScheduledFrame,
    );
  }

  /// Notes that [what] moved in the frame [number], and whether the next frame
  /// [follows] by itself.
  @visibleForTesting
  void mark(int number, Movement what, {required bool follows}) =>
      _marks[number] = (what: what, follows: follows, refresh: refresh);

  // ------------------------------------------------------------- what it took

  @visibleForTesting
  void read(List<FrameTiming> timings) {
    var counted = false;
    for (final timing in timings) {
      final mark = _marks.remove(timing.frameNumber);
      if (mark != null) {
        _count(timing, mark);
        counted = true;
      }
      _before = timing;
      _beforeMark = mark;
    }
    // Only for a movement, or the page with the results would draw itself again
    // for ever.
    if (counted) notifyListeners();
  }

  void _count(FrameTiming timing, _Mark mark) {
    final seen = _seen[mark.what] ??= MovementFrames();
    final due = Duration.microsecondsPerSecond / mark.refresh;
    seen.frames += 1;

    final before = _before;
    final last = _beforeMark;
    if (before == null || last?.what != mark.what) {
      seen.times += 1;
    } else if (last!.follows) {
      final step = timing.timestampInMicroseconds(FramePhase.vsyncStart) -
          before.timestampInMicroseconds(FramePhase.vsyncStart);
      // The app was left in the middle of it.
      if (step < Duration.microsecondsPerSecond * 2) {
        seen
          ..steps += 1
          ..moving += Duration(microseconds: step);
        _wait(seen, step, (step / due).round() - 1);
      }
    }
    if (!mark.follows) {
      final work = math.max(
        timing.buildDuration.inMicroseconds,
        timing.rasterDuration.inMicroseconds,
      );
      _wait(seen, work, work ~/ due);
    }
  }

  void _wait(MovementFrames seen, int time, int missed) {
    seen.missed += math.max(0, missed);
    if (time > seen.longest.inMicroseconds) seen.longest = Duration(microseconds: time);
  }
}

class _Pages extends NavigatorObserver {
  _Pages(this.counter);

  final FrameCounter counter;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (previousRoute == null || route is! TransitionRoute) return;
    if (route.settings.name == framesPageName) return;
    counter._routes.add(route);
    unawaited(route.completed.whenComplete(() => counter._routes.remove(route)));
  }

  @override
  void didStartUserGesture(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      counter._finger = counter._routes.contains(route);

  @override
  void didStopUserGesture() => counter._finger = false;
}
