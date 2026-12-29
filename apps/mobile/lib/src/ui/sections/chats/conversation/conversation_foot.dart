import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../layout.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../glass.dart';
import '../../../notice.dart';
import '../../../page.dart';

/// A plain button of the chat page: in the tone that a field has there, since
/// the page is darker than any other.
class ChatButton extends StatelessWidget {
  const ChatButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
    this.wide = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = SakinaPalette.of(context);
    return Theme(
      data: theme.copyWith(
        extensions: [
          for (final extension in theme.extensions.values)
            if (extension is! SakinaPalette) extension,
          palette.copyWith(btn: palette.fieldBar),
        ],
      ),
      child: SakinaButton(
        label: label,
        onPressed: onPressed,
        busy: busy,
        wide: wide,
      ),
    );
  }
}

/// What stands in the place of the field where one does not write but can do
/// something else: «Разблокировать», the sound of a channel.
class FootButton extends StatelessWidget {
  const FootButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final button = ChatButton(label: label, onPressed: onPressed, busy: busy);
    if (isApple(context)) return SakinaFoot(children: [button]);
    final palette = SakinaPalette.of(context);
    final media = MediaQuery.of(context);
    final side = SakinaPageSides.of(context);
    return ColoredBox(
      color: palette.bar,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          side + media.padding.left,
          SakinaSpace.x8,
          side + media.padding.right,
          SakinaSpace.x8 + media.padding.bottom,
        ),
        child: button,
      ),
    );
  }
}

/// Why there is no field, where nothing can be done about it here.
class FootNote extends StatelessWidget {
  const FootNote(this.sentence, {super.key});

  final String sentence;

  static const double _corner = 20;
  static const double _least = 44;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final media = MediaQuery.of(context);
    final side = SakinaFoot.sideOf(context);
    if (isApple(context)) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          side + media.padding.left,
          SakinaSpace.x8,
          side + media.padding.right,
          math.max(SakinaSpace.x8, media.padding.bottom - 10),
        ),
        child: Align(
          heightFactor: 1,
          child: SakinaGlass(
            borderRadius: BorderRadius.circular(_corner),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _least),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Text(
                  sentence,
                  textAlign: TextAlign.center,
                  style: SakinaType.sub.copyWith(color: palette.ink),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return ColoredBox(
      color: palette.bar,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          side + media.padding.left,
          SakinaSpace.x8,
          side + media.padding.right,
          SakinaSpace.x8 + media.padding.bottom,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: SakinaLayout.tapTarget),
          child: Center(
            heightFactor: 1,
            child: Text(
              sentence,
              textAlign: TextAlign.center,
              style: SakinaType.sub.copyWith(color: palette.ink2),
            ),
          ),
        ),
      ),
    );
  }
}
