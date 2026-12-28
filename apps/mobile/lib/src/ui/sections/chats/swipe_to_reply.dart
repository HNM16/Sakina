// MOTION: GESTURE — the message follows the finger and comes home when let go.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../motion.dart';
import '../../../theme.dart';
import '../../icons.dart';

/// Pull a message to the left to answer it. To the right is the way back.
///
/// The haptic at the threshold is the part that matters most. It lets someone
/// swipe without watching the screen — the phone tells the thumb when to let
/// go — which is how the gesture becomes muscle memory rather than something
/// you have to aim. A sign comes in behind the message and grows at the same
/// point.
///
/// While the finger moves nothing is built and nothing is laid out: the message
/// is only painted further to the side.
class SwipeToReply extends StatefulWidget {
  const SwipeToReply({
    super.key,
    required this.child,
    required this.onReply,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback onReply;

  /// False where nobody can answer — a gesture that leads to a composer they do
  /// not have is a promise the app cannot keep.
  final bool enabled;

  /// How far to drag before releasing triggers a reply, and how far a message
  /// goes at most.
  static const double threshold = 48;
  static const double most = 80;

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply>
    with SingleTickerProviderStateMixin {
  /// How far the message is from its place.
  late final AnimationController _pulled =
      AnimationController.unbounded(vsync: this);

  bool _passed = false;

  /// Which way is "to the left" for this reader: against the way back, which is
  /// the other way round where the writing goes from right to left.
  double _sign = -1;

  @override
  void initState() {
    super.initState();
    _pulled.value = 0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sign = Directionality.of(context) == TextDirection.rtl ? 1 : -1;
  }

  @override
  void didUpdateWidget(SwipeToReply oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _pulled.value != 0) _home();
  }

  @override
  void dispose() {
    _pulled.dispose();
    super.dispose();
  }

  void _onStart(DragStartDetails details) => _pulled.stop();

  void _onUpdate(DragUpdateDetails details) {
    if (!widget.enabled) return;
    final next =
        (_pulled.value + details.delta.dx * _sign).clamp(0.0, SwipeToReply.most);
    final passed = next >= SwipeToReply.threshold;
    if (passed != _passed) {
      _passed = passed;
      // Only on the way in. Buzzing again when someone drags back under the
      // line would make an indecisive thumb feel like a fault.
      if (passed) SakinaHaptics.threshold(context);
    }
    _pulled.value = next;
  }

  void _onEnd(DragEndDetails details) {
    // Fire on release rather than at the threshold: crossing the line is a
    // preview, letting go is the decision. That is what makes the gesture
    // cancellable, which is Nielsen #3.
    final fire = _passed && widget.enabled;
    _home();
    if (fire) widget.onReply();
  }

  void _home() {
    _passed = false;
    if (SakinaMotion.reduced(context)) {
      _pulled.value = 0;
      return;
    }
    _pulled.animateTo(
      0,
      duration: SakinaMotion.swipeHome,
      curve: SakinaMotion.snapBack,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    // The same tree when the gesture is off, so that a message keeps its state
    // when it becomes one that can be answered.
    return RawGestureDetector(
      behavior:
          widget.enabled ? HitTestBehavior.opaque : HitTestBehavior.deferToChild,
      // A screen reader has an action of its own for it on the message.
      excludeFromSemantics: true,
      gestures: {
        if (widget.enabled)
          _TowardsAnswer: GestureRecognizerFactoryWithHandlers<_TowardsAnswer>(
            () => _TowardsAnswer(debugOwner: this),
            (recognizer) => recognizer
              ..sign = _sign
              ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context)
              ..onStart = _onStart
              ..onUpdate = _onUpdate
              ..onEnd = _onEnd
              ..onCancel = _home,
          ),
      },
      child: _Pulled(
        by: _pulled,
        sign: _sign,
        ground: palette.theirs,
        armed: palette.pressed,
        ink: palette.mountain,
        armedInk: palette.ink,
        child: widget.child,
      ),
    );
  }
}

/// A finger that goes up, down or the other way leaves the message to whoever
/// else wants it: the list, or the way back.
class _TowardsAnswer extends HorizontalDragGestureRecognizer {
  _TowardsAnswer({super.debugOwner});

  double sign = -1;

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      globalDistanceMoved * sign > 0 &&
      super.hasSufficientGlobalDistanceToAccept(pointerDeviceKind, deviceTouchSlop);
}

/// Paints the message to the side, and behind it the sign of what letting go
/// will do.
class _Pulled extends SingleChildRenderObjectWidget {
  const _Pulled({
    required this.by,
    required this.sign,
    required this.ground,
    required this.armed,
    required this.ink,
    required this.armedInk,
    required super.child,
  });

  final ValueListenable<double> by;
  final double sign;
  final Color ground;
  final Color armed;
  final Color ink;
  final Color armedInk;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPulled(this);

  @override
  void updateRenderObject(BuildContext context, _RenderPulled renderObject) =>
      renderObject.look = this;
}

class _RenderPulled extends RenderProxyBox {
  _RenderPulled(this._look);

  _Pulled _look;
  set look(_Pulled value) {
    final old = _look;
    _look = value;
    if (attached && old.by != value.by) {
      old.by.removeListener(markNeedsPaint);
      value.by.addListener(markNeedsPaint);
    }
    if (_look.by.value != 0) markNeedsPaint();
  }

  static const double _side = 32;
  static const double _apart = 8;
  static const double _icon = 20;

  /// From how far before the threshold the sign grows, and by how much.
  static const double _grows = 8;
  static const double _more = .25;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _look.by.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _look.by.removeListener(markNeedsPaint);
    super.detach();
  }

  Offset get _moved => Offset(_look.by.value * _look.sign, 0);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(_moved.dx, 0, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: _moved,
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset + _moved);
    final by = _look.by.value;
    if (by <= 0) return;
    final passed = by >= SwipeToReply.threshold;
    final growth =
        ((by - SwipeToReply.threshold + _grows) / _grows).clamp(0.0, 1.0);
    final side = _side * (1 + _more * growth);
    final middle = offset +
        Offset(
          _look.sign < 0
              ? size.width - by + _apart + _side / 2
              : by - _apart - _side / 2,
          size.height / 2,
        );
    context.canvas.drawCircle(
      middle,
      side / 2,
      Paint()..color = passed ? _look.armed : _look.ground,
    );
    const icon = SakinaIcons.reply;
    final sign = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          inherit: false,
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: _icon * side / _side,
          height: 1,
          leadingDistribution: TextLeadingDistribution.even,
          color: passed ? _look.armedInk : _look.ink,
        ),
      ),
    )..layout();
    sign.paint(
      context.canvas,
      middle - Offset(sign.width / 2, math.max(sign.height, 0) / 2),
    );
    sign.dispose();
  }
}
