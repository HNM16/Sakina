// MOTION: ENTRANCE — a question appears once, over everything, and stands
// still.
import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme.dart';

/// Opens a [SakinaDialog] over everything, the tab bar included.
///
/// [builder] returns the dialog; the dark behind it comes from the theme. It
/// closes with a tap beside it or with Back, and then gives null.
Future<T?> showSakinaDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) =>
    showDialog<T>(
      context: context,
      animationStyle: AnimationStyle(
        duration: SakinaMotion.duration(context, SakinaMotion.quick),
        reverseDuration: SakinaMotion.duration(context, SakinaMotion.quick),
        curve: SakinaMotion.settle,
      ),
      builder: builder,
    );

/// A question in the middle of the screen.
///
/// The answers stand under each other, each as wide as the dialog, so that a
/// long word in Tajik or in large letters has the whole width. They stay in
/// view and the words above them scroll, as long as that leaves room for the
/// words; over a keyboard on a small phone everything scrolls together. A bar
/// at the side says that there is more. [actions] are given in the order they
/// are read: what the question is about first, the way out of it last.
class SakinaDialog extends StatelessWidget {
  const SakinaDialog({
    super.key,
    this.title,
    this.content,
    required this.actions,
  });

  final String? title;
  final Widget? content;
  final List<Widget> actions;

  /// The words of an answer that loses something.
  static ButtonStyle loss(BuildContext context) => OutlinedButton.styleFrom(
        foregroundColor: SakinaPalette.of(context).lossInk,
      );

  /// The words have at least so many lines when the answers stay in view.
  static const _lines = 6;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context);
    final free = size.height -
        MediaQuery.viewInsetsOf(context).bottom -
        MediaQuery.viewPaddingOf(context).top;
    final answers = actions.length * (scale.scale(SakinaSpace.x24) + SakinaSpace.x24 + SakinaSpace.x8);
    final together = free - answers - SakinaSpace.x24 * 4 <
        scale.scale(SakinaSpace.x24) * _lines;

    final stack = SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SakinaSpace.x8,
        children: actions,
      ),
    );

    return ScrollConfiguration(
      behavior: const _ShowsMore(),
      child: AlertDialog(
        scrollable: true,
        insetPadding: together
            ? const EdgeInsets.symmetric(
                horizontal: SakinaSpace.x24,
                vertical: SakinaSpace.x8,
              )
            : null,
        title: title == null ? null : Text(title!),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (content != null) content!,
            if (together) ...[const SizedBox(height: SakinaSpace.x16), stack],
          ],
        ),
        actions: together ? null : [stack],
      ),
    );
  }
}

/// A bar that is there for as long as there is more than can be seen.
class _ShowsMore extends MaterialScrollBehavior {
  const _ShowsMore();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      details.controller == null || axisDirectionToAxis(details.direction) == Axis.horizontal
          ? child
          : Scrollbar(
              controller: details.controller,
              thumbVisibility: true,
              child: child,
            );
}

/// Why something was not taken, under the field it is about. It comes into view
/// by itself.
class SakinaReason extends StatefulWidget {
  const SakinaReason(this.sentence, {super.key});

  final String sentence;

  /// For `InputDecoration.error`: null while there is nothing to say.
  static Widget? of(String? sentence) =>
      sentence == null ? null : SakinaReason(sentence);

  @override
  State<SakinaReason> createState() => _SakinaReasonState();
}

class _SakinaReasonState extends State<SakinaReason> {
  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(SakinaReason oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sentence != widget.sentence) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Scrollable.ensureVisible(
          context,
          duration: SakinaMotion.duration(context, SakinaMotion.quick),
          curve: SakinaMotion.settle,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      });

  @override
  Widget build(BuildContext context) => Text(
        widget.sentence,
        style: Theme.of(context).inputDecorationTheme.errorStyle ??
            TextStyle(color: SakinaPalette.of(context).lossInk),
      );
}
