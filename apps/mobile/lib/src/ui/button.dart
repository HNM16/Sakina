// MOTION: GESTURE — what is under a finger takes its tone at once and gives it
// back when it is let go; on Android its corner tightens, on an iPhone it grows
// a little.
// MOTION: НАФАС — the words of a button whose work is under way breathe.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../theme.dart';
import 'glass.dart';
import 'motion_primitives.dart';

/// Whatever can be pressed, with all the ways to press it: a finger, a keyboard,
/// a mouse and a screen reader.
///
/// The tone is there in the frame the finger is felt and fades when it is let
/// go, so that even the shortest tap is seen. On Android the corner tightens
/// under the finger; on an iPhone the thing grows by [grow]. Nothing is built or
/// laid out for either: the tone is painted, and the growing is the layer's.
///
/// The ring for a keyboard is the app's own, see [SakinaFocusRing], and it goes
/// round this widget.
class SakinaPress extends StatefulWidget {
  const SakinaPress({
    super.key,
    this.child,
    this.builder,
    this.onTap,
    this.onLongPress,
    this.enabled = true,
    this.ground,
    this.tone,
    this.corner = 0,
    this.corners,
    this.held,
    this.mark,
    this.lean = 0,
    this.grow = 1,
    this.minimum = 0,
    this.focusNode,
    this.label,
    this.value,
    this.button = true,
    this.selected,
    this.toggled,
    this.checked,
    this.oneOf = false,
    this.actions,
  }) : assert((child == null) != (builder == null), 'one of the two');

  final Widget? child;

  /// For what draws itself under a finger, the knob of a switch say. The
  /// animation is 1 while it is held.
  final Widget Function(BuildContext context, Animation<double> held)? builder;

  final VoidCallback? onTap;

  /// The phone is felt when it happens; whoever is told need not do that.
  final VoidCallback? onLongPress;
  final bool enabled;

  /// Its own colour, and the one under a finger.
  final Color? ground;
  final Color? tone;

  /// The corner at rest, and under a finger on Android.
  final double corner;
  final double? held;

  /// Four corners that are not alike, in place of [corner]. They stay as they
  /// are under a finger.
  final BorderRadius? corners;

  /// The tone is so large, in the middle of what can be hit. Null: all of it.
  final Size? mark;

  /// How far to the right of the middle that is painted.
  final double lean;

  /// How far it grows under a finger on an iPhone.
  final double grow;

  /// It is at least so wide and so high to a finger.
  final double minimum;

  final FocusNode? focusNode;

  /// What a screen reader says in place of the words inside.
  final String? label;
  final String? value;
  final bool button;
  final bool? selected;
  final bool? toggled;
  final bool? checked;

  /// One of several of which one is chosen.
  final bool oneOf;
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  /// Leaves the place of what was pressed at [context] empty, while a menu
  /// shows it lifted over the page, and gives it back.
  static void lift(BuildContext context, {required bool lifted}) =>
      _of(context)?._lift(lifted);

  /// The box of what [lift] would lift.
  static RenderBox? boxOf(BuildContext context) =>
      _of(context)?.context.findRenderObject() as RenderBox?;

  static _SakinaPressState? _of(BuildContext context) {
    if (!context.mounted) return null;
    _SakinaPressState? found;
    void look(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is _SakinaPressState) {
        found = element.state as _SakinaPressState;
        return;
      }
      element.visitChildElements(look);
    }

    look(context as Element);
    return found ?? context.findAncestorStateOfType<_SakinaPressState>();
  }

  @override
  State<SakinaPress> createState() => _SakinaPressState();
}

class _SakinaPressState extends State<SakinaPress>
    with TickerProviderStateMixin {
  /// The tone. It is all there at once and fades.
  late final _tone = AnimationController(vsync: this);

  /// The corner, or the growing. It has a way both to go and to come.
  late final _shape = AnimationController(vsync: this);

  bool _lifted = false;

  void _lift(bool lifted) {
    if (mounted && lifted != _lifted) setState(() => _lifted = lifted);
  }

  bool get _pressable =>
      widget.enabled && (widget.onTap != null || widget.onLongPress != null);

  @override
  void didUpdateWidget(SakinaPress old) {
    super.didUpdateWidget(old);
    if (!_pressable && _tone.value > 0) _release();
  }

  @override
  void dispose() {
    _tone.dispose();
    _shape.dispose();
    super.dispose();
  }

  void _press() {
    if (!_pressable) return;
    _tone.value = 1;
    if (SakinaMotion.reduced(context)) return;
    _shape.animateTo(
      1,
      duration: SakinaMotion.heldAt,
      curve: SakinaMotion.settle,
    );
  }

  void _release() {
    final apple = isApple(context);
    if (SakinaMotion.reduced(context)) {
      _tone.value = _shape.value = 0;
      return;
    }
    _tone.animateTo(
      0,
      duration: apple ? SakinaMotion.travel : SakinaMotion.quick,
      curve: SakinaMotion.settle,
    );
    _shape.animateTo(
      0,
      duration: apple ? SakinaMotion.travel : SakinaMotion.heldAt,
      curve: SakinaMotion.settle,
    );
  }

  void _tap() => widget.onTap?.call();

  void _longPress() {
    SakinaHaptics.pressed(context);
    widget.onLongPress?.call();
  }

  /// A key has no time under it, so the tone is shown and let go again.
  void _byKey(VoidCallback act) {
    _press();
    _release();
    act();
  }

  @override
  Widget build(BuildContext context) {
    final apple = isApple(context);
    final tappable = _pressable && widget.onTap != null;
    final holdable = _pressable && widget.onLongPress != null;

    Widget inside = CustomPaint(
      painter: _TonePainter(
        held: _tone,
        shape: _shape,
        ground: widget.ground,
        tone: widget.tone,
        corner: widget.corner,
        corners: widget.corners,
        tight: apple ? widget.corner : widget.held ?? widget.corner,
        mark: widget.mark,
        lean: widget.lean,
      ),
      child: widget.child ?? widget.builder!(context, _tone),
    );
    if (apple && widget.grow != 1) {
      inside = ScaleTransition(
        scale: Tween<double>(begin: 1, end: widget.grow).animate(_shape),
        child: inside,
      );
    }
    if (widget.minimum > 0) {
      inside = ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minimum,
          minHeight: widget.minimum,
        ),
        child: Center(widthFactor: 1, heightFactor: 1, child: inside),
      );
    }

    if (widget.label != null) inside = ExcludeSemantics(child: inside);
    // Always there, so that lifting does not build what is inside anew.
    inside = Visibility.maintain(visible: !_lifted, child: inside);

    return Semantics(
      container: true,
      button: widget.button && (tappable || !widget.enabled) ? true : null,
      enabled: widget.button || widget.toggled != null || widget.checked != null
          ? widget.enabled
          : null,
      label: widget.label,
      value: widget.value,
      selected: widget.selected,
      toggled: widget.toggled,
      checked: widget.checked,
      inMutuallyExclusiveGroup: widget.oneOf ? true : null,
      onTap: tappable ? _tap : null,
      onLongPress: holdable ? _longPress : null,
      customSemanticsActions: widget.actions,
      child: FocusableActionDetector(
        focusNode: widget.focusNode,
        enabled: _pressable,
        includeFocusSemantics: _pressable,
        mouseCursor:
            tappable ? SystemMouseCursors.click : SystemMouseCursors.basic,
        shortcuts: holdable
            ? const {
                SingleActivator(LogicalKeyboardKey.contextMenu): _MenuIntent(),
                SingleActivator(LogicalKeyboardKey.f10, shift: true):
                    _MenuIntent(),
              }
            : null,
        actions: {
          if (tappable)
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) => _byKey(_tap),
            ),
          if (tappable)
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) => _byKey(_tap),
            ),
          if (holdable)
            _MenuIntent: CallbackAction<_MenuIntent>(
              onInvoke: (_) => _byKey(widget.onLongPress!),
            ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: _pressable
              ? (details) {
                  if (!_Apart.at(context, details.globalPosition)) _press();
                }
              : null,
          onTapUp: _pressable ? (_) => _release() : null,
          onTapCancel: _pressable ? _release : null,
          onTap: tappable ? _tap : null,
          onLongPress: holdable ? _longPress : null,
          onSecondaryTap: holdable ? widget.onLongPress : null,
          child: inside,
        ),
      ),
    );
  }
}

class _MenuIntent extends Intent {
  const _MenuIntent();
}

/// A control inside something that can be pressed: the finger on it gives its
/// tone to the control and not to what is around it.
class SakinaApart extends SingleChildRenderObjectWidget {
  const SakinaApart({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _Apart();
}

class _Apart extends RenderProxyBox {
  /// Whether [position] is over a control inside [context].
  static bool at(BuildContext context, Offset position) {
    var found = false;
    void look(RenderObject object) {
      if (found) return;
      if (object is _Apart && object.hasSize) {
        found = object.size.contains(object.globalToLocal(position));
        return;
      }
      object.visitChildren(look);
    }

    context.findRenderObject()?.visitChildren(look);
    return found;
  }
}

/// The colour of a thing, and the tone a finger gives it.
class _TonePainter extends CustomPainter {
  _TonePainter({
    required this.held,
    required this.shape,
    required this.ground,
    required this.tone,
    required this.corner,
    required this.corners,
    required this.tight,
    required this.mark,
    required this.lean,
  }) : super(repaint: Listenable.merge([held, shape]));

  final Animation<double> held;
  final Animation<double> shape;
  final Color? ground;
  final Color? tone;
  final double corner;
  final BorderRadius? corners;
  final double tight;
  final Size? mark;
  final double lean;

  @override
  void paint(Canvas canvas, Size size) {
    final own = ground;
    final under = tone;
    final strength = under == null ? 0.0 : held.value;
    final color = strength == 0
        ? own
        : own == null
            ? under!.withValues(alpha: under.a * strength)
            : Color.lerp(own, under, strength);
    if (color == null) return;
    final box = mark == null
        ? Offset.zero & size
        : Rect.fromCenter(
            center: size.center(Offset(lean, 0)),
            width: math.min(size.width, mark!.width),
            height: math.min(size.height, mark!.height),
          );
    final radius = corner + (tight - corner) * shape.value;
    final paint = Paint()..color = color;
    if (corners != null) {
      canvas.drawRRect(corners!.toRRect(box), paint);
    } else if (radius <= 0) {
      canvas.drawRect(box, paint);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          box,
          Radius.circular(math.min(radius, box.shortestSide / 2)),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_TonePainter old) =>
      old.ground != ground ||
      old.tone != tone ||
      old.corner != corner ||
      old.corners != corners ||
      old.tight != tight ||
      old.mark != mark ||
      old.lean != lean ||
      old.held != held ||
      old.shape != shape;
}

/// How a button looks: the one thing to do here, any other, or one that loses
/// something.
enum SakinaButtonKind { filled, plain, danger }

/// A button with words on it.
class SakinaButton extends StatelessWidget {
  const SakinaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = SakinaButtonKind.plain,
    this.icon,
    this.busy = false,
    this.wide = true,
  });

  final String label;

  /// Null: it cannot be pressed now.
  final VoidCallback? onPressed;
  final SakinaButtonKind kind;
  final IconData? icon;

  /// Its work is under way. The words breathe, and it cannot be pressed a second
  /// time.
  final bool busy;

  /// As wide as there is room, or only as its words.
  final bool wide;

  static const double _tall = 56;
  static const double _apple = 50;
  static const double _least = 64;

  /// Under this height the keyboard is up on a small phone, and the main button
  /// is as high as any.
  static const double _short = 400;

  static const double _icon = 20;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final shape = SakinaShape.of(context);
    final apple = isApple(context);
    final off = onPressed == null && !busy;
    // On the paper of an iPhone's question there are only fills of the ink.
    final onPaper = apple && SakinaPlateScope.of(context) == SakinaPlate.round;
    // Over a photo or the camera an iPhone's button is a piece of dark glass.
    final glass = apple && SakinaOnPicture.of(context);
    final (btn, btnHeld) = onPaper
        ? (palette.ink.withValues(alpha: .06), palette.ink.withValues(alpha: .14))
        : glass
            ? (
                palette.chip,
                Color.alphaBlend(palette.onViewer.withValues(alpha: .18), palette.chip),
              )
            : (palette.btn, palette.btnPressed);

    // The one that leads on from the foot of a page or a sheet.
    final main = wide &&
        kind == SakinaButtonKind.filled &&
        SakinaFootScope.of(context);
    final height = apple
        ? _apple
        : main && _free(context) > _short
            ? _tall
            : SakinaLayout.tapTarget;
    final (ground, tone, ink) = switch (kind) {
      _ when off => (palette.raised, palette.raised, palette.inkOff),
      SakinaButtonKind.filled => (
          palette.accent,
          palette.accentPressed,
          palette.onAccent,
        ),
      SakinaButtonKind.plain => (btn, btnHeld, glass ? palette.onViewer : palette.ink),
      SakinaButtonKind.danger => (btn, btnHeld, palette.lossInk),
    };

    final before = busy || icon == null ? null : Icon(icon, size: _icon, color: ink);
    final words = Breathing(
      waiting: busy,
      words: true,
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: SakinaType.row.copyWith(color: ink),
      ),
    );

    Widget inside = ConstrainedBox(
      constraints: BoxConstraints(minHeight: height, minWidth: _least),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: SakinaSpace.x12,
        ),
        child: Row(
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: SakinaSpace.x8,
          children: [
            if (before != null) before,
            Flexible(child: words),
          ],
        ),
      ),
    );
    if (glass) {
      inside = DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: SakinaGlass.rimOf(context),
          borderRadius: BorderRadius.circular(_apple / 2),
        ),
        child: inside,
      );
    }

    return SakinaPress(
      onTap: busy ? null : onPressed,
      enabled: !off && !busy,
      ground: ground,
      tone: tone,
      corner: apple ? _apple / 2 : shape.control,
      held: shape.held,
      grow: 1.02,
      label: label,
      value: busy ? L10n.of(context).t('kit.loading') : null,
      child: inside,
    );
  }

  static double _free(BuildContext context) =>
      MediaQuery.sizeOf(context).height -
      MediaQuery.viewInsetsOf(context).bottom;
}

/// Round what stands at the foot of a page or of a sheet: the filled button
/// there is taller on Android.
class SakinaFootScope extends InheritedWidget {
  const SakinaFootScope({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SakinaFootScope>() != null;

  @override
  bool updateShouldNotify(SakinaFootScope oldWidget) => false;
}

/// Where an icon button stands, when that changes how it looks: on the glass of
/// an iPhone's header, alone or beside another.
enum SakinaPlate {
  /// Its own round piece of glass.
  alone,

  /// One piece of glass under two or more of them.
  shared,

  /// On something that is glass or paper already, like the cross of a sheet.
  round,
}

/// Tells the [SakinaIconButton]s under it what they stand on.
class SakinaPlateScope extends InheritedWidget {
  const SakinaPlateScope({
    super.key,
    required this.plate,
    this.lean = 0,
    required super.child,
  });

  final SakinaPlate? plate;

  /// How far to the right of its middle a button draws its icon: two buttons 48
  /// wide have their icons 44 apart.
  final double lean;

  static SakinaPlate? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SakinaPlateScope>()?.plate;

  static double leanOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SakinaPlateScope>()?.lean ?? 0;

  @override
  bool updateShouldNotify(SakinaPlateScope old) =>
      old.plate != plate || old.lean != lean;
}

/// An icon that can be pressed. 48 to a finger, whatever is drawn.
class SakinaIconButton extends StatelessWidget {
  const SakinaIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  final IconData icon;

  /// What it does: a screen reader says it, and so does a mouse that rests on it.
  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  static const double _tone = 40;

  /// A piece of the iPhone's header.
  static const double piece = 44;

  /// The strength of the fill that glass can carry.
  static double fill(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? .10 : .08;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final plate = apple ? SakinaPlateScope.of(context) : null;
    final ink = onPressed == null ? palette.inkOff : color ?? palette.ink;
    final glass = palette.ink.withValues(alpha: fill(context));

    final side = switch (plate) {
      null => _tone,
      SakinaPlate.alone => piece,
      SakinaPlate.shared => 36.0,
      SakinaPlate.round => 30.0,
    };

    final lean =
        plate == SakinaPlate.shared ? SakinaPlateScope.leanOf(context) : 0.0;
    Widget drawing = SizedBox.square(
      dimension: SakinaLayout.tapTarget,
      child: Transform.translate(
        offset: Offset(lean, 0),
        child: Center(
          child: Icon(
            icon,
            size: plate == SakinaPlate.round ? 20 : 24,
            color: ink,
          ),
        ),
      ),
    );
    if (plate == SakinaPlate.alone) {
      drawing = Stack(
        alignment: Alignment.center,
        children: [
          SakinaGlass(
            borderRadius: BorderRadius.circular(piece / 2),
            child: const SizedBox.square(dimension: piece),
          ),
          drawing,
        ],
      );
    }

    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: RepaintBoundary(
        child: SakinaPress(
          onTap: onPressed,
          enabled: onPressed != null,
          label: label,
          ground: plate == SakinaPlate.round ? glass : null,
          tone: switch (plate) {
            null => apple ? palette.raised : palette.pressed,
            // Under the glass of the piece it would not be seen, so the piece
            // answers by growing.
            SakinaPlate.alone => null,
            SakinaPlate.shared => glass,
            SakinaPlate.round => palette.ink.withValues(alpha: .18),
          },
          corner: side / 2,
          held: SakinaShape.of(context).held,
          mark: Size.square(side),
          lean: lean,
          grow: plate == null || plate == SakinaPlate.round ? 1 : 1.06,
          child: drawing,
        ),
      ),
    );
  }
}

/// The round-cornered button over a list, with the one new thing to make there.
///
/// Android only. An iPhone has the same in its header, so there this draws
/// nothing.
class SakinaFab extends StatelessWidget {
  const SakinaFab({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  static const double side = 56;

  @override
  Widget build(BuildContext context) {
    if (isApple(context)) return const SizedBox.shrink();
    final palette = SakinaPalette.of(context);
    final shape = SakinaShape.of(context);

    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: RepaintBoundary(
        child: SakinaPress(
          onTap: onPressed,
          label: label,
          ground: palette.accent,
          tone: palette.accentPressed,
          corner: shape.control,
          held: shape.held,
          child: SizedBox.square(
            dimension: side,
            child: Center(child: Icon(icon, color: palette.onAccent)),
          ),
        ),
      ),
    );
  }
}
