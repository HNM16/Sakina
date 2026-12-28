// Send, as it stands at the end of the field: beside words and beside a recording.
import 'package:flutter/material.dart';

import '../../../l10n.dart';
import '../../../layout.dart';
import '../../../theme.dart';
import '../../button.dart';
import '../../icons.dart';

/// Send: it stands where the microphone does, and takes its place at once.
class SendButton extends StatelessWidget {
  const SendButton({super.key, required this.onPressed, this.focusNode});

  final VoidCallback? onPressed;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final shape = SakinaShape.of(context);
    final off = onPressed == null;
    final label = L10n.of(context).t('kit.send');
    final side = apple ? SakinaIconButton.piece : SakinaLayout.tapTarget;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: SakinaPress(
        focusNode: focusNode,
        onTap: onPressed,
        enabled: !off,
        label: label,
        ground: off ? palette.raised : palette.accent,
        tone: palette.accentPressed,
        corner: apple ? side / 2 : shape.control,
        held: shape.held,
        mark: Size.square(side),
        grow: 1.06,
        child: SizedBox.square(
          dimension: SakinaLayout.tapTarget,
          child: Icon(SakinaIcons.send, color: off ? palette.inkOff : palette.onAccent),
        ),
      ),
    );
  }
}
