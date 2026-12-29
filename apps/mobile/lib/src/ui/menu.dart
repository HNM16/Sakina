// MOTION: PAGE — a menu opens over the page out of what was pressed and goes
// back into it.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../still.dart';
import '../theme.dart';
import 'button.dart';
import 'row.dart';
import 'sheet.dart';
import 'moving.dart';

/// One thing that can be done from a menu.
@immutable
class SakinaMenuItem {
  const SakinaMenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String label;

  /// Called when the menu is on its way out, so it may open what it likes.
  final VoidCallback onTap;

  /// It takes something away. It stands apart, at the end.
  final bool danger;
}

/// What can be done with the thing that was pressed.
///
/// [pressed] is the context of that thing: a message, a row, a button. On an
/// iPhone the menu grows out of its corner, and [lifted] is drawn over the dark
/// in its place, so that one sees what the menu is about. On Android it is a
/// sheet with the [title] and the [head]; a [small] one, the few things behind
/// the three dots, is a menu under its button there.
///
/// The [title] is on the screen on Android only. A screen reader says it on
/// both. The [facts] stand under the [head], and alone where something is
/// lifted. Completes when the menu is closed, whatever was chosen.
Future<void> showSakinaMenu(
  BuildContext pressed, {
  required String title,
  Widget? head,
  required List<SakinaMenuItem> items,
  WidgetBuilder? lifted,
  Widget? facts,
  bool small = false,
}) {
  final apple = isApple(pressed);
  if (!apple && !small) {
    return showSakinaSheet<void>(
      pressed,
      title: title,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (head != null) head,
          if (facts != null) facts,
          for (final item in items)
            Padding(
              padding: EdgeInsets.only(top: item.danger ? SakinaSpace.x8 : 0),
              child: SakinaRow(
                icon: item.icon,
                title: item.label,
                danger: item.danger,
                onTap: () {
                  Navigator.of(context).pop();
                  item.onTap();
                },
              ),
            ),
        ],
      ),
    );
  }

  final navigator = Navigator.of(pressed, rootNavigator: true);
  final box =
      SakinaPress.boxOf(pressed) ?? pressed.findRenderObject()! as RenderBox;
  final own = navigator.overlay!.context.findRenderObject()! as RenderBox;
  return navigator.push(
    _MenuRoute(
      pressed: pressed,
      anchor: MatrixUtils.transformRect(
        box.getTransformTo(own),
        Offset.zero & box.size,
      ),
      title: title,
      head: lifted == null ? head : facts,
      items: items,
      lifted: apple ? lifted : null,
      apple: apple,
      closeLabel: L10n.of(pressed).t('kit.close'),
      themes: InheritedTheme.capture(from: pressed, to: navigator.context),
    ),
  );
}

class _MenuRoute extends PopupRoute<void> {
  _MenuRoute({
    required this.pressed,
    required this.anchor,
    required this.title,
    required this.head,
    required this.items,
    required this.lifted,
    required this.apple,
    required this.closeLabel,
    required this.themes,
  });

  final BuildContext pressed;
  final Rect anchor;
  final String title;
  final Widget? head;
  final List<SakinaMenuItem> items;
  final WidgetBuilder? lifted;
  final bool apple;
  final String closeLabel;
  final CapturedThemes themes;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => closeLabel;

  Duration _asked(Duration time) =>
      SakinaMotion.duration(navigator!.context, time);

  @override
  Duration get transitionDuration =>
      _asked(apple ? SakinaMotion.menuIn : SakinaMotion.quick);

  @override
  Duration get reverseTransitionDuration =>
      _asked(apple ? SakinaMotion.menuOut : SakinaMotion.quick);

  @override
  void install() {
    super.install();
    _crossing = Crossing(controller!);
    if (lifted == null) return;
    // The original gives its place up once the copy is there, not before.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (isActive) SakinaPress.lift(pressed, lifted: true);
    });
  }

  late final Crossing _crossing;
  final _picture = KeptPicture();

  /// The menu places itself, so the route draws nothing round it.
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      _picture.of(animation, secondaryAnimation, child, () => child);

  @override
  void dispose() {
    _crossing.dispose();
    if (lifted != null && pressed.mounted) {
      SakinaPress.lift(pressed, lifted: false);
    }
    super.dispose();
  }

  @override
  Widget buildModalBarrier() => RepaintBoundary(
        child: Builder(
          builder: (context) => CustomPaint(
            painter:
                apple ? DarkPainter(animation!, sakinaDark(context)) : null,
            child: super.buildModalBarrier(),
          ),
        ),
      );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) =>
      Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: title,
        child: RouteHere(route: this, child: themes.wrap(_MenuPlace(route: this))),
      );
}

class _MenuPlace extends StatelessWidget {
  const _MenuPlace({required this.route});

  final _MenuRoute route;

  /// Wider when a row would need three lines, in large letters say, or a word of
  /// it would be broken.
  static const _widths = [250.0, 280.0, 320.0];

  static double _widthFor(BuildContext context, List<SakinaMenuItem> items) {
    final most = MediaQuery.sizeOf(context).width - SakinaSpace.x16;
    // The menu stands on a Material, whose words these are.
    final style = Theme.of(context).textTheme.bodyMedium!.merge(SakinaType.body);
    final scaler = MediaQuery.textScalerOf(context);
    bool fits(double width) => items.every((item) {
          final painter = TextPainter(
            text: TextSpan(text: item.label, style: style),
            textDirection: Directionality.of(context),
            textScaler: scaler,
            maxLines: 2,
          )..layout();
          // The longest word, which is known as long as nothing is broken.
          final word = painter.minIntrinsicWidth;
          painter.layout(maxWidth: width - _MenuBody.beside);
          final whole = !painter.didExceedMaxLines &&
              word <= width - _MenuBody.beside;
          painter.dispose();
          return whole;
        });
    for (final width in _widths) {
      if (width < most && fits(width)) return width;
    }
    return math.min(_widths.last, most);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final edges = MediaQuery.viewPaddingOf(context);
    final apple = route.apple;
    final palette = SakinaPalette.of(context);
    final lifted = route.lifted;
    final row = route.anchor.width >= size.width - 1;

    return _MenuLayout(
      animation: route.animation!,
      anchor: route.anchor,
      apple: apple,
      row: row,
      still: SakinaMotion.reduced(context),
      top: math.max(SakinaSpace.x12, edges.top + SakinaSpace.x4),
      bottom:
          size.height - (apple ? 20 : SakinaSpace.x8 + edges.bottom),
      width: apple
          ? BoxConstraints.tightFor(width: _widthFor(context, route.items))
          : const BoxConstraints(minWidth: 220, maxWidth: 280),
      card: row && lifted != null ? palette.ground : null,
      rim: palette.ink.withValues(alpha: .16),
      children: [
        if (lifted != null)
          ExcludeSemantics(
            child: IgnorePointer(
              child: ExcludeFocus(
                child: RepaintBoundary(child: Builder(builder: lifted)),
              ),
            ),
          ),
        RepaintBoundary(child: _MenuBody(route: route)),
      ],
    );
  }
}

/// The list of things to do, on its own piece.
class _MenuBody extends StatelessWidget {
  const _MenuBody({required this.route});

  final _MenuRoute route;

  /// What stands beside the words of a row on an iPhone, in width: the edges of
  /// the menu, those of the row, the icon and the space after it.
  static const double beside = 6 * 2 + 14 * 2 + 24 + 12;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = route.apple;
    final corners = BorderRadius.circular(SakinaShape.of(context).menu);
    final head = route.head;
    final contrast = MediaQuery.highContrastOf(context);

    Widget list = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (head != null) head,
        for (final item in route.items) _Item(item: item, apple: apple),
      ],
    );
    if (!apple) list = IntrinsicWidth(child: list);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.menu,
        borderRadius: corners,
        boxShadow: palette.shadowMenu,
        border: contrast
            ? Border.all(color: palette.ink)
            : apple
                ? Border.all(
                    color: palette.ink.withValues(alpha: .16), width: .5)
                : null,
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            primary: false,
            padding: apple
                ? const EdgeInsets.all(6)
                : const EdgeInsets.symmetric(vertical: 6),
            child: FocusTraversalGroup(child: list),
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.item, required this.apple});

  final SakinaMenuItem item;
  final bool apple;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final ink = item.danger ? palette.lossInk : palette.ink;
    return Padding(
      padding: EdgeInsets.only(top: item.danger ? SakinaSpace.x8 : 0),
      child: SakinaPress(
        onTap: () {
          Navigator.of(context).pop();
          item.onTap();
        },
        tone: apple
            ? palette.ink.withValues(alpha: SakinaIconButton.fill(context))
            : palette.menuPressed,
        corner: apple ? 20 : 0,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: apple ? SakinaIconButton.piece : SakinaLayout.tapTarget,
          ),
          child: Padding(
            padding: apple
                ? const EdgeInsets.symmetric(horizontal: 14, vertical: 6)
                : const EdgeInsets.symmetric(
                    horizontal: SakinaSpace.x16,
                    vertical: SakinaSpace.x8,
                  ),
            child: Row(
              spacing: SakinaSpace.x12,
              children: [
                Icon(
                  item.icon,
                  size: 24,
                  color: item.danger || apple ? ink : palette.mountain,
                ),
                Expanded(
                  child: Text(
                    item.label,
                    style: SakinaType.body.copyWith(color: ink),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuParent extends ContainerBoxParentData<RenderBox> {}

/// Puts the menu beside what was pressed, and what was pressed over the dark.
///
/// Everything has its size and its place from the first frame. What moves after
/// that is only painted elsewhere: the menu smaller, the copy where it came
/// from.
class _MenuLayout extends MultiChildRenderObjectWidget {
  const _MenuLayout({
    required this.animation,
    required this.anchor,
    required this.apple,
    required this.row,
    required this.still,
    required this.top,
    required this.bottom,
    required this.width,
    required this.card,
    required this.rim,
    required super.children,
  });

  final Animation<double> animation;
  final Rect anchor;
  final bool apple;
  final bool row;
  final bool still;
  final double top;
  final double bottom;
  final BoxConstraints width;

  /// The ground of a lifted row, which has none of its own.
  final Color? card;
  final Color rim;

  @override
  _RenderMenu createRenderObject(BuildContext context) => _RenderMenu(this);

  @override
  void updateRenderObject(BuildContext context, _RenderMenu renderObject) =>
      renderObject.settings = this;
}

class _RenderMenu extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _MenuParent>,
        RenderBoxContainerDefaultsMixin<RenderBox, _MenuParent> {
  _RenderMenu(this._settings);

  _MenuLayout _settings;
  set settings(_MenuLayout value) {
    if (value.animation != _settings.animation && attached) {
      _settings.animation.removeListener(_move);
      value.animation.addListener(_move);
    }
    _settings = value;
    markNeedsLayout();
  }

  /// A row stands this far in from the sides while it is lifted.
  static const double _inset = 8;
  static const double _cardCorner = 22;
  static const double _leastMessage = 96;

  Offset _corner = Offset.zero;

  /// How much of the copy is seen where it stands.
  double _shown = 0;

  RenderBox? get _copy => childCount > 1 ? firstChild : null;
  RenderBox get _menu => lastChild!;

  void _move() {
    markNeedsPaint();
    // A screen reader is told where everything stands once it stands there.
    if (!_settings.animation.isAnimating) markNeedsSemanticsUpdate();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _MenuParent) child.parentData = _MenuParent();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _settings.animation.addListener(_move);
  }

  @override
  void detach() {
    _settings.animation.removeListener(_move);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    final s = _settings;
    final at = s.anchor;
    final copy = _copy;
    final most = s.bottom - s.top;
    _menu.layout(s.width.copyWith(maxHeight: most), parentUsesSize: true);
    final width = _menu.size.width;
    var height = _menu.size.height;

    double y;
    var up = false;
    bool right;
    if (copy != null) {
      copy.layout(BoxConstraints.tightFor(width: at.width),
          parentUsesSize: true);
      final own = copy.size.height;
      final low = s.row ? own : math.min(own, _leastMessage);
      final tall = math.max(
        low,
        math.min(own, math.min(size.height * .4, most - 8 - height)),
      );
      var top = math.max(s.top, at.top);
      if (top + tall + 8 + height > s.bottom) {
        top = math.max(s.top, s.bottom - height - 8 - tall);
      }
      _shown = tall;
      (copy.parentData! as _MenuParent).offset = Offset(at.left, top);
      y = top + tall + 8;
      if (y + height > s.bottom) {
        height = math.max(0, s.bottom - y);
        _menu.layout(
          s.width.copyWith(maxHeight: height),
          parentUsesSize: true,
        );
      }
      // A message of one's own stands at the right, and so does its menu.
      right = !s.row && at.center.dx > size.width / 2 && at.left > 24;
    } else {
      final under = s.bottom - (at.bottom + 8);
      final over = at.top - 8 - s.top;
      up = height > under && (height <= over || over > under);
      final room = math.max(0.0, up ? over : under);
      if (height > room) {
        height = room;
        _menu.layout(
          s.width.copyWith(maxHeight: height),
          parentUsesSize: true,
        );
      }
      y = up ? at.top - 8 - height : at.bottom + (s.apple ? 8 : 0);
      right = at.center.dx > size.width / 2;
    }
    final x = s.row && copy != null
        ? at.left + 16
        : right
            ? at.right - width
            : at.left;
    final placed = Offset(
      x.clamp(8, math.max(8, size.width - width - 8)).toDouble(),
      y,
    );
    (_menu.parentData! as _MenuParent).offset = placed;
    _corner = Offset(right ? width : 0, up ? height : 0);
  }

  double get _open {
    final animation = _settings.animation;
    return SakinaMotion.settle.transform(animation.value.clamp(0, 1));
  }

  /// Where the menu is drawn now.
  Matrix4 _menuNow() {
    final at = (_menu.parentData! as _MenuParent).offset;
    final scale = _settings.still || !_settings.apple ? 1.0 : .3 + .7 * _open;
    return Matrix4.identity()
      ..translateByDouble(at.dx + _corner.dx, at.dy + _corner.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-_corner.dx, -_corner.dy, 0, 1);
  }

  Offset _copyNow() {
    final end = (_copy!.parentData! as _MenuParent).offset;
    if (_settings.still) return end;
    return Offset.lerp(_settings.anchor.topLeft, end, _open)!;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final s = _settings;
    final value = s.animation.value;
    final copy = _copy;
    if (copy != null) {
      final at = offset + _copyNow();
      final open = s.still ? 1.0 : _open;
      final seen = Rect.fromLTWH(
        at.dx + (s.row ? _inset * open : 0),
        at.dy,
        copy.size.width - (s.row ? _inset * 2 * open : 0),
        copy.size.height + (_shown - copy.size.height) * open,
      );
      final corner = Radius.circular(s.row ? _cardCorner * open : 0);
      final edge = RRect.fromRectAndRadius(seen, corner);
      if (s.card != null) {
        context.canvas.drawRRect(edge, Paint()..color = s.card!);
      }
      context.pushClipRRect(
        needsCompositing,
        Offset.zero,
        seen,
        edge,
        (context, _) => context.paintChild(copy, at),
      );
      if (s.card != null) {
        context.canvas.drawRRect(
          edge.deflate(.25),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .5
            ..color = s.rim.withValues(alpha: s.rim.a * open),
        );
      }
    }

    // All of it can be seen when it has gone two fifths of the way.
    final strength = s.apple ? (value / .4).clamp(0.0, 1.0) : value;
    if (strength == 0) return;
    void menu(PaintingContext context, Offset offset) => context.pushTransform(
          needsCompositing,
          offset,
          _menuNow(),
          (context, offset) => context.paintChild(_menu, offset),
        );
    if (strength == 1) {
      menu(context, offset);
    } else {
      context.pushOpacity(offset, (strength * 255).round(), menu);
    }
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child == _menu) {
      transform.multiply(_menuNow());
    } else {
      final at = _copyNow();
      transform.translateByDouble(at.dx, at.dy, 0, 1);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _menuNow(),
        position: position,
        hitTest: (result, position) =>
            _menu.hitTest(result, position: position),
      );
}
