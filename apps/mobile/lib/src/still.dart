/// Whether anything is moving over the screen, for whoever has something new to
/// show.
///
/// While a page, a sheet, a menu or a section goes its way, only its place and
/// its strength change. What became known meanwhile is built when it has
/// arrived: a page that is built anew on its way stands still for as long as
/// that takes, and that is seen.
///
/// What a person waits for is never held for longer than one movement takes, and
/// nothing is lost: every notifier says once, at the end, that it has news.
library;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

abstract final class Stillness {
  static final _crossing = <Object>{};
  static final _rising = <Object>{};
  static final _once = <Object, _Job>{};
  static final _jobs = <_Job>[];
  static bool _asked = false;

  /// Nothing crosses the screen.
  static bool get now => _crossing.isEmpty;

  /// Nothing crosses it, and nothing smaller moves on it either.
  static bool get deep => now && _rising.isEmpty;

  /// [what] sets out. [small]: it is a part of a page, a message that comes up
  /// say, and only what lies under that page waits for it.
  static void begins(Object what, {bool small = false}) =>
      (small ? _rising : _crossing).add(what);

  /// [what] has arrived, or is gone.
  static void ends(Object what) {
    final moved = _crossing.remove(what);
    if (_rising.remove(what) || moved) _open();
  }

  /// Does [job] as soon as nothing crosses the screen, which is at once when
  /// nothing does. With [deep] it waits for what is small as well.
  ///
  /// Of several with the same [once] only the last is done.
  static void when(VoidCallback job, {Object? once, bool deep = false}) {
    if (deep ? Stillness.deep : now) return job();
    final waits = _Job(job, deep);
    once == null ? _jobs.add(waits) : _once[once] = waits;
  }

  static bool get _waits => _jobs.isNotEmpty || _once.isNotEmpty;

  /// After the frame in which the last of them arrived, so that this frame is
  /// not the one that builds.
  static void _open() {
    if (_asked || !now || !_waits) return;
    _asked = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _asked = false;
        if (!now) return;
        bool may(_Job job) => !job.deep || deep;
        final ready = [..._once.values.where(may), ..._jobs.where(may)];
        _once.removeWhere((_, job) => may(job));
        _jobs.removeWhere(may);
        for (final waiting in ready) {
          waiting.job();
        }
      })
      ..ensureVisualUpdate();
  }
}

class _Job {
  const _Job(this.job, this.deep);

  final VoidCallback job;
  final bool deep;
}

/// Says to [Stillness] that something moves for as long as [animation] does, and
/// for as long as a finger holds it between its two ends.
class Crossing {
  Crossing(this.animation, {this.small = false}) {
    animation.addStatusListener(_look);
    _look(animation.status);
  }

  final Animation<double> animation;
  final bool small;

  void _look(AnimationStatus status) => status.isAnimating
      ? Stillness.begins(this, small: small)
      : Stillness.ends(this);

  void dispose() {
    animation.removeStatusListener(_look);
    Stillness.ends(this);
  }
}

/// For whatever the pages listen to: they are told of news when nothing moves.
mixin SaysWhenStill on ChangeNotifier {
  bool _gone = false;

  @override
  void notifyListeners() => Stillness.when(_say, once: this);

  void _say() {
    if (!_gone) super.notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// A number that runs on while pages move over it: how much of a photo is here,
/// say. The newest is told when they have arrived.
class StillValue<T> extends ValueNotifier<T> with SaysWhenStill {
  StillValue(super.value);
}

/// For a page that asks something when it opens.
extension StillState on State {
  /// `setState` with what came, once nothing moves.
  void takeWhenStill(VoidCallback what) => Stillness.when(() {
        // ignore: invalid_use_of_protected_member
        if (mounted) setState(what);
      });
}

/// A [ListenableBuilder] for a page that others lie over.
///
/// It is built anew when [listenable] has news, and under another page not
/// before everything over it is still: what is not seen has time.
class BuildsWhenStill extends StatefulWidget {
  const BuildsWhenStill({super.key, required this.listenable, required this.builder});

  final Listenable listenable;
  final WidgetBuilder builder;

  @override
  State<BuildsWhenStill> createState() => _BuildsWhenStillState();
}

class _BuildsWhenStillState extends State<BuildsWhenStill> {
  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_changed);
  }

  @override
  void didUpdateWidget(BuildsWhenStill old) {
    super.didUpdateWidget(old);
    if (old.listenable == widget.listenable) return;
    old.listenable.removeListener(_changed);
    widget.listenable.addListener(_changed);
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_changed);
    super.dispose();
  }

  /// A page under another has its tickers off. Asked for and not listened to:
  /// that it is covered or free again is nothing to build it for.
  bool get _covered => !TickerMode.getValuesNotifier(context).value.enabled;

  void _changed() => Stillness.when(
        () {
          if (mounted) setState(() {});
        },
        once: this,
        deep: _covered,
      );

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
