// The one shape of every page of sign-in: a question, one thing to answer it
// with, and at most one button at the foot.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../text_size.dart';
import '../../layout.dart';
import '../../theme.dart';
import '../button.dart';
import '../icons.dart';
import '../notice.dart';
import '../page.dart';
import 'balanced_text.dart';

/// The height that is left over the keyboard.
double freeHeight(BuildContext context) =>
    MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom;

/// Under this the keyboard is up on a small phone, and everything stands closer.
const double shortFree = 400;

/// A page of sign-in.
class StepPage extends StatefulWidget {
  const StepPage({
    super.key,
    required this.children,
    this.headerTitle = '',
    this.back = true,
    this.banner,
    this.button,
    this.note,
    this.keep,
    this.keepFor,
  });

  final List<Widget> children;

  /// The question beside the arrow back, where there is no room for it below.
  final String headerTitle;

  /// False where there is nothing to go back to.
  final bool back;

  /// A sentence under the header: there is no connection.
  final String? banner;

  /// The one main button.
  final Widget? button;

  /// Words at the foot where no button can be.
  final String? note;

  /// Kept in sight when the keyboard comes, and whenever [keepFor] changes.
  final GlobalKey? keep;
  final Object? keepFor;

  @override
  State<StepPage> createState() => _StepPageState();
}

class _StepPageState extends State<StepPage> {
  (double, Object?, Object?)? _kept;

  /// Where the content of the page begins, and what lies over its end.
  final _top = GlobalKey();
  final _foot = GlobalKey();

  void _keepInSight(double free) {
    // A banner that comes or goes moves the field as much as an error does.
    final wanted = (free, widget.keepFor, widget.banner);
    if (wanted == _kept) return;
    _kept = wanted;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = widget.keep?.currentContext;
      if (at == null || !at.mounted) return;
      final box = at.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      // Its lower edge comes into sight, with the sentence under the box. Where
      // there is not room for all of it, the line that is written on stays.
      // Nothing moves when it is in sight already.
      final viewport = RenderAbstractViewport.of(box);
      final position = Scrollable.of(at).position;
      // On an iPhone the page runs on under the header and the foot, so what
      // they cover, and the soft edge over the foot, do not count as seen.
      var above = 0.0;
      var below = 0.0;
      if (isApple(at)) {
        final top = _top.currentContext?.findRenderObject();
        if (top != null) above = viewport.getOffsetToReveal(top, 0).offset;
        final foot = _foot.currentContext?.findRenderObject();
        if (foot is RenderBox) below = foot.size.height + SakinaSpace.x24;
      }
      var wanted = math.max(
        position.pixels,
        viewport.getOffsetToReveal(box, 1).offset + below,
      );
      final line = _input(at);
      if (line != null) {
        wanted = math.min(
          wanted,
          viewport.getOffsetToReveal(line, 0).offset - above - SakinaSpace.x8,
        );
      }
      wanted = wanted.clamp(position.minScrollExtent, position.maxScrollExtent);
      if (wanted != position.pixels) position.jumpTo(wanted);
    });
  }

  /// The line that is written on, inside [field].
  static RenderObject? _input(BuildContext field) {
    RenderObject? found;
    void look(Element element) {
      if (found != null) return;
      if (element.widget is TextField) {
        found = element.findRenderObject();
      } else {
        element.visitChildElements(look);
      }
    }

    field.visitChildElements(look);
    return found;
  }

  @override
  Widget build(BuildContext context) {
    final free = freeHeight(context);
    final short = free <= shortFree;
    // The page itself keeps a wide screen's content in a column; inside it the
    // room at the sides is the same as on a phone.
    final gutter = SakinaLayout.of(context).gutter;
    final side = SakinaPageSides.of(context);
    final banner = widget.banner;
    if (widget.keep != null) _keepInSight(free);

    final button = widget.button;
    final note = widget.note;
    Widget? foot;
    if (button != null || note != null) {
      final children = [
        if (note != null)
          Text(
            note,
            textAlign: TextAlign.center,
            style: SakinaType.sub
                .copyWith(color: SakinaPalette.of(context).ink2),
          ),
        if (button != null) button,
      ];
      foot = short
          ? Padding(
              padding: EdgeInsets.fromLTRB(
                side,
                SakinaSpace.x8,
                side,
                SakinaSpace.x8 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: SakinaSpace.x8,
                children: children,
              ),
            )
          : SakinaFoot(children: children);
    }

    return SakinaPage(
      title: SakinaTitle(widget.headerTitle),
      // Nothing, where the arrow would offer a way that is not there.
      leading: widget.back ? null : const SizedBox.shrink(),
      ground: SakinaGround.plain,
      banner: banner == null
          ? null
          : Semantics(
              liveRegion: true,
              child: SakinaBanner(text: banner, icon: SakinaIcons.offline),
            ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            key: _top,
            padding: EdgeInsets.only(
              top: banner == null
                  ? (short ? 0 : SakinaSpace.x8)
                  : (short ? SakinaSpace.x12 : SakinaSpace.x24),
              bottom: short ? SakinaSpace.x8 : SakinaSpace.x24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final child in widget.children)
                  if (child is StepWide)
                    child
                  else
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: gutter),
                      child: child,
                    ),
              ],
            ),
          ),
        ),
      ],
      foot: foot == null ? null : KeyedSubtree(key: _foot, child: foot),
    );
  }
}

/// A child of a [StepPage] that is as wide as the page and keeps its own room
/// at the sides, as a row does.
class StepWide extends StatelessWidget {
  const StepWide({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// The question a page asks. It grows less than reading text, or long words
/// would split, and it takes as many lines as it needs.
class StepTitle extends StatelessWidget {
  const StepTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        namesRoute: true,
        child: BalancedText(
          text,
          textScaler:
              SakinaTextSize.capped(context, SakinaTextSize.largeTitleCap),
          style: (freeHeight(context) <= shortFree
                  ? SakinaType.title
                  : SakinaType.large)
              .copyWith(color: SakinaPalette.of(context).ink),
        ),
      );
}

/// A paragraph under the question.
class StepText extends StatelessWidget {
  const StepText(this.text, {super.key, this.strong = false, this.small = false});

  final String text;

  /// In the ink of the text, not the quiet one.
  final bool strong;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    return Text(
      text,
      style: (small ? SakinaType.sub : SakinaType.body)
          .copyWith(color: strong ? palette.ink : palette.ink2),
    );
  }
}

/// The main button of a page of sign-in.
class StepButton extends StatelessWidget {
  const StepButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => SakinaButton(
        label: label,
        onPressed: onPressed,
        busy: busy,
        kind: SakinaButtonKind.filled,
      );
}
