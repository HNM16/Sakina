// MOTION: НАФАС — the time of a message that is on its way breathes until the
// server has it.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../theme.dart';
import 'button.dart';
import 'icons.dart';

/// Where a message stands among those its writer sent one after another. The
/// first is the oldest.
///
/// The corner that points at the writer is the tight one in [only] and [last].
enum BubbleChain { only, first, middle, last }

/// How far a message of one's own has got.
enum TickState {
  /// It is kept until there is a network again.
  waiting,

  /// It is on its way now.
  sending,
  sent,
  read,

  /// The server would not have it. Nothing happens to it by itself.
  failed,
}

/// How wide a message may be: most of its column, a little more of it on a
/// narrow phone.
double bubbleWidth(BuildContext context) {
  final layout = SakinaLayout.of(context);
  final column = math.min(layout.width, SakinaLayout.readableColumnWidth) -
      bubbleSide(context) * 2;
  return layout.bubbleMaxWidth(column);
}

/// How far the messages stand from the sides of their column: closer than the
/// rows of a list do.
double bubbleSide(BuildContext context) =>
    SakinaLayout.of(context).gutter - SakinaSpace.x8;

/// The space over a message: little inside a run of one writer's, more where
/// another begins.
double bubbleGap(BubbleChain chain) =>
    chain == BubbleChain.only || chain == BubbleChain.first ? 10 : 2;

/// The words on a message take their colours from here, so that what is drawn on
/// it need not know whose it is.
@immutable
class BubbleInk {
  const BubbleInk._({
    required this.ground,
    required this.held,
    required this.ink,
    required this.ink2,
    required this.within,
    required this.track,
  });

  factory BubbleInk.of(BuildContext context, {required bool mine}) {
    final p = SakinaPalette.of(context);
    return mine
        ? BubbleInk._(
            ground: p.mine,
            held: p.mineIn,
            ink: p.mineInk,
            ink2: p.mineInk2,
            within: p.mineIn,
            track: p.mineTrack,
          )
        : BubbleInk._(
            ground: p.theirs,
            held: p.theirsIn,
            ink: p.ink,
            ink2: p.theirsInk2,
            within: p.theirsIn,
            track: p.theirsTrack,
          );
  }

  final Color ground;

  /// Under a finger.
  final Color held;
  final Color ink;
  final Color ink2;

  /// What stands inside a message: a quotation, the button of a voice.
  final Color within;

  /// The part of a voice that has not been played.
  final Color track;
}

/// A message: its ground, its corners and all that a finger, a keyboard or a
/// screen reader can do with it. What it says is the [child].
///
/// It stands on its writer's side of the column, as wide as its words need and
/// never wider than [bubbleWidth]. A [picture] is 268 wide with an edge of 4
/// round it, and so has a [sound] or a file. With an author or a quotation the
/// [child] is a [SakinaBubbleBody].
class SakinaBubble extends StatelessWidget {
  const SakinaBubble({
    super.key,
    required this.mine,
    this.chain = BubbleChain.only,
    required this.child,
    this.picture = false,
    this.sound = false,
    this.onTap,
    this.onLongPress,
    this.label,
    this.actions,
  });

  final bool mine;
  final BubbleChain chain;
  final Widget child;
  final bool picture;
  final bool sound;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// All of it in one sentence, for a screen reader. Null: it reads the parts.
  final String? label;

  /// What a screen reader offers besides a tap and a long press.
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  static const double pictureWidth = 268;
  static const double pictureEdge = 4;

  /// What is pressed in it stands 2 further in, where it is drawn, so that it is
  /// 48 high to a finger in a message of 56.
  static const double soundEdge = 4;

  static BorderRadius cornersOf(
    SakinaShape shape, {
    required bool mine,
    required BubbleChain chain,
  }) {
    final round = Radius.circular(shape.bubble);
    final tail = chain == BubbleChain.only || chain == BubbleChain.last
        ? Radius.circular(shape.tail)
        : round;
    return BorderRadius.only(
      topLeft: round,
      topRight: round,
      bottomLeft: mine ? round : tail,
      bottomRight: mine ? tail : round,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ink = BubbleInk.of(context, mine: mine);
    final widest = bubbleWidth(context);
    final double? width;
    if (picture) {
      width = math.min(widest, pictureWidth);
    } else if (sound) {
      // Wider as words grow, so that the name of a file is not split.
      width = math.min(
        widest,
        232 + MediaQuery.textScalerOf(context).scale(36),
      );
    } else {
      width = null;
    }

    final content = DefaultTextStyle.merge(
      style: SakinaType.body.copyWith(color: ink.ink),
      child: IconTheme.merge(
        data: IconThemeData(color: ink.ink),
        child: Padding(
          padding: picture
              ? const EdgeInsets.all(pictureEdge)
              : sound
                  ? const EdgeInsets.all(soundEdge)
                  : const EdgeInsets.symmetric(
                      horizontal: SakinaSpace.x12,
                      vertical: 7,
                    ),
          child: _BubbleKind(
            kind: picture
                ? _Kind.picture
                : sound
                    ? _Kind.sound
                    : _Kind.words,
            child: child,
          ),
        ),
      ),
    );

    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: width ?? widest,
          minWidth: width ?? 0,
        ),
        child: SakinaPress(
          onTap: onTap,
          onLongPress: onLongPress,
          label: label,
          button: false,
          actions: actions,
          ground: ink.ground,
          tone: ink.held,
          corners: cornersOf(SakinaShape.of(context), mine: mine, chain: chain),
          child: content,
        ),
      ),
    );
  }
}

enum _Kind { words, picture, sound }

class _BubbleKind extends InheritedWidget {
  const _BubbleKind({required this.kind, required super.child});

  final _Kind kind;

  static _Kind of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_BubbleKind>()?.kind ??
      _Kind.words;

  @override
  bool updateShouldNotify(_BubbleKind old) => old.kind != kind;
}

/// What stands on a message over one another: who wrote it, the message it
/// answers, and what it says.
///
/// All of it is as wide as the widest of the three. A quotation reaches past the
/// words, almost to the edge of the message, so that its own words begin on
/// their line.
class SakinaBubbleBody extends StatelessWidget {
  const SakinaBubbleBody({
    super.key,
    this.author,
    this.authorColor,
    this.quote,
    required this.child,
  });

  final String? author;
  final Color? authorColor;
  final SakinaQuote? quote;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final kind = _BubbleKind.of(context);
    final ink = SakinaPalette.of(context).ink;
    return _Body(
      kind: kind,
      author: author == null
          ? null
          : Text(
              author!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SakinaType.label.copyWith(color: authorColor ?? ink),
            ),
      quote: quote,
      child: child,
    );
  }
}

enum _Slot { author, quote, child }

class _Body extends SlottedMultiChildRenderObjectWidget<_Slot, RenderBox> {
  const _Body({
    required this.kind,
    required this.author,
    required this.quote,
    required this.child,
  });

  final _Kind kind;
  final Widget? author;
  final Widget? quote;
  final Widget child;

  @override
  Iterable<_Slot> get slots => _Slot.values;

  @override
  Widget? childForSlot(_Slot slot) => switch (slot) {
        _Slot.author => author,
        _Slot.quote => quote,
        _Slot.child => child,
      };

  @override
  SlottedContainerRenderObjectMixin<_Slot, RenderBox> createRenderObject(
    BuildContext context,
  ) =>
      _RenderBody(kind);

  @override
  void updateRenderObject(BuildContext context, _RenderBody renderObject) =>
      renderObject.kind = kind;
}

class _RenderBody extends RenderBox
    with SlottedContainerRenderObjectMixin<_Slot, RenderBox> {
  _RenderBody(this._kind);

  _Kind _kind;
  set kind(_Kind value) {
    if (value == _kind) return;
    _kind = value;
    markNeedsLayout();
  }

  RenderBox? get _author => childForSlot(_Slot.author);
  RenderBox? get _quote => childForSlot(_Slot.quote);
  RenderBox get _child => childForSlot(_Slot.child)!;

  /// The edge round the name of the author where the message has little of its
  /// own.
  EdgeInsets get _round => switch (_kind) {
        _Kind.words => EdgeInsets.zero,
        _Kind.picture => const EdgeInsets.fromLTRB(8, 3, 8, 3),
        _Kind.sound => const EdgeInsets.fromLTRB(8, 3, 8, 2),
      };

  /// How far a quotation reaches past the words, and what is under it.
  (double side, double over, double under) get _out => switch (_kind) {
        _Kind.words => (8, 3, 5),
        _Kind.picture => (0, 0, 4),
        _Kind.sound => (0, 0, 4),
      };

  /// A message with a quotation is at least this wide, its edges included.
  static const double _least = 160 - 24;
  static const double _afterAuthor = 2;

  @override
  void performLayout() {
    final loose = constraints.loosen();
    final round = _round;
    var width = 0.0;
    final author = _author;
    if (author != null) {
      author.layout(loose.deflate(round), parentUsesSize: true);
      width = author.size.width + round.horizontal;
    }
    final (side, over, under) = _out;
    final quote = _quote;
    if (quote != null) {
      // As wide as the name in it needs: its words are only a reminder.
      width = math.max(
        width,
        math.max(
          _least,
          quote.getMaxIntrinsicWidth(double.infinity) - side * 2,
        ),
      );
    }
    _child.layout(loose, parentUsesSize: true);
    width = constraints.constrainWidth(math.max(width, _child.size.width));
    if (_child.size.width < width) {
      _child.layout(
        // Its words had this room before, so they are not laid out again.
        loose.copyWith(minWidth: width),
        parentUsesSize: true,
      );
    }

    var top = 0.0;
    if (author != null) {
      _put(author, Offset(round.left, round.top));
      top = author.size.height + round.vertical;
    }
    if (quote != null) {
      quote.layout(
        BoxConstraints.tightFor(width: width + side * 2),
        parentUsesSize: true,
      );
      if (author == null) {
        top = -over;
      } else if (_kind == _Kind.words) {
        top += _afterAuthor;
      }
      _put(quote, Offset(-side, top));
      top += quote.size.height + under;
    }
    _put(_child, Offset(0, top));
    size = constraints.constrain(Size(width, top + _child.size.height));
  }

  void _put(RenderBox child, Offset at) =>
      (child.parentData! as BoxParentData).offset = at;

  Iterable<RenderBox> get _shown => [
        if (_author != null) _author!,
        if (_quote != null) _quote!,
        _child,
      ];

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _shown) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  /// A quotation is hit where it is seen, past the words.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    for (final child in _shown.toList().reversed) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, at) => child.hitTest(result, position: at),
      );
      if (hit) return true;
    }
    return false;
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) =>
      _shown.forEach(visitor);
}

/// The time of a message, whether it was changed, and how far it has got.
class SakinaStamp extends StatelessWidget {
  const SakinaStamp({
    super.key,
    required this.time,
    this.tick,
    this.edited = false,
    this.mine = false,
    this.overPicture = false,
  });

  final String time;

  /// Only for one's own.
  final TickState? tick;
  final bool edited;
  final bool mine;

  /// On a dark plate of its own, to be read on any photo.
  final bool overPicture;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final l10n = L10n.of(context);
    final color =
        overPicture ? palette.onChip : BubbleInk.of(context, mine: mine).ink2;

    Widget line = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 3,
      children: [
        Text(
          edited ? '${l10n.t('kit.edited')} $time' : time,
          maxLines: 1,
          softWrap: false,
          style: SakinaType.num.copyWith(color: color),
        ),
        if (tick != null) SakinaTick(state: tick!, color: color),
      ],
    );
    if (tick == TickState.sending) line = _OnItsWay(child: line);
    if (!overPicture) return line;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.chip,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: line,
      ),
    );
  }
}

/// Breathes while it is there. The words of a message do not: only this small
/// line does.
class _OnItsWay extends StatefulWidget {
  const _OnItsWay({required this.child});

  final Widget child;

  @override
  State<_OnItsWay> createState() => _OnItsWayState();
}

class _OnItsWayState extends State<_OnItsWay>
    with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: SakinaMotion.nafas,
    value: 1,
    lowerBound: SakinaMotion.nafasWords,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (SakinaMotion.reduced(context)) {
      _breath
        ..stop()
        ..value = 1;
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _breath, child: widget.child);
}

/// One sign for how far a message has got. A screen reader says it in words.
class SakinaTick extends StatelessWidget {
  const SakinaTick({super.key, required this.state, this.color});

  final TickState state;

  /// The ink of the line it stands in. A failed one is in the colour of loss
  /// where nothing is said.
  final Color? color;

  static const double side = 16;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final (icon, word) = switch (state) {
      TickState.waiting => (SakinaIcons.waiting, 'kit.tick.sending'),
      TickState.sending => (SakinaIcons.waiting, 'kit.tick.sending'),
      TickState.sent => (SakinaIcons.sent, 'kit.tick.sent'),
      TickState.read => (SakinaIcons.readTicks, 'kit.tick.read'),
      TickState.failed => (SakinaIcons.failed, 'kit.not_sent'),
    };
    return Icon(
      icon,
      size: MediaQuery.textScalerOf(context).scale(side),
      color: color ?? (state == TickState.failed ? palette.loss : palette.ink2),
      semanticLabel: L10n.of(context).t(word),
    );
  }
}

/// The words of a message with its time in the lower right corner.
///
/// The time stands beside the last word where there is room for it, and under
/// it where there is not. It never lies on a word.
class SakinaWords extends MultiChildRenderObjectWidget {
  SakinaWords({super.key, required InlineSpan text, required SakinaStamp stamp})
      : super(
          children: [
            Builder(
              builder: (context) => RichText(
                textScaler: MediaQuery.textScalerOf(context),
                text: TextSpan(
                  style: DefaultTextStyle.of(context).style,
                  children: [text],
                ),
              ),
            ),
            stamp,
          ],
        );

  /// Between the last word and the time.
  static const double apart = 8;

  /// The time stands on the line of the words: the smaller letters lie lower in
  /// their line than the larger do in theirs.
  static const double lower = 1.5;

  @override
  RenderBox createRenderObject(BuildContext context) =>
      _RenderWords(MediaQuery.textScalerOf(context).scale(16) / 16);

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) =>
      (renderObject as _RenderWords).scale =
          MediaQuery.textScalerOf(context).scale(16) / 16;
}

class _WordsParent extends ContainerBoxParentData<RenderBox> {}

class _RenderWords extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _WordsParent>,
        RenderBoxContainerDefaultsMixin<RenderBox, _WordsParent> {
  _RenderWords(this._scale);

  double _scale;
  set scale(double value) {
    if (value == _scale) return;
    _scale = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _WordsParent) child.parentData = _WordsParent();
  }

  double get _apart => SakinaWords.apart;

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
        firstChild!.getMinIntrinsicWidth(height),
        lastChild!.getMinIntrinsicWidth(height),
      );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild!.getMaxIntrinsicWidth(height) +
      _apart +
      lastChild!.getMaxIntrinsicWidth(height);

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeDryLayout(BoxConstraints(maxWidth: width)).height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  /// The size of all of it, and whether the time has a line of its own.
  (Size, bool) _measure(
    BoxConstraints constraints,
    Size words,
    Size stamp,
    double last,
  ) {
    final beside = last + _apart + stamp.width;
    final under = beside > constraints.maxWidth;
    final size = constraints.constrain(
      Size(
        math.max(words.width, under ? stamp.width : beside),
        words.height + (under ? stamp.height + 6 * _scale : 0),
      ),
    );
    return (size, under);
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final loose = constraints.loosen();
    final words = firstChild!.getDryLayout(loose);
    final stamp = lastChild!.getDryLayout(loose);
    // Where the last word ends is known only once it is laid out: here it is
    // taken to end where the longest line does.
    return _measure(constraints, words, stamp, words.width).$1;
  }

  @override
  void performLayout() {
    final loose = constraints.loosen();
    final words = firstChild!..layout(loose, parentUsesSize: true);
    final stamp = lastChild!..layout(loose, parentUsesSize: true);
    final paragraph = words as RenderParagraph;
    final end = paragraph.getOffsetForCaret(
      TextPosition(offset: paragraph.text.toPlainText().length),
      Rect.zero,
    );
    final (own, _) = _measure(constraints, words.size, stamp.size, end.dx);
    size = own;
    (words.parentData! as _WordsParent).offset = Offset.zero;
    (stamp.parentData! as _WordsParent).offset = Offset(
      size.width - stamp.size.width,
      size.height - stamp.size.height - SakinaWords.lower * _scale,
    );
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      firstChild!.getDistanceToActualBaseline(baseline);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// The message an answer is to: who wrote it and its first words, on one line.
class SakinaQuote extends StatelessWidget {
  const SakinaQuote({
    super.key,
    required this.author,
    required this.text,
    this.icon,
    this.authorColor,
    this.mine = false,
    this.onTap,
  });

  final String author;
  final String text;

  /// What it was when it was not words.
  final IconData? icon;

  /// The colour that is this person's everywhere. In a message of one's own the
  /// name is in the ink of the message, on which that colour could not be read.
  final Color? authorColor;

  /// It stands in a message of one's own.
  final bool mine;

  /// Goes to the message.
  final VoidCallback? onTap;

  static const double corner = 14;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final ink = BubbleInk.of(context, mine: mine);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          author,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: SakinaType.label
              .copyWith(color: mine ? ink.ink : authorColor ?? ink.ink),
        ),
        Row(
          spacing: SakinaSpace.x4,
          children: [
            if (icon != null) Icon(icon, size: 16, color: ink.ink),
            Expanded(
              child: _AsksNoWidth(
                child: Text(
                  text.replaceAll('\n', ' '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SakinaType.sub.copyWith(color: ink.ink),
                ),
              ),
            ),
          ],
        ),
      ],
    );
    final quote = SakinaPress(
      onTap: onTap,
      button: false,
      ground: ink.within,
      tone: mine ? Color.lerp(ink.within, ink.ink, .18) : palette.pressed,
      corner: corner,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 5, 8, 6),
        child: words,
      ),
    );
    return onTap == null ? quote : SakinaApart(child: quote);
  }
}

/// Takes the width it is given and never makes a message wider for itself.
class _AsksNoWidth extends SingleChildRenderObjectWidget {
  const _AsksNoWidth({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAsksNoWidth();
}

class _RenderAsksNoWidth extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => 0;
}
