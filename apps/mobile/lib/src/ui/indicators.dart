// MOTION: ENTRANCE — the unread badge arrives and leaves with its count.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme.dart';

/// The unread count, which counts down to nothing when a chat is read.
///
/// Clearing a chat is a small satisfying moment and it deserves feedback.
/// Counting to zero and then collapsing is more satisfying than a badge
/// blinking out — and it is also more *informative*, because the shrink tells
/// you which row changed when several update at once.
///
/// Growing is instant, shrinking is animated: a new message should register
/// immediately, while the reward for reading can afford a fifth of a second.
///
/// It is 20 high at the usual text size and grows with the words. The number is
/// for the eye: whoever shows it says it in words where a screen reader needs it.
class UnreadBadge extends StatelessWidget {
  const UnreadBadge({
    super.key,
    required this.count,
    this.quiet = false,
    this.ring,
  });

  final int count;

  /// For a chat without sound.
  final bool quiet;

  /// The tone it lies on, where it lies over something: two wide, around it.
  final Color? ring;

  static const double height = 20;
  static const double _ringWidth = 2;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final ground = quiet ? palette.badgeQuiet : palette.accent;
    final ink = quiet ? palette.onBadgeQuiet : palette.onAccent;
    final side =
        math.max(height, MediaQuery.textScalerOf(context).scale(height * .8));

    return TweenAnimationBuilder<double>(
      // begin is only read on the first build, so starting from 0 gives the
      // count-up when a badge first appears. On every later build
      // TweenAnimationBuilder animates from wherever it currently is to the new
      // end, which is what makes 12 -> 0 tick through the numbers rather than
      // cutting to nothing.
      tween: Tween(begin: 0, end: count.toDouble()),
      duration: SakinaMotion.duration(context, SakinaMotion.base),
      curve: SakinaMotion.curve(context),
      builder: (context, value, child) {
        // Gone entirely, rather than a zero-sized box still holding a slot.
        if (value <= 0.02) return const SizedBox.shrink();

        // ceil, not round: while shrinking from 1 to 0 it should still read
        // "1" until it has actually gone, rather than flicking to 0 halfway.
        final shown = value.ceil();

        // 1 for any count of one or more; ramps to 0 only across the final
        // unit, so the last of the badge shrinks away instead of vanishing at
        // full size.
        final tail = value.clamp(0.0, 1.0);

        return Opacity(
          opacity: tail,
          child: Transform.scale(
            scale: 0.55 + 0.45 * tail,
            child: Container(
              constraints: BoxConstraints(minWidth: side, minHeight: side),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: ShapeDecoration(
                color: ground,
                shape: StadiumBorder(
                  side: ring == null
                      ? BorderSide.none
                      : BorderSide(
                          color: ring!,
                          width: _ringWidth,
                          strokeAlign: BorderSide.strokeAlignOutside,
                        ),
                ),
              ),
              // The factors size the badge to its own digits: without them
              // Center takes all the room it is offered, which in a row of the
              // chat list is the whole row.
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  shown > 999 ? '999+' : '$shown',
                  maxLines: 1,
                  // The figures of `num` have one width, so 9 -> 10 is the
                  // only step that changes the size of the badge.
                  style: SakinaType.num.copyWith(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
