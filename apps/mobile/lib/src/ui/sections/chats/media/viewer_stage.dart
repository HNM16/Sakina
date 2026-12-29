// MOTION: PAGE — the picture grows out of the message it was in and goes back
// into it: only its place, size and strength change.
// MOTION: GESTURE — two fingers enlarge it, one moves it when it is enlarged,
// and a pull up or down takes it away.
//
// The stage of the viewer: where the picture stands and what a finger does with
// it. Nothing here is built or laid out while something moves; the picture is
// painted at another place and size.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../motion.dart';
import '../../../../still.dart';

/// Where the picture is, moved by fingers or by buttons.
class ViewerView extends ChangeNotifier {
  double _scale = 1;
  Offset _pan = Offset.zero;
  double _pull = 0;

  double get scale => _scale;
  Offset get pan => _pan;

  /// How far it has been pulled down, or up where negative.
  double get pull => _pull;

  bool get enlarged => _scale > 1.001;

  /// Two presses and the button enlarge it so far.
  static const double near = 2.5;

  /// And two fingers so far.
  static const double most = 4;

  /// A pull closes only after so many pixels.
  static const double closeAfter = 24;

  /// And with at least this speed, in pixels a second, or after a third of the
  /// height.
  static const double closeSpeed = 700;

  /// The room the picture has, and its own size at rest. Set by the layout.
  Size _room = Size.zero;
  Size _picture = Size.zero;

  /// How far under the middle of the room its own middle is at rest, or over it
  /// where negative.
  double _aside = 0;

  Size get picture => _picture;

  void _lay(Size room, Size picture, double aside) {
    _room = room;
    _picture = picture;
    _aside = aside;
    _pan = _held(_pan, _scale);
  }

  /// The picture does not come off its room's edge while enlarged. Smaller than
  /// the room, it goes from its place at rest to the middle.
  Offset _held(Offset pan, double scale) {
    final across = math.max(0.0, (_picture.width * scale - _room.width) / 2);
    final down = math.max(0.0, (_picture.height * scale - _room.height) / 2);
    final rest = _aside * (1 - ((scale - 1) / (near - 1)).clamp(0.0, 1.0));
    return Offset(
      pan.dx.clamp(-across, across).toDouble(),
      pan.dy
          .clamp(math.min(-down, rest) - _aside, math.max(down, rest) - _aside)
          .toDouble(),
    );
  }

  /// Where the middle of a picture is at rest, from the middle of [room], when
  /// bars lie over the first [above] and the last [below] of it.
  ///
  /// In the middle of the screen, where it is largest and stays when the bars
  /// go. Where a bar would lie on a picture that leaves room for it, on a short
  /// phone or under large words, it is in the middle of what is free instead.
  static double asideIn(Size room, double aspect, {double above = 0, double below = 0}) {
    final picture = applyBoxFit(BoxFit.contain, Size(aspect, 1), room).destination;
    final spare = (room.height - picture.height) / 2;
    final whole = picture.width < room.width - 1;
    if (whole || math.max(above, below) <= spare) return 0;
    final free = room.height - above - below;
    final top = math.min(
      above + math.max(0, (free - picture.height) / 2),
      room.height - picture.height,
    );
    return top - spare;
  }

  void set({double? scale, Offset? pan, double? pull}) {
    final next = (scale ?? _scale).clamp(1.0, most).toDouble();
    final at = _held(pan ?? _pan, next);
    final drawn = pull ?? _pull;
    if (next == _scale && at == _pan && drawn == _pull) return;
    _scale = next;
    _pan = at;
    _pull = drawn;
    notifyListeners();
  }

  /// The pan that keeps what lies under [point], measured from the middle of
  /// the room, there when the scale becomes [scale].
  Offset panAt(Offset point, double scale) =>
      _held(point - (point - _pan) * (scale / _scale), scale);
}

/// What the picture grows from: the place of the picture that was pressed, in
/// the coordinates of the screen, while it is known.
typedef ViewerSource = Rect? Function();

class ViewerStage extends StatefulWidget {
  const ViewerStage({
    super.key,
    required this.view,
    required this.aspect,
    this.aside = 0,
    required this.coming,
    required this.source,
    required this.enlargeable,
    required this.onPress,
    required this.onClose,
    required this.child,
  });

  final ViewerView view;

  /// The width of the picture over its height.
  final double aspect;

  /// See [ViewerView.asideIn].
  final double aside;

  /// The way of the page: 0 in the chat, 1 open.
  final Animation<double> coming;
  final ViewerSource source;

  /// Whether fingers can enlarge it: a photo that is here.
  final bool enlargeable;

  /// One press.
  final VoidCallback onPress;

  /// A pull that closes.
  final VoidCallback onClose;
  final Widget child;

  @override
  State<ViewerStage> createState() => ViewerStageState();
}

class ViewerStageState extends State<ViewerStage> with SingleTickerProviderStateMixin {
  late final _glide = AnimationController(vsync: this)..addListener(_glideOn);
  (double, Offset, double)? _from, _to;

  final _fingers = <int, Offset>{};
  VelocityTracker? _speed;

  /// Where the one finger went down, and how the picture stood then.
  Offset _start = Offset.zero;
  Offset _startPan = Offset.zero;

  /// The two fingers as they were when the second came down.
  double _apart = 1;
  Offset _between = Offset.zero;
  double _startScale = 1;

  /// A second finger was down at some time of this touch: nothing closes.
  bool _two = false;

  /// What one finger is doing: null until it has moved far enough to tell.
  bool? _pulling;
  double _lastStep = 0;

  /// Where a press was, for the second of two.
  Offset _pressedAt = Offset.zero;

  static const double _slop = 10;

  /// Nothing else is built while the picture goes somewhere by itself.
  late final _onItsWay = Crossing(_glide);

  @override
  void initState() {
    super.initState();
    _onItsWay;
  }

  @override
  void dispose() {
    _onItsWay.dispose();
    Stillness.ends(this);
    _glide.dispose();
    super.dispose();
  }

  ViewerView get _view => widget.view;

  Offset _fromMiddle(Offset local) => local - context.size!.center(Offset.zero);

  void _glideOn() {
    final from = _from, to = _to;
    if (from == null || to == null) return;
    final t = SakinaMotion.settle.transform(_glide.value);
    _view.set(
      scale: from.$1 + (to.$1 - from.$1) * t,
      pan: Offset.lerp(from.$2, to.$2, t),
      pull: from.$3 + (to.$3 - from.$3) * t,
    );
  }

  /// Takes the picture there in one movement, or at once where less movement
  /// is asked for.
  void glide({required double scale, required Offset pan, double pull = 0}) {
    _from = (_view.scale, _view.pan, _view.pull);
    _to = (scale, pan, pull);
    if (SakinaMotion.reduced(context)) {
      _view.set(scale: scale, pan: pan, pull: pull);
      return;
    }
    _glide
      ..duration = SakinaMotion.travel
      ..forward(from: 0);
  }

  /// The button that enlarges, and the one that goes back.
  void zoom({required bool near}) => glide(
        scale: near ? ViewerView.near : 1,
        pan: Offset.zero,
      );

  void _twice() {
    if (!widget.enlargeable) return;
    if (_view.enlarged) return zoom(near: false);
    glide(
      scale: ViewerView.near,
      pan: _view.panAt(_fromMiddle(_pressedAt), ViewerView.near),
    );
  }

  void _down(PointerDownEvent event) {
    _glide.stop();
    Stillness.begins(this);
    _fingers[event.pointer] = event.localPosition;
    if (_fingers.length == 1) {
      _two = false;
      _pulling = null;
      _lastStep = 0;
      _start = event.localPosition;
      _startPan = _view.pan;
      _speed = VelocityTracker.withKind(event.kind)..addPosition(event.timeStamp, event.position);
    } else if (_fingers.length == 2) {
      _two = true;
      _view.set(pull: 0);
      _pinchFrom();
    }
  }

  void _pinchFrom() {
    final [a, b, ...] = _fingers.values.toList();
    _apart = math.max(1, (a - b).distance);
    _between = _fromMiddle((a + b) / 2);
    _startScale = _view.scale;
    _startPan = _view.pan;
  }

  void _move(PointerMoveEvent event) {
    final before = _fingers[event.pointer];
    if (before == null) return;
    _fingers[event.pointer] = event.localPosition;
    if (_fingers.length >= 2) {
      if (!widget.enlargeable) return;
      final [a, b, ...] = _fingers.values.toList();
      final scale = (_startScale * (a - b).distance / _apart).clamp(1.0, ViewerView.most);
      final now = _fromMiddle((a + b) / 2);
      // What was between the fingers stays between them.
      _view.set(scale: scale, pan: now - (_between - _startPan) * (scale / _startScale));
      return;
    }
    _speed?.addPosition(event.timeStamp, event.position);
    final gone = event.localPosition - _start;
    if (_view.enlarged) {
      if (gone.distance > _slop || _pulling != null) {
        _pulling = false;
        _view.set(pan: _startPan + gone);
      }
      return;
    }
    if (_two) return;
    if (_pulling == null && gone.distance > _slop) _pulling = gone.dy.abs() > gone.dx.abs();
    if (_pulling != true) return;
    final step = event.localPosition.dy - before.dy;
    if (step != 0) _lastStep = step;
    _view.set(pull: gone.dy);
  }

  void _up(PointerEvent event) {
    if (_fingers.remove(event.pointer) == null) return;
    if (_fingers.length >= 2) return _pinchFrom();
    if (_fingers.length == 1) {
      // The finger that stays may only move the picture from where it is.
      _start = _fingers.values.single;
      _startPan = _view.pan;
      _pulling = null;
      return;
    }
    Stillness.ends(this);
    if (_view.pull == 0) return;
    final pull = _view.pull;
    final speed = _speed?.getVelocity().pixelsPerSecond.dy ?? 0;
    final back = _lastStep * pull < 0;
    final closes = event is PointerUpEvent &&
        !_two &&
        pull.abs() >= ViewerView.closeAfter &&
        !back &&
        (speed * pull > 0 && speed.abs() > ViewerView.closeSpeed ||
            pull.abs() >= context.size!.height / 3);
    if (closes) {
      widget.onClose();
    } else {
      glide(scale: 1, pan: Offset.zero);
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPress,
          onDoubleTapDown: widget.enlargeable
              ? (details) => _pressedAt = details.localPosition
              : null,
          onDoubleTap: widget.enlargeable ? _twice : null,
          child: _Placed(
            view: _view,
            aspect: widget.aspect,
            aside: widget.aside,
            coming: widget.coming,
            source: widget.source,
            still: SakinaMotion.reduced(context),
            child: widget.child,
          ),
        ),
      );
}

/// Lays the picture whole into the middle of its room, and paints it where the
/// fingers and the way of the page say.
class _Placed extends SingleChildRenderObjectWidget {
  const _Placed({
    required this.view,
    required this.aspect,
    required this.aside,
    required this.coming,
    required this.source,
    required this.still,
    required super.child,
  });

  final ViewerView view;
  final double aspect;
  final double aside;
  final Animation<double> coming;
  final ViewerSource source;
  final bool still;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPlaced(view, aspect, aside, coming, source, still);

  @override
  void updateRenderObject(BuildContext context, _RenderPlaced renderObject) => renderObject
    ..aspect = aspect
    ..aside = aside
    ..source = source
    ..still = still;
}

class _RenderPlaced extends RenderShiftedBox {
  _RenderPlaced(
    this.view,
    this._aspect,
    this._aside,
    this.coming,
    this.source,
    this._still,
  ) : super(null);

  final ViewerView view;
  final Animation<double> coming;
  ViewerSource source;

  double _aspect;
  set aspect(double value) {
    if (value == _aspect) return;
    _aspect = value;
    markNeedsLayout();
  }

  double _aside;
  set aside(double value) {
    if (value == _aside) return;
    _aside = value;
    markNeedsLayout();
  }

  bool _still;
  set still(bool value) {
    if (value == _still) return;
    _still = value;
    markNeedsCompositedLayerUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    view.addListener(_moved);
    coming.addListener(_moved);
  }

  @override
  void detach() {
    view.removeListener(_moved);
    coming.removeListener(_moved);
    super.detach();
  }

  /// Its own layer is given another place, and what is in it stays painted.
  @override
  bool get isRepaintBoundary => true;

  void _moved() {
    markNeedsCompositedLayerUpdate();
    markNeedsSemanticsUpdate();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final picture = applyBoxFit(BoxFit.contain, Size(_aspect, 1), size).destination;
    view._lay(size, picture, _aside);
    final child = this.child;
    if (child == null) return;
    child.layout(BoxConstraints.tight(picture));
    (child.parentData! as BoxParentData).offset =
        ((size - picture) as Offset) / 2;
  }

  /// From where the picture is laid out to where it is seen.
  Matrix4 get _place {
    final middle = size.center(Offset.zero);
    var scale = view.scale;
    var at = middle + view.pan + Offset(0, view.pull + _aside);
    final value = coming.value;
    if (value < 1 && !_still) {
      final from = source();
      final picture = view.picture;
      if (from != null && !picture.isEmpty) {
        final share = SakinaMotion.settle.transform(value);
        // As large as fills the place it came from.
        final small = math.max(from.width / picture.width, from.height / picture.height);
        final there = globalToLocal(from.center);
        scale = small + (scale - small) * share;
        at = Offset.lerp(there, at, share)!;
      }
    }
    return Matrix4.identity()
      ..translateByDouble(at.dx, at.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-middle.dx, -middle.dy, 0, 1);
  }

  @override
  OffsetLayer updateCompositedLayer({required covariant TransformLayer? oldLayer}) =>
      (oldLayer ?? TransformLayer())..transform = _place;

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    transform.multiply(_place);
    super.applyPaintTransform(child, transform);
  }

  /// Fingers belong to the stage, not to the picture.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => false;
}
