import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Draws [child] elsewhere than it is laid out, larger, smaller or turned, as
/// [as] says for its size, anew whenever [on] says that something moved.
///
/// Nothing is built, laid out or painted for that: the child is one picture, and
/// only the place it is put changes. It is touched where it is seen. Flutter's
/// own transitions of this kind build themselves anew in every frame.
class Moved extends SingleChildRenderObjectWidget {
  const Moved({super.key, required this.on, required this.as, required super.child});

  /// Aside by what [by] gives.
  Moved.aside({
    super.key,
    required this.on,
    required Offset Function(Size size) by,
    required super.child,
  }) : as = ((size) {
          final way = by(size);
          return Matrix4.translationValues(way.dx, way.dy, 0);
        });

  /// Larger or smaller round its middle.
  Moved.scaled({
    super.key,
    required Animation<double> by,
    required super.child,
  })  : on = by,
        as = ((size) => _round(size, Matrix4.diagonal3Values(by.value, by.value, 1)));

  /// Turned round its middle, by an angle.
  Moved.turned({
    super.key,
    required this.on,
    required double Function() by,
    required super.child,
  }) : as = ((size) => _round(size, Matrix4.rotationZ(by())));

  final Listenable on;
  final Matrix4 Function(Size size) as;

  static Matrix4 _round(Size size, Matrix4 what) {
    final middle = size.center(Offset.zero);
    return Matrix4.translationValues(middle.dx, middle.dy, 0)
      ..multiply(what)
      ..translateByDouble(-middle.dx, -middle.dy, 0, 1);
  }

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMoved(on, as);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMoved)
        ..on = on
        ..as = as;
}

class _RenderMoved extends RenderProxyBox {
  _RenderMoved(this._on, this._as);

  Listenable _on;
  set on(Listenable value) {
    if (value == _on) return;
    if (attached) {
      _on.removeListener(_moved);
      value.addListener(_moved);
    }
    _on = value;
    _moved();
  }

  Matrix4 Function(Size size) _as;
  set as(Matrix4 Function(Size size) value) {
    _as = value;
    _moved();
  }

  void _moved() {
    markNeedsCompositedLayerUpdate();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _on.addListener(_moved);
  }

  @override
  void detach() {
    _on.removeListener(_moved);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => child != null;

  @override
  OffsetLayer updateCompositedLayer({required covariant TransformLayer? oldLayer}) =>
      (oldLayer ?? TransformLayer())..transform = _as(size);

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.multiply(_as(size));

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _as(size),
        position: position,
        hitTest: (result, position) => super.hitTestChildren(result, position: position),
      );
}

/// Keeps what a route draws round its page.
///
/// A route asks for it in every frame of its way. What it is given here is built
/// once and moves by reading the animations itself.
class KeptPicture {
  Widget? _picture;
  Widget? _child;
  Animation<double>? _own;
  Animation<double>? _above;

  Widget of(
    Animation<double> own,
    Animation<double> above,
    Widget child,
    Widget Function() make,
  ) {
    final kept = _picture;
    if (kept != null && own == _own && above == _above && _same(_child!, child)) {
      return kept;
    }
    _child = child;
    _own = own;
    _above = above;
    return _picture = make();
  }

  /// The route wraps its page anew each time it asks.
  static bool _same(Widget kept, Widget child) =>
      identical(kept, child) ||
      kept is ListenableBuilder &&
          child is ListenableBuilder &&
          kept.child != null &&
          identical(kept.child, child.child) &&
          kept.listenable == child.listenable;
}

/// Builds anew when one of [of] sets out, turns round or arrives, and not in the
/// frames between.
class OnStatus extends StatefulWidget {
  const OnStatus({super.key, required this.of, required this.builder});

  final List<Animation<double>> of;
  final WidgetBuilder builder;

  @override
  State<OnStatus> createState() => _OnStatusState();
}

class _OnStatusState extends State<OnStatus> {
  @override
  void initState() {
    super.initState();
    for (final animation in widget.of) {
      animation.addStatusListener(_look);
    }
  }

  @override
  void didUpdateWidget(OnStatus old) {
    super.didUpdateWidget(old);
    for (final animation in old.of) {
      animation.removeStatusListener(_look);
    }
    for (final animation in widget.of) {
      animation.addStatusListener(_look);
    }
  }

  @override
  void dispose() {
    for (final animation in widget.of) {
      animation.removeStatusListener(_look);
    }
    super.dispose();
  }

  void _look(AnimationStatus status) => rebuildSoon(this);

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// `setState` with nothing, and after this frame when it is being built.
void rebuildSoon(State state) {
  void build() {
    // ignore: invalid_use_of_protected_member
    if (state.mounted) state.setState(() {});
  }

  final scheduler = SchedulerBinding.instance;
  scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks
      ? scheduler.addPostFrameCallback((_) => build())
      : build();
}

/// How strong something is that several things weaken: as strong as all of them
/// say together. It takes the place of one fade inside another, each of which
/// would be a picture of its own in every frame.
class Together extends CompoundAnimation<double> {
  Together(Animation<double> one, Animation<double> other)
      : super(first: one, next: other);

  @override
  double get value => first.value * next.value;
}

/// The dark behind a menu or a question: one plain rectangle over the screen, as
/// strong as [strength] says.
class DarkPainter extends CustomPainter {
  DarkPainter(this.strength, this.color) : super(repaint: strength);

  final Animation<double> strength;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
        Offset.zero & size,
        Paint()..color = color.withValues(alpha: color.a * strength.value),
      );

  @override
  bool shouldRepaint(DarkPainter old) =>
      old.strength != strength || old.color != color;
}

/// The route a page, a sheet or a question is in.
///
/// `ModalRoute.of` has whoever asks built anew each time the route is covered or
/// uncovered: with every menu and every sheet over a chat the whole chat. What
/// only wants to ask or to listen asks here.
class RouteHere extends InheritedWidget {
  const RouteHere({super.key, required this.route, required super.child});

  final ModalRoute<Object?> route;

  static ModalRoute<Object?>? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RouteHere>()?.route ??
      ModalRoute.of(context);

  @override
  bool updateShouldNotify(RouteHere old) => false;
}

/// A page that is put together out of [of], and anew only when that has become
/// something else: its header and its foot stay as they are while what lies
/// between them changes.
///
/// The parts that follow every change are in a [Turning].
class KeptPage extends StatefulWidget {
  const KeptPage({super.key, required this.of, required this.make});

  /// Everything the page is made of but its [Turning] parts: a record.
  final Object of;
  final Widget Function() make;

  @override
  State<KeptPage> createState() => _KeptPageState();
}

class _KeptPageState extends State<KeptPage> {
  late Widget _page = widget.make();
  int _turn = 0;

  @override
  void didUpdateWidget(KeptPage old) {
    super.didUpdateWidget(old);
    if (old.of != widget.of) _page = widget.make();
    _turn += 1;
  }

  @override
  Widget build(BuildContext context) => _Turn(turn: _turn, child: _page);
}

/// A part of a [KeptPage] that is built again whenever the page is asked to be.
class Turning extends StatelessWidget {
  const Turning(this.builder, {super.key});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    context.dependOnInheritedWidgetOfExactType<_Turn>();
    return builder(context);
  }
}

class _Turn extends InheritedWidget {
  const _Turn({required this.turn, required super.child});

  final int turn;

  @override
  bool updateShouldNotify(_Turn old) => old.turn != turn;
}
