// The plates that lie over a picture: its time, its length, and what it costs to
// see it. They are dark in every theme, so that they are read on any photo.
import 'package:flutter/material.dart';

import '../../../../layout.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../icons.dart';
import '../../../motion_primitives.dart';

/// A small plate in a corner of a picture.
class PicturePlate extends StatelessWidget {
  const PicturePlate({super.key, required this.child});

  final Widget child;

  /// From the edges of the picture.
  static const double inset = 8;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: SakinaPalette.of(context).chip,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: child,
        ),
      );
}

/// «▶ 0:34», and the size beside it where the video is not on the phone.
class LengthPlate extends StatelessWidget {
  const LengthPlate(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) {
    final ink = SakinaPalette.of(context).onChip;
    return PicturePlate(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          Icon(SakinaIcons.play, size: 16, color: ink),
          Flexible(
            child: Text(
              words,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SakinaType.num.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

/// The plate in the middle of a picture: a sign and a few words, or the sign
/// alone where the words would not fit [widest].
class MiddlePlate extends StatelessWidget {
  const MiddlePlate({
    super.key,
    required this.icon,
    required this.words,
    this.short,
    required this.widest,
    this.breathing = false,
    this.tall = false,
  });

  final IconData icon;
  final String words;

  /// In place of [words] where they would take more than two lines, or the
  /// picture is too small for them.
  final String? short;

  /// The width of the picture.
  final double widest;

  /// What is on its way says so by breathing.
  final bool breathing;

  /// A full finger high: the plate alone is what is pressed.
  final bool tall;

  static const double _icon = 22;
  static const EdgeInsets _round = EdgeInsets.fromLTRB(10, 6, 12, 6);
  static const double _apart = 6;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    // Measured in the letters it is written in.
    final style = DefaultTextStyle.of(context)
        .style
        .merge(SakinaType.row.copyWith(color: palette.onChip, fontWeight: FontWeight.w500));
    final room = widest - PicturePlate.inset * 2 - _round.horizontal - _icon - _apart;
    var shown = words;
    if (short != null) {
      final painter = TextPainter(
        text: TextSpan(text: words, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      if (painter.width > room) shown = short!;
      painter.dispose();
    }
    final sign = Icon(icon, size: _icon, color: palette.onChip);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.chip,
        borderRadius: BorderRadius.circular(SakinaShape.of(context).control),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: widest - PicturePlate.inset * 2,
          minHeight: tall ? 44 : 0,
        ),
        child: Padding(
          padding: _round,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: _apart,
            children: [
              breathing ? Breathing(waiting: true, child: sign) : sign,
              Flexible(child: Text(shown, textAlign: TextAlign.center, style: style)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A [MiddlePlate] that is pressed by itself, 48 to a finger.
class PlateButton extends StatelessWidget {
  const PlateButton({super.key, required this.label, required this.onTap, required this.child});

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => SakinaPress(
        onTap: onTap,
        label: label,
        minimum: SakinaLayout.tapTarget,
        corner: SakinaShape.of(context).control,
        child: child,
      );
}

/// The round sign that a video can be played.
class PlayRound extends StatelessWidget {
  const PlayRound({super.key});

  static const double side = 52;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: palette.chip, shape: BoxShape.circle),
      child: SizedBox.square(
        dimension: side,
        child: Icon(SakinaIcons.play, size: 32, color: palette.onChip),
      ),
    );
  }
}
