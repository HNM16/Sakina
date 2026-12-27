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
/// view, and the words above them scroll. [actions] are given in the order they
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

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: title == null ? null : Text(title!),
        content: content,
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: SakinaSpace.x8,
              children: actions,
            ),
          ),
        ],
      );
}
