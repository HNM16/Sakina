// MOTION: PAGE — a page comes over the whole width, and Back follows the finger.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;

import '../layout.dart';
import '../motion.dart';
import '../still.dart';
import '../theme.dart';
import 'moving.dart';

/// How one page goes over another, everywhere in the app.
///
/// The new page comes the full width from the trailing side while the page
/// beneath it goes a third of the width the other way under a dark that grows
/// as it is covered. Back is the same picture the other way round, by a button,
/// under a finger from the leading edge, or by the phone's own Back.
///
/// The controller of a page holds *where the page is*, not how far along its
/// time is: 0 is one width away, 1 is in place. The curve is in the
/// [SakinaRun] that drives it. That is what lets a finger or a Back take a
/// page that is still on its way from exactly where it is.
///
/// Registered in the theme for every platform, so a plain [MaterialPageRoute]
/// has it too.
class SakinaPageTransitions extends PageTransitionsBuilder {
  const SakinaPageTransitions();

  /// The width of the strip in which Back under a finger can start. Swipes on
  /// what lies inside a page start outside it.
  static const double edgeWidth = 20;

  @override
  Duration get transitionDuration => SakinaMotion.page;

  @override
  Duration get reverseTransitionDuration => SakinaMotion.page;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      _PagePicture(
        route: route,
        animation: animation,
        above: secondaryAnimation,
        child: child,
      );
}

/// A page of the app. It lies over the shell and its tab bar.
///
/// A [fullscreenDialog] has a cross and not an arrow: it moves the same, and
/// under a finger it gives like a page that asks before it closes.
class SakinaPageRoute<T> extends PageRoute<T>
    with MaterialRouteTransitionMixin<T> {
  SakinaPageRoute({
    required this.builder,
    super.settings,
    super.fullscreenDialog,
  });

  final WidgetBuilder builder;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => SakinaMotion.page;

  @override
  Duration get reverseTransitionDuration => SakinaMotion.page;

  @override
  Widget buildContent(BuildContext context) =>
      // No picture flies from page to page, so nothing looks for one.
      HeroMode(enabled: false, child: builder(context));

  @override
  Simulation createSimulation({required bool forward}) => forward
      ? _open(navigator!.context)
      : _close(navigator!.context, from: controller!.value);

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      nextRoute is SakinaPageRoute || super.canTransitionTo(nextRoute);

  @override
  bool canTransitionFrom(TransitionRoute<dynamic> previousRoute) =>
      previousRoute is PageRoute;

  final _picture = KeptPicture();

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      _picture.of(
        animation,
        secondaryAnimation,
        child,
        () => const SakinaPageTransitions()
            .buildTransitions(this, context, animation, secondaryAnimation, child),
      );
}

/// The first page of the app: [over] when there is one, and [under] otherwise.
///
/// Somebody who signs in sees the app come over the sign-in page the way any
/// page comes, and somebody who signs out sees it go the same way back. Nobody
/// opened [over], so it has no Back of its own and no finger takes it: it goes
/// when it is taken away. What cannot be seen is not built.
class SakinaFirstPage extends StatefulWidget {
  const SakinaFirstPage({super.key, required this.under, this.over});

  final Widget under;
  final Widget? over;

  @override
  State<SakinaFirstPage> createState() => _SakinaFirstPageState();
}

class _SakinaFirstPageState extends State<SakinaFirstPage>
    with SingleTickerProviderStateMixin {
  /// What lies over, also while it is on its way out.
  late Widget? _over = widget.over;

  /// Where it is: 0 is one width away, 1 is in place.
  late final AnimationController _place = AnimationController(
    vsync: this,
    value: widget.over == null ? 0 : 1,
  )..addStatusListener(_onStatus);
  late final Crossing _crossing = Crossing(_place);

  @override
  void initState() {
    super.initState();
    _crossing;
  }

  @override
  void didUpdateWidget(SakinaFirstPage old) {
    super.didUpdateWidget(old);
    final over = widget.over;
    if (over != null) _over = over;
    if ((over == null) == (old.over == null)) return;
    if (SakinaMotion.reduced(context)) {
      _place.value = over == null ? 0 : 1;
    } else if (over == null) {
      _place.animateBackWith(_way(0));
    } else {
      _place.animateWith(_way(1));
    }
  }

  /// The frame that builds what comes into view is this one, so the time starts
  /// with the next.
  SakinaRun _way(double to) => SakinaRun(
        from: _place.value,
        to: to,
        time: SakinaMotion.page,
        curve: SakinaMotion.pageCurve,
      );

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) _over = null;
    // In the middle of an update the build is on its way as it is.
    if (!status.isAnimating && mounted) setState(() {});
  }

  @override
  void dispose() {
    _crossing.dispose();
    _place.dispose();
    super.dispose();
  }

  Widget _page({
    required bool stays,
    required double Function(double place) at,
    required Widget child,
  }) {
    final back = Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    return Moved.aside(
      on: _place,
      by: (size) => Offset(at(_place.value) * back * size.width, 0),
      child: TickerMode(
        enabled: stays,
        // The one that goes lets go of the keyboard with it.
        child: ExcludeFocus(
          excluding: !stays,
          child: ExcludeSemantics(excluding: !stays, child: child),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final over = _over;
    final moves = _place.isAnimating;
    final stays = widget.over != null;
    final media = MediaQuery.of(context);

    return AbsorbPointer(
      absorbing: moves,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (over == null || moves)
            KeyedSubtree(
              key: const ValueKey('under'),
              child: _page(
                stays: !stays,
                at: (place) => -place * _PagePicture.aside,
                child: widget.under,
              ),
            ),
          if (over != null) ...[
            CustomPaint(
              painter: _UnderPainter(
                page: _place,
                dim: SakinaPalette.of(context).pageDim,
                shadow: isApple(context) ? SakinaPalette.of(context).viewer : null,
                direction: Directionality.of(context),
              ),
            ),
            KeyedSubtree(
              key: const ValueKey('over'),
              child: _page(
                stays: stays,
                at: (place) => 1 - place,
                // The keyboard of the page beneath is going down meanwhile, and
                // this one is not laid out again for every step of that.
                child: MediaQuery(
                  data: moves
                      ? media.copyWith(
                          viewInsets: EdgeInsets.zero,
                          padding: media.viewPadding,
                        )
                      : media,
                  child: over,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

SakinaRun _open(BuildContext context) => SakinaMotion.reduced(context)
    ? _atOnce(1)
    : SakinaArrival(
        from: 0,
        to: 1,
        time: SakinaMotion.page,
        curve: SakinaMotion.pageCurve,
      );

/// Back by a button, from wherever the page is.
SakinaRun _close(BuildContext context, {required double from}) =>
    SakinaMotion.reduced(context)
        ? _atOnce(0)
        : SakinaRun(
            from: from,
            to: 0,
            time: SakinaRun.share(
              SakinaMotion.page,
              from,
              least: SakinaMotion.pageLeaveLeast,
            ),
            curve: SakinaMotion.pageCurve,
          );

SakinaRun _atOnce(double place) => SakinaRun(
      from: place,
      to: place,
      time: Duration.zero,
      curve: SakinaMotion.pageCurve,
    );

/// Where a page and what is under it are drawn, and whose finger it is.
class _PagePicture extends StatefulWidget {
  const _PagePicture({
    required this.route,
    required this.animation,
    required this.above,
    required this.child,
  });

  final PageRoute<dynamic> route;
  final Animation<double> animation;

  /// The page that lies over this one.
  final Animation<double> above;

  final Widget child;

  /// How far the page beneath goes aside, in widths.
  static const double aside = 1 / 3;

  /// Let go further than this, in widths, and the page leaves.
  static const double far = 1 / 3;

  /// Or faster than this, in widths a second.
  static const double flick = 1;

  /// How much of the finger's way a page gives that asks before it closes.
  static const double give = 1 / 3;

  @override
  State<_PagePicture> createState() => _PagePictureState();
}

class _PagePictureState extends State<_PagePicture> with WidgetsBindingObserver {
  /// How far away the page was when the finger took it, 0 to 1. Null while no
  /// finger has it.
  double? _taken;

  /// The navigator that was told of the finger.
  NavigatorState? _told;

  /// Whether the page asks before it closes. Settled when the finger takes it.
  bool _asks = false;

  final _held = ValueNotifier<bool>(false);
  Timer? _guard;

  /// From the moment a finger takes the page until it is in place again.
  bool _touched = false;

  PageRoute<dynamic> get _route => widget.route;

  // ignore: invalid_use_of_protected_member
  AnimationController get _controller => _route.controller!;

  late final _EdgeDrag _drag = _EdgeDrag(
    debugOwner: this,
    mayStart: _mayStart,
    onStart: _take,
    onMove: _follow,
    onEnd: _letGo,
    onCancel: () => _letGo(0, double.negativeInfinity),
  );

  bool _begun = false;

  late final Crossing _crossing;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.animation.addStatusListener(_onOwn);
    widget.above.addStatusListener(_onAbove);
    _crossing = Crossing(widget.animation);
    // Asked of the route and not of its controller: with nothing to move that
    // one has arrived before the page is first built.
    if (!_route.isFirst) _guardTaps();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_begun) return;
    _begun = true;
    if (_route is SakinaPageRoute) return;
    // A route that is not ours starts on Flutter's own even clock. The frame
    // that builds the page is this one, so the time starts with the next.
    if (_controller.status == AnimationStatus.forward) {
      _controller.animateWith(
        SakinaMotion.reduced(context)
            ? _atOnce(1)
            : SakinaRun(
                from: 0,
                to: 1,
                time: SakinaMotion.page,
                curve: SakinaMotion.pageCurve,
              ),
      );
    }
    _controller.addStatusListener(_onForeign);
  }

  @override
  void didUpdateWidget(_PagePicture old) {
    super.didUpdateWidget(old);
    if (old.animation != widget.animation) {
      old.animation.removeStatusListener(_onOwn);
      widget.animation.addStatusListener(_onOwn);
    }
    if (old.above != widget.above) {
      old.above.removeStatusListener(_onAbove);
      widget.above.addStatusListener(_onAbove);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.animation.removeStatusListener(_onOwn);
    widget.above.removeStatusListener(_onAbove);
    _crossing.dispose();
    _guard?.cancel();
    _held.dispose();
    _drag.dispose();
    if (_told case final navigator?) {
      // Building is no time to tell it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (navigator.mounted) navigator.didStopUserGesture();
      });
    }
    super.dispose();
  }

  void _onForeign(AnimationStatus status) {
    if (status == AnimationStatus.reverse) {
      _controller.animateBackWith(_close(context, from: _controller.value));
    }
  }

  /// Whether the page stands still inside, and what it is told of the keyboard,
  /// goes by where the pages stand and not by how far they have come.
  void _onOwn(AnimationStatus status) => _look();

  /// This page comes into view again when the one above it begins to leave.
  void _onAbove(AnimationStatus status) {
    if (status == AnimationStatus.reverse) _guardTaps();
    _look();
  }

  void _look() => rebuildSoon(this);

  void _guardTaps() {
    _held.value = true;
    _guard?.cancel();
    _guard = Timer(SakinaMotion.tapGuard, () => _held.value = false);
  }

  // --------------------------------------------------------------------
  // The finger
  // --------------------------------------------------------------------

  bool _mayStart() =>
      _route.isCurrent &&
      !_route.isFirst &&
      _controller.status != AnimationStatus.reverse &&
      !_route.navigator!.userGestureInProgress;

  /// Whether Back means something else to this page than going away.
  bool get _asksFirst =>
      _route.willHandlePopInternally ||
      _route.popDisposition == RoutePopDisposition.doNotPop;

  void _take() {
    _asks = _route.fullscreenDialog || _asksFirst;
    _touched = true;
    _taken = 1 - _controller.value;
    _controller.stop();
    _told = _route.navigator!..didStartUserGesture();
  }

  /// [way] is how far the finger has gone since the page was taken, in widths.
  void _follow(double way) {
    final taken = _taken;
    if (taken == null || !_route.isCurrent || SakinaMotion.reduced(context)) {
      return;
    }
    _stand(taken + way * (_asks ? _PagePicture.give : 1));
  }

  void _stand(double gone) {
    _controller.value = 1 - gone.clamp(0.0, 1.0);
  }

  /// [way] is the finger's whole way in widths, [pace] its speed at the end in
  /// widths a second, both in the direction of Back.
  void _letGo(double way, double pace) {
    final taken = _taken;
    if (taken == null) return;
    // Something else moved the pages meanwhile.
    if (_route.isCurrent) {
      final leaves = pace.abs() > _PagePicture.flick
          ? pace > 0
          : taken + way > _PagePicture.far;
      if (leaves && !_asks) {
        _leave();
      } else {
        _comeHome();
        if (leaves) unawaited(_route.navigator!.maybePop());
      }
    }
    _taken = null;
    _told?.didStopUserGesture();
    _told = null;
  }

  void _leave() {
    // Back pops the page; the way it goes from here is ours.
    _route.navigator!.pop();
    if (!_controller.isAnimating || SakinaMotion.reduced(context)) return;
    final left = _controller.value;
    _controller.animateBackWith(
      SakinaRun(
        from: left,
        to: 0,
        time: SakinaRun.share(
          SakinaMotion.pageLeave,
          left,
          least: SakinaMotion.pageLeaveLeast,
        ),
        curve: SakinaMotion.pageCurve,
      ),
    );
  }

  void _comeHome() {
    final gone = 1 - _controller.value;
    if (gone == 0) {
      _touched = false;
      return;
    }
    if (SakinaMotion.reduced(context)) {
      _controller.value = 1;
      return;
    }
    _controller.animateWith(
      SakinaRun(
        from: _controller.value,
        to: 1,
        time: SakinaRun.share(
          SakinaMotion.pageHome,
          gone,
          least: SakinaMotion.pageHomeLeast,
        ),
        curve: SakinaMotion.pageCurve,
      ),
    );
  }

  // --------------------------------------------------------------------
  // Android's Back that shows where it leads
  // --------------------------------------------------------------------

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    // A press of a button has no way to follow. A page that asks is asked by
    // the navigator when the gesture is done.
    if (backEvent.isButtonEvent ||
        !_mayStart() ||
        _asksFirst ||
        SakinaMotion.reduced(context)) {
      return false;
    }
    _take();
    _asks = false;
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_taken == null || !_route.isCurrent) return;
    // One that was still opening is not pushed back into place first.
    _stand(math.max(_taken!, backEvent.progress));
  }

  @override
  void handleCommitBackGesture() => _letGo(1, double.infinity);

  @override
  void handleCancelBackGesture() => _letGo(0, double.negativeInfinity);

  // --------------------------------------------------------------------

  /// The page keeps the last it saw of the keyboard.
  ///
  /// The keyboard goes when a page leaves, and the page and the one under it
  /// would be laid out again for every step of that. So a page that is leaving,
  /// or is under another one, keeps the last it saw while it was on top.
  bool get _keeps {
    if (_taken == null && widget.animation.isCompleted) _touched = false;
    return _touched ||
        widget.animation.status == AnimationStatus.reverse ||
        !widget.above.isDismissed;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final direction = Directionality.of(context);
    final back = direction == TextDirection.rtl ? -1.0 : 1.0;
    final edges = MediaQuery.viewPaddingOf(context);
    _drag.back = back;

    return Stack(
      fit: StackFit.expand,
      children: [
        CustomPaint(
          painter: _UnderPainter(
            page: widget.animation,
            dim: palette.pageDim,
            shadow: isApple(context) ? palette.viewer : null,
            direction: direction,
          ),
        ),
        Moved.aside(
          on: Listenable.merge([widget.animation, widget.above]),
          by: (size) => Offset(
            ((1 - widget.animation.value) -
                    widget.above.value * _PagePicture.aside) *
                back *
                size.width,
            0,
          ),
          child: ValueListenableBuilder<bool>(
            valueListenable: _held,
            builder: (context, held, child) =>
                AbsorbPointer(absorbing: held, child: child),
            // A page that leaves, or has another one over it, stands still
            // inside: what a tap left on it would have it painted again for
            // every frame of the way.
            child: TickerMode(
              enabled: widget.above.isDismissed &&
                  widget.animation.status != AnimationStatus.reverse,
              child: _LastKeyboard(
                keeps: _keeps,
                child: RouteHere(route: _route, child: widget.child),
              ),
            ),
          ),
        ),
        // Over the page, so that it can be taken while it takes no taps. It has
        // nothing to say: the way back a screen reader finds is the button in
        // the corner.
        PositionedDirectional(
          start: 0,
          top: 0,
          bottom: 0,
          width: math.max(
            SakinaPageTransitions.edgeWidth,
            back > 0 ? edges.left : edges.right,
          ),
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (event) {
              _drag
                ..width = context.size?.width ?? 1
                ..addPointer(event);
            },
          ),
        ),
      ],
    );
  }
}

/// What a page is told of the keyboard: how it is, or the last it saw.
class _LastKeyboard extends StatefulWidget {
  const _LastKeyboard({required this.keeps, required this.child});

  final bool keeps;
  final Widget child;

  @override
  State<_LastKeyboard> createState() => _LastKeyboardState();
}

class _LastKeyboardState extends State<_LastKeyboard> {
  EdgeInsets _seen = EdgeInsets.zero;

  @override
  Widget build(BuildContext context) {
    var media = MediaQuery.of(context);
    if (!widget.keeps) _seen = media.viewInsets;
    if (_seen != media.viewInsets) {
      final edge = media.viewPadding;
      media = media.copyWith(
        viewInsets: _seen,
        padding: EdgeInsets.fromLTRB(
          math.max(0, edge.left - _seen.left),
          math.max(0, edge.top - _seen.top),
          math.max(0, edge.right - _seen.right),
          math.max(0, edge.bottom - _seen.bottom),
        ),
      );
    }
    return MediaQuery(data: media, child: widget.child);
  }
}

/// The dark over what the moving page has not covered yet, and on iPhone the
/// soft edge of the page itself.
///
/// One plain rectangle and one gradient, never a layer of its own: the page
/// under it is not touched.
class _UnderPainter extends CustomPainter {
  _UnderPainter({
    required this.page,
    required this.dim,
    required this.shadow,
    required this.direction,
  }) : super(repaint: page);

  final Animation<double> page;
  final Color dim;
  final Color? shadow;
  final TextDirection direction;

  /// A shadow of 24 soft and 8 aside, at 30%, as it falls off from the edge of
  /// the page: how far from the edge, of [_reach], and how strong.
  static const double _reach = 32;
  static const _fall = [(0.0, .224), (.25, .150), (.5, .076), (.75, .025), (1.0, 0.0)];

  /// How dark it is when the page is [gone] of a width away.
  static double strength(double gone) => 1 - gone * gone * gone;

  @override
  void paint(Canvas canvas, Size size) {
    final gone = 1 - page.value;
    if (gone <= 0 || gone >= 1) return;
    final open = gone * size.width;
    final rtl = direction == TextDirection.rtl;

    canvas.drawRect(
      Rect.fromLTWH(rtl ? size.width - open : 0, 0, open, size.height),
      Paint()..color = dim.withValues(alpha: dim.a * strength(gone)),
    );

    final shadow = this.shadow;
    if (shadow == null) return;
    final edge = rtl ? size.width - open : open;
    final far = rtl ? edge + _reach : edge - _reach;
    canvas.drawRect(
      Rect.fromLTRB(math.min(edge, far), 0, math.max(edge, far), size.height),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(edge, 0),
          Offset(far, 0),
          [for (final (_, alpha) in _fall) shadow.withValues(alpha: alpha)],
          [for (final (at, _) in _fall) at],
        ),
    );
  }

  @override
  bool shouldRepaint(_UnderPainter old) =>
      old.page != page ||
      old.dim != dim ||
      old.shadow != shadow ||
      old.direction != direction;
}

/// A finger going sideways from the leading edge.
///
/// It says yes after [slop] mostly sideways, and gives way at once to a finger
/// that goes up, down or outwards. Distances are in widths of the page, in the
/// direction of Back.
class _EdgeDrag extends OneSequenceGestureRecognizer {
  _EdgeDrag({
    super.debugOwner,
    required this.mayStart,
    required this.onStart,
    required this.onMove,
    required this.onEnd,
    required this.onCancel,
  });

  static const double slop = 10;

  /// How much more sideways than up or down.
  static const double sideways = 1.5;

  final bool Function() mayStart;
  final VoidCallback onStart;
  final ValueChanged<double> onMove;
  final void Function(double way, double pace) onEnd;
  final VoidCallback onCancel;

  double width = 1;

  /// Which way Back is: 1 to the right, -1 to the left.
  double back = 1;

  int _pointer = -1;
  VelocityTracker? _pace;
  Offset _from = Offset.zero;
  double _way = 0;
  bool _won = false;
  bool _live = false;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _pace == null && mayStart() && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    _from = event.position;
    _way = 0;
    _pace = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.position);
  }

  /// A second finger changes nothing for the first.
  @override
  void handleNonAllowedPointer(PointerDownEvent event) {}

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      _pace?.addPosition(event.timeStamp, event.position);
      final moved = event.position - _from;
      _way = moved.dx * back;
      if (_live) {
        onMove((_way - slop) / width);
      } else {
        _judge(_way, moved.dy.abs());
      }
    } else if (event is PointerUpEvent) {
      if (_live) {
        _live = false;
        final pace = _pace!.getVelocity().pixelsPerSecond.dx * back;
        onEnd(_way / width, pace / width);
      } else {
        resolve(GestureDisposition.rejected);
      }
      stopTrackingPointer(event.pointer);
    } else if (event is PointerCancelEvent) {
      if (_live) {
        _live = false;
        onCancel();
      }
      stopTrackingPointer(event.pointer);
    }
  }

  void _judge(double way, double upDown) {
    if (way < -slop || (upDown > slop && upDown >= way.abs())) {
      resolve(GestureDisposition.rejected);
      // Nobody else may have wanted it, and then nobody says so.
      if (_won) stopTrackingPointer(_pointer);
    } else if (way > slop && way >= upDown * sideways) {
      if (_won) {
        _begin();
      } else {
        resolve(GestureDisposition.accepted);
      }
    }
  }

  void _begin() {
    if (_live || !mayStart()) return;
    _live = true;
    onStart();
    onMove((_way - slop) / width);
  }

  @override
  void acceptGesture(int pointer) {
    super.acceptGesture(pointer);
    _won = true;
    if (_way > slop) _begin();
  }

  @override
  void rejectGesture(int pointer) {
    super.rejectGesture(pointer);
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _pace = null;
    _won = false;
    if (_live) {
      _live = false;
      onCancel();
    }
  }

  @override
  String get debugDescription => 'back under the finger';
}
