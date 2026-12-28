// MOTION: GESTURE — the row follows the finger to the left and comes home when
// it is let go; the sign grows where letting go would act.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../motion.dart';
import '../../../../text_size.dart';
import '../../../../theme.dart';
import '../../../../layout.dart';
import '../../../notice.dart' show SakinaPageSides;

/// A row with one thing behind it, done by dragging the row left and letting go
/// past a third of its width. It never stays open and never opens the row.
///
/// The same thing is in the row's menu and in its spoken actions, so this is
/// only for a finger: it says nothing to a screen reader.
class SwipeRow extends StatefulWidget {
  const SwipeRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onAct,
    this.enabled = true,
    required this.child,
  });

  final IconData icon;
  final String label;
  final VoidCallback onAct;
  final bool enabled;
  final Widget child;

  /// How wide the thing behind is.
  static const double behind = 88;

  /// The part of the row's width the finger has to go.
  static const double point = 1 / 3;

  @override
  State<SwipeRow> createState() => SwipeRowState();
}

class SwipeRowState extends State<SwipeRow> with TickerProviderStateMixin {
  /// Where the row is, 0 at home and below it to the left.
  late final _at = AnimationController.unbounded(vsync: this);
  late final _grown = AnimationController(vsync: this);
  bool _armed = false;

  @visibleForTesting
  double get offset => _at.value;

  @override
  void dispose() {
    _at.dispose();
    _grown.dispose();
    super.dispose();
  }

  void _arm(bool armed) {
    if (armed == _armed) return;
    _armed = armed;
    if (armed) SakinaHaptics.threshold(context);
    if (isApple(context)) return;
    if (SakinaMotion.reduced(context)) {
      _grown.value = armed ? 1 : 0;
    } else {
      _grown.animateTo(
        armed ? 1 : 0,
        duration: SakinaMotion.quick,
        curve: SakinaMotion.settle,
      );
    }
  }

  void _start(DragStartDetails details) => _at.stop();

  void _update(DragUpdateDetails details) {
    final width = context.size!.width;
    _at.value = math.min(0, math.max(-width, _at.value + details.delta.dx));
    _arm(-_at.value > width * SwipeRow.point);
  }

  void _end([DragEndDetails? details]) {
    final act = _armed && details != null;
    _arm(false);
    if (SakinaMotion.reduced(context)) {
      _at.value = 0;
    } else {
      _at.duration =
          isApple(context) ? SakinaMotion.base : SakinaMotion.quick;
      _at.animateTo(0, curve: SakinaMotion.settle);
    }
    if (act) widget.onAct();
  }

  @override
  void didUpdateWidget(SwipeRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled && _at.value != 0) {
      _armed = false;
      _at.value = 0;
      _grown.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    // A pointer the phone takes away (its own back gesture, a call) ends a drag
    // that has begun as letting go would. It is not letting go: nothing is done.
    // The listener hears of it before the drag does.
    return Listener(
      onPointerCancel: (_) => _arm(false),
      child: _drag(palette),
    );
  }

  Widget _drag(SakinaPalette palette) {
    return GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragStart: widget.enabled ? _start : null,
      onHorizontalDragUpdate: widget.enabled ? _update : null,
      onHorizontalDragEnd: widget.enabled ? _end : null,
      onHorizontalDragCancel: widget.enabled ? _end : null,
      child: _Behind(
        at: _at,
        beyond: math.max(
          0,
          SakinaPageSides.of(context) - SakinaLayout.of(context).gutter,
        ),
        ground: palette.ground,
        under: palette.pressed,
        children: [
          Padding(
            padding: const EdgeInsets.all(SakinaSpace.x4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 2,
              children: [
                _Grown(
                  by: _grown,
                  child: Icon(widget.icon, size: 24, color: palette.ink),
                ),
                Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  textScaler:
                      SakinaTextSize.capped(context, SakinaTextSize.tabCap),
                  style: SakinaType.tab.copyWith(color: palette.ink),
                ),
              ],
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

/// The first child lies behind the second, at the right edge of the page, and is
/// seen as far as the second has gone. Moving it paints and nothing else.
class _Behind extends MultiChildRenderObjectWidget {
  const _Behind({
    required this.at,
    required this.beyond,
    required this.ground,
    required this.under,
    required super.children,
  });

  final Animation<double> at;

  /// How far the page goes on beside the column of the rows.
  final double beyond;
  final Color ground;
  final Color under;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBehind(at, beyond, ground, under);

  @override
  void updateRenderObject(BuildContext context, _RenderBehind object) => object
    ..beyond = beyond
    ..ground = ground
    ..under = under;
}

class _BehindData extends ContainerBoxParentData<RenderBox> {}

class _RenderBehind extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BehindData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BehindData> {
  _RenderBehind(this._at, this._beyond, this._ground, this._under);

  final Animation<double> _at;

  double _beyond;
  set beyond(double value) {
    if (value == _beyond) return;
    _beyond = value;
    markNeedsLayout();
  }

  Color _ground;
  set ground(Color value) {
    if (value == _ground) return;
    _ground = value;
    markNeedsPaint();
  }

  Color _under;
  set under(Color value) {
    if (value == _under) return;
    _under = value;
    markNeedsPaint();
  }

  RenderBox get _action => firstChild!;
  RenderBox get _row => lastChild!;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BehindData) child.parentData = _BehindData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _at.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _at.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _row.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _row.getMaxIntrinsicHeight(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.constrain(_row.getDryLayout(constraints));

  @override
  void performLayout() {
    _row.layout(constraints, parentUsesSize: true);
    size = constraints.constrain(_row.size);
    _action.layout(
      BoxConstraints.tightFor(width: SwipeRow.behind, height: size.height),
    );
    (_action.parentData! as _BehindData).offset =
        Offset(size.width + _beyond - SwipeRow.behind, 0);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final x = _at.value;
    if (x < 0) {
      final wide = Rect.fromLTRB(-_beyond, 0, size.width + _beyond, size.height)
          .shift(offset);
      context.canvas.drawRect(wide, Paint()..color = _under);
      context.paintChild(
        _action,
        offset + (_action.parentData! as _BehindData).offset,
      );
      context.canvas.drawRect(
        wide.translate(x, 0),
        Paint()..color = _ground,
      );
    }
    context.paintChild(_row, offset.translate(x, 0));
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final x = child == _row ? _at.value : (child.parentData! as _BehindData).offset.dx;
    transform.translateByDouble(x, 0, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(_at.value, 0),
        position: position,
        hitTest: (result, at) => _row.hitTest(result, position: at),
      );

  /// What lies behind is said by the row's own actions.
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) => visitor(_row);
}

/// Up to 1.25 its size, from its foot.
class _Grown extends SingleChildRenderObjectWidget {
  const _Grown({required this.by, required super.child});

  final Animation<double> by;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderGrown(by);
}

class _RenderGrown extends RenderProxyBox {
  _RenderGrown(this._by);

  final Animation<double> _by;

  static const double _most = .25;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _by.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _by.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final scale = 1 + _most * _by.value;
    if (scale == 1) return super.paint(context, offset);
    final foot = Offset(size.width / 2, size.height);
    final transform = Matrix4.identity()
      ..translateByDouble(foot.dx, foot.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-foot.dx, -foot.dy, 0, 1);
    context.pushTransform(needsCompositing, offset, transform, super.paint);
  }
}
