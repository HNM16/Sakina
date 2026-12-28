// MOTION: GESTURE — the knob of a switch follows the finger that presses it.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../layout.dart';
import '../motion.dart';
import '../text_size.dart';
import '../theme.dart';
import 'button.dart';
import 'icons.dart';

/// One line of words that is cut in front of its last word and never in it.
///
/// Where a name is followed by a word of the app, «Фаррух печатает…», it is the
/// name that gives way. What must stay whole comes after the last no-break space
/// of [text]; without one the end is cut, as anywhere.
class SakinaLine extends StatelessWidget {
  const SakinaLine(this.text, {super.key, this.style, this.textScaler});

  final String text;
  final TextStyle? style;
  final TextScaler? textScaler;

  static const _hold = '\u00a0';

  @override
  Widget build(BuildContext context) {
    Text line(String words) => Text(
          words,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: style,
          textScaler: textScaler,
          // As wide as what is left of it: the word comes right after the dots.
          textWidthBasis: TextWidthBasis.longestLine,
        );

    final at = text.lastIndexOf(_hold);
    if (at <= 0) return line(text);
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: _LineParts(
        children: [
          line(text.substring(0, at)),
          // With no room even for this one, its end is cut: it never runs out
          // of the place it is given.
          line(text.substring(at)),
        ],
      ),
    );
  }
}

/// Something beside words that says no line of its own: a sign is a letter of a
/// font too, and where words are set on one line it would be taken for one.
class WithoutLine extends SingleChildRenderObjectWidget {
  const WithoutLine({super.key, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWithoutLine();
}

class _RenderWithoutLine extends RenderProxyBox {
  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) => null;

  @override
  double? computeDryBaseline(BoxConstraints constraints, TextBaseline baseline) => null;
}

class _LineParts extends MultiChildRenderObjectWidget {
  const _LineParts({required super.children});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLineParts();
}

class _LinePart extends ContainerBoxParentData<RenderBox> {}

/// The last part has the room it needs, and the first what is left.
class _RenderLineParts extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _LinePart>,
        RenderBoxContainerDefaultsMixin<RenderBox, _LinePart> {
  /// Less than this is no name any more.
  static const double _least = 16;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _LinePart) child.parentData = _LinePart();
  }

  RenderBox get _name => firstChild!;
  RenderBox get _word => lastChild!;

  @override
  double computeMinIntrinsicWidth(double height) =>
      _word.getMinIntrinsicWidth(height);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _name.getMaxIntrinsicWidth(height) + _word.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      _word.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _word.getMaxIntrinsicHeight(width);

  Size _place(
    BoxConstraints constraints,
    Size Function(RenderBox child, BoxConstraints constraints) layout,
  ) {
    final word = layout(_word, BoxConstraints(maxWidth: constraints.maxWidth));
    final left = constraints.maxWidth - word.width;
    final name =
        layout(_name, BoxConstraints(maxWidth: left < _least ? 0 : left));
    return constraints.constrain(
      Size(name.width + word.width, math.max(name.height, word.height)),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => _place(
        constraints,
        (child, constraints) => child.getDryLayout(constraints),
      );

  @override
  void performLayout() {
    size = _place(constraints, (child, constraints) {
      child.layout(constraints, parentUsesSize: true);
      return child.size;
    });
    (_name.parentData! as _LinePart).offset = Offset.zero;
    (_word.parentData! as _LinePart).offset = Offset(_name.size.width, 0);
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _word.getDistanceToActualBaseline(baseline);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_name.size.width > 0) context.paintChild(_name, offset);
    context.paintChild(
      _word,
      offset + (_word.parentData! as _LinePart).offset,
    );
  }
}

/// Rows that belong together, with what they are about over them and what one
/// has to know under them.
class SakinaGroup extends StatelessWidget {
  const SakinaGroup({
    super.key,
    this.title,
    this.foot,
    required this.children,
  });

  final String? title;
  final String? foot;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final side = EdgeInsets.symmetric(
      horizontal: SakinaLayout.of(context).gutter,
    );

    return Padding(
      padding: const EdgeInsets.only(top: SakinaSpace.x24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: side.copyWith(bottom: SakinaSpace.x8),
              // Words of their own to a screen reader. Without that they would be
              // the words of the whole group, and the foot of it would be read
              // before its rows.
              child: Semantics(
                container: true,
                header: true,
                child: Text(
                  title!,
                  style: SakinaType.label.copyWith(color: palette.ink2),
                ),
              ),
            ),
          for (final (index, child) in children.indexed)
            // A shaking finger aims at the row above and misses the red one.
            if (index > 0 && child is SakinaRow && child.danger)
              Padding(
                padding: const EdgeInsets.only(top: SakinaSpace.x8),
                child: child,
              )
            else
              child,
          if (foot != null)
            Padding(
              padding: side.copyWith(top: SakinaSpace.x8),
              child: Semantics(
                container: true,
                child: Text(
                  foot!,
                  style: SakinaType.sub.copyWith(color: palette.ink2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A row of a list: of settings, of people, of things to do.
///
/// With a [face] it is a person or a room, and its words are data: they end in
/// dots where there is no more room. Without one they are the app's own, and
/// those are never cut, they take another line.
///
/// A row with a face, a second line and a [value] is a row of the chats: 72
/// high, with the time beside the name. In large letters the name has the whole
/// width and two lines, and what stood beside it goes down to the second line.
class SakinaRow extends StatelessWidget {
  const SakinaRow({
    super.key,
    required this.title,
    this.sub,
    this.subLines = 1,
    this.icon,
    this.face,
    this.value,
    this.trailing,
    this.goesOn = false,
    this.danger = false,
    this.strong = false,
    this.enabled = true,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.label,
  });

  final String title;
  final String? sub;

  /// How many lines [sub] may take where it is data.
  final int subLines;
  final IconData? icon;
  final Widget? face;

  /// What is chosen, how much it is, or when it was.
  final String? value;
  final Widget? trailing;

  /// It opens a page: an iPhone shows it with an arrow.
  final bool goesOn;
  final bool danger;
  final bool strong;
  final bool enabled;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Said by a screen reader in place of the words.
  final String? label;

  @override
  Widget build(BuildContext context) => _RowFrame(
        title: title,
        sub: sub,
        subLines: subLines,
        icon: icon,
        face: face,
        value: value,
        trailing: trailing,
        goesOn: goesOn,
        danger: danger,
        strong: strong,
        enabled: enabled,
        selected: selected ? true : null,
        onTap: onTap,
        onLongPress: onLongPress,
        label: label,
      );
}

/// What a row and the rows with a switch or a mark have in common.
class _RowFrame extends StatelessWidget {
  const _RowFrame({
    required this.title,
    this.sub,
    this.subLines = 1,
    this.icon,
    this.face,
    this.value,
    this.amount = false,
    this.trailing,
    this.control,
    this.goesOn = false,
    this.danger = false,
    this.strong = false,
    this.names = false,
    this.enabled = true,
    this.selected,
    this.toggled,
    this.checked,
    this.oneOf = false,
    this.onTap,
    this.onLongPress,
    this.label,
  });

  final String title;
  final String? sub;
  final int subLines;
  final IconData? icon;
  final Widget? face;
  final String? value;

  /// The value is of the size and the strength of the title.
  final bool amount;
  final Widget? trailing;

  /// A mark at the end that draws itself under the finger on the row.
  final Widget Function(BuildContext context, Animation<double> held)? control;
  final bool goesOn;
  final bool danger;
  final bool strong;
  final bool names;
  final bool enabled;
  final bool? selected;
  final bool? toggled;
  final bool? checked;
  final bool oneOf;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? label;

  static const double _least = 52;
  static const double _faceAlone = 56;
  static const double _withFace = 64;
  static const double _chat = 72;
  static const double _within = (SakinaLayout.tapTarget - 24) / 2;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final layout = SakinaLayout.of(context);
    final apple = isApple(context);
    final large = SakinaTextSize.isLarge(context);

    final name = strong || face != null;
    final inChats = face != null && sub != null && value != null;
    final ink = !enabled
        ? palette.inkOff
        : danger
            ? palette.lossInk
            : palette.ink;
    final leadInk = !enabled
        ? palette.inkOff
        : danger
            ? palette.loss
            : palette.mountain;
    // Of chats to tick off none is the louder one; of a few things to choose
    // from, the chosen one is.
    final bold =
        checked == null || strong || names ? name : oneOf && checked == true;
    // A button at the end is drawn 12 inside its own edges, and what is drawn
    // ends where the words of the page do.
    final over = !inChats && trailing is SakinaIconButton ? _within : 0.0;

    final titleWords = Text(
      title,
      maxLines: name ? (large ? 2 : 1) : null,
      overflow: name ? TextOverflow.ellipsis : null,
      style: (bold ? SakinaType.row : SakinaType.body).copyWith(color: ink),
    );
    final subStyle = (inChats ? SakinaType.body : SakinaType.sub).copyWith(
      color: palette.ink2,
    );
    final subWords = sub == null
        ? null
        : name && subLines == 1
            ? SakinaLine(sub!, style: subStyle)
            : Text(
                sub!,
                maxLines: name ? subLines : null,
                overflow: name ? TextOverflow.ellipsis : null,
                style: subStyle,
              );
    final valueWords = value == null
        ? null
        : Text(
            value!,
            style: (inChats
                    ? SakinaType.num
                    : amount
                        ? SakinaType.body
                        : SakinaType.sub)
                .copyWith(
              color: !enabled
                  ? palette.inkOff
                  : amount
                      ? palette.ink
                      : palette.ink2,
              fontFeatures:
                  amount ? const [FontFeature.tabularFigures()] : null,
            ),
          );

    final Widget text;
    if (inChats) {
      text = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (large)
            titleWords
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: SakinaSpace.x8,
              children: [Expanded(child: titleWords), valueWords!],
            ),
          Row(
            spacing: SakinaSpace.x8,
            children: [
              Expanded(child: subWords!),
              if (large) valueWords!,
              if (trailing != null) trailing!,
            ],
          ),
        ],
      );
    } else {
      text = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (valueWords == null)
            titleWords
          else if (name)
            Row(
              spacing: SakinaSpace.x8,
              children: [Expanded(child: titleWords), valueWords],
            )
          else
            // The value goes under its title when the two no longer fit side by
            // side.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: SakinaSpace.x8,
              children: [titleWords, valueWords],
            ),
          if (subWords != null) subWords,
        ],
      );
    }

    final lead =
        face ?? (icon == null ? null : Icon(icon, size: 24, color: leadInk));
    final least = switch (null) {
      _ when inChats => _chat,
      _ when face != null && sub != null => _withFace,
      _ when face != null => _faceAlone,
      _ => _least,
    };

    final between = icon == null ? SakinaSpace.x12 : SakinaSpace.x16;
    Widget content(BuildContext context, Animation<double> held) =>
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: least),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              layout.gutter,
              inChats ? 10 : SakinaSpace.x8,
              math.max(0, layout.gutter - over),
              inChats ? 10 : SakinaSpace.x8,
            ),
            child: Row(
              children: [
                if (lead != null) ...[
                  ExcludeSemantics(child: lead),
                  SizedBox(width: between),
                ],
                Expanded(
                  child: label == null
                      ? text
                      : Semantics(
                          label: label,
                          excludeSemantics: true,
                          child: text,
                        ),
                ),
                if (!inChats && trailing != null) ...[
                  const SizedBox(width: SakinaSpace.x8),
                  SakinaApart(child: trailing!),
                ],
                if (control != null) ...[
                  SizedBox(width: between),
                  ExcludeSemantics(child: control!(context, held)),
                ],
                if (goesOn && apple && !danger) ...[
                  SizedBox(width: between),
                  Icon(
                    SakinaIcons.onward,
                    size: 20,
                    color: enabled ? palette.mountain : palette.inkOff,
                  ),
                ],
              ],
            ),
          ),
        );

    final pressable = onTap != null || onLongPress != null;
    // What cannot be pressed just now is still a button, and says so.
    if (!pressable && enabled && toggled == null && checked == null) {
      return Semantics(
        container: true,
        selected: selected,
        child: content(context, kAlwaysDismissedAnimation),
      );
    }
    return SakinaPress(
      onTap: onTap,
      onLongPress: onLongPress,
      enabled: enabled && pressable,
      button: toggled == null && checked == null,
      selected: selected,
      toggled: toggled,
      checked: checked,
      oneOf: oneOf,
      ground: selected == true ? palette.raised : null,
      tone: apple ? palette.raised : palette.pressed,
      builder: content,
    );
  }
}

/// A setting that is on or off. The whole row changes it.
class SakinaSwitchRow extends StatelessWidget {
  const SakinaSwitchRow({
    super.key,
    required this.title,
    this.sub,
    this.icon,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? sub;
  final IconData? icon;
  final bool value;

  /// Null: it cannot be changed now.
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => _RowFrame(
        title: title,
        sub: sub,
        icon: icon,
        enabled: onChanged != null,
        toggled: value,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        control: (context, held) => _Switch(
          on: value,
          enabled: onChanged != null,
          held: held,
        ),
      );
}

/// One of several of which one is chosen.
class SakinaRadioRow<T> extends StatelessWidget {
  const SakinaRadioRow({
    super.key,
    required this.title,
    this.sub,
    this.meta,
    required this.value,
    required this.group,
    required this.onChanged,
  });

  final String title;
  final String? sub;
  final String? meta;
  final T value;

  /// The one that is chosen now.
  final T group;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => _RowFrame(
        title: title,
        sub: sub,
        value: meta,
        enabled: onChanged != null,
        checked: value == group,
        oneOf: true,
        onTap: onChanged == null ? null : () => onChanged!(value),
        control: (context, held) => _Mark(on: value == group, square: false),
      );
}

/// One of several of which any number is chosen.
class SakinaCheckRow extends StatelessWidget {
  const SakinaCheckRow({
    super.key,
    required this.title,
    this.sub,
    this.amount,
    this.face,
    this.names = false,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String? sub;

  /// How much it is, which the choice is about: as large as its name.
  final String? amount;
  final Widget? face;

  /// It is a list of people, whose names are as strong as in every other.
  final bool names;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => _RowFrame(
        title: title,
        sub: sub,
        value: amount,
        amount: true,
        face: face,
        names: names,
        enabled: onChanged != null,
        checked: value,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        control: (context, held) => _Mark(on: value, square: true),
      );
}

/// Goes from one state to the other in the time of a state flip, and stands
/// still when nothing may move. Its children only paint.
mixin _Flips<W extends StatefulWidget> on State<W>, TickerProvider {
  bool get on;

  late final place = AnimationController(vsync: this, value: on ? 1 : 0);

  void flip() {
    final to = on ? 1.0 : 0.0;
    if (place.value == to && !place.isAnimating) return;
    if (SakinaMotion.reduced(context)) {
      place.value = to;
    } else {
      final time = isApple(context) ? SakinaMotion.knob : SakinaMotion.flip;
      place.animateTo(
        to,
        duration: SakinaMotion.duration(context, time),
        curve: SakinaMotion.settle,
      );
    }
  }

  @override
  void dispose() {
    place.dispose();
    super.dispose();
  }
}

class _Switch extends StatefulWidget {
  const _Switch({required this.on, required this.enabled, required this.held});

  final bool on;
  final bool enabled;
  final Animation<double> held;

  @override
  State<_Switch> createState() => _SwitchState();
}

class _SwitchState extends State<_Switch>
    with SingleTickerProviderStateMixin, _Flips {
  @override
  bool get on => widget.on;

  @override
  void didUpdateWidget(_Switch old) {
    super.didUpdateWidget(old);
    flip();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    return CustomPaint(
      size: const Size(52, 32),
      painter: _SwitchPainter(
        place: place,
        held: widget.held,
        apple: isApple(context),
        still: SakinaMotion.reduced(context),
        off: widget.enabled ? palette.switchOff : palette.raised,
        on: widget.enabled ? palette.accent : palette.raised,
        knobOff: widget.enabled ? palette.ground : palette.inkOff,
        knobOn: widget.enabled ? palette.onAccent : palette.inkOff,
        tick: widget.enabled ? palette.accent : palette.raised,
        edge: MediaQuery.highContrastOf(context) && widget.enabled
            ? palette.ink
            : null,
      ),
    );
  }
}

class _SwitchPainter extends CustomPainter {
  _SwitchPainter({
    required this.place,
    required this.held,
    required this.apple,
    required this.still,
    required this.off,
    required this.on,
    required this.knobOff,
    required this.knobOn,
    required this.tick,
    required this.edge,
  }) : super(repaint: Listenable.merge([place, held]));

  final Animation<double> place;
  final Animation<double> held;
  final bool apple;
  final bool still;
  final Color off;
  final Color on;
  final Color knobOff;
  final Color knobOn;
  final Color tick;
  final Color? edge;

  @override
  void paint(Canvas canvas, Size size) {
    final at = place.value;
    final press = still ? 0.0 : held.value;
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas.drawRRect(track, Paint()..color = Color.lerp(off, on, at)!);
    if (edge != null && at < 1) {
      canvas.drawRRect(
        track.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = edge!.withValues(alpha: 1 - at),
      );
    }

    final knob = Paint()..color = Color.lerp(knobOff, knobOn, at)!;
    if (apple) {
      // It widens towards the middle.
      final width = 28 + 6 * press;
      final left = 2 + 20 * at - 6 * press * at;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 2, width, 28),
          const Radius.circular(14),
        ),
        knob,
      );
      return;
    }
    // 16 off, 24 on, 28 under the finger.
    final rest = 16 + 8 * at;
    final side = rest + (28 - rest) * press;
    final centre = Offset(16 + 20 * at, 16);
    canvas.drawCircle(centre, side / 2, knob);
    if (at > 0) {
      final part = .6 + .4 * at;
      final path = Path()
        ..moveTo(centre.dx - 5.3 * part, centre.dy + .2 * part)
        ..lineTo(centre.dx - 1.8 * part, centre.dy + 3.7 * part)
        ..lineTo(centre.dx + 5.3 * part, centre.dy - 3.4 * part);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = tick.withValues(alpha: tick.a * at),
      );
    }
  }

  @override
  bool shouldRepaint(_SwitchPainter old) =>
      old.apple != apple ||
      old.still != still ||
      old.off != off ||
      old.on != on ||
      old.knobOff != knobOff ||
      old.knobOn != knobOn ||
      old.tick != tick ||
      old.edge != edge ||
      old.held != held;
}

/// The mark of a row that is chosen: a ring with a dot, a tick alone on an
/// iPhone, or a box with a tick.
/// It says what is chosen, also while nothing may be changed: then the words of
/// its row grow quiet, and it does not.
class _Mark extends StatefulWidget {
  const _Mark({required this.on, required this.square});

  final bool on;
  final bool square;

  static const double side = 24;

  @override
  State<_Mark> createState() => _MarkState();
}

class _MarkState extends State<_Mark>
    with SingleTickerProviderStateMixin, _Flips {
  @override
  bool get on => widget.on;

  @override
  void didUpdateWidget(_Mark old) {
    super.didUpdateWidget(old);
    flip();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final lone = !widget.square && isApple(context);
    final tick = Icon(
      SakinaIcons.sent,
      size: widget.square ? 20 : _Mark.side,
      color: widget.square ? palette.onAccent : palette.accentInk,
    );
    return SizedBox.square(
      dimension: _Mark.side,
      child: CustomPaint(
        painter: lone
            ? null
            : _MarkPainter(
                place: place,
                square: widget.square,
                off: MediaQuery.highContrastOf(context)
                    ? palette.ink
                    : palette.switchOff,
                on: palette.accent,
              ),
        child: widget.square || lone
            ? Center(
                child: FadeTransition(
                  opacity: place,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: .6, end: 1).animate(place),
                    child: tick,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({
    required this.place,
    required this.square,
    required this.off,
    required this.on,
  }) : super(repaint: place);

  final Animation<double> place;
  final bool square;
  final Color off;
  final Color on;

  @override
  void paint(Canvas canvas, Size size) {
    final at = place.value;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Color.lerp(off, on, at)!;
    if (square) {
      final box = RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(6),
      );
      if (at > 0) {
        canvas.drawRRect(
          box,
          Paint()..color = on.withValues(alpha: on.a * at),
        );
      }
      if (at < 1) canvas.drawRRect(box.deflate(1), edge);
      return;
    }
    final centre = size.center(Offset.zero);
    canvas.drawCircle(centre, 9, edge);
    if (at > 0) {
      canvas.drawCircle(centre, 5 * math.min(1, at), Paint()..color = on);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.square != square || old.off != off || old.on != on;
}
