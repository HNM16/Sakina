// MOTION: НАФАС — a skeleton breathes while content is being read.
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../theme.dart';

/// A block in the place of something that is still being read.
///
/// It breathes, and under reduce-motion it stands still in the same colour. A
/// screen of them then says "Loading" in words, since a still block does not:
/// see [ChatListSkeleton] and [MessageListSkeleton].
///
/// All of a screen breathe from one controller, [SkeletonPulse], and each only
/// paints itself a little lighter: no block has a layer of its own and none is
/// built again on the way.
class Skeleton extends StatelessWidget {
  const Skeleton({
    super.key,
    required this.width,
    required this.height,
    this.radius = 6,
  });

  /// `double.infinity` is fine and common — a line of text filling its row.
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _BlockPainter(
            color: SakinaPalette.of(context).raised,
            radius: radius,
            pulse: SakinaMotion.reduced(context)
                ? null
                : SkeletonPulse.maybeOf(context),
          ),
        ),
      );
}

class _BlockPainter extends CustomPainter {
  _BlockPainter({
    required this.color,
    required this.radius,
    required this.pulse,
  }) : super(repaint: pulse);

  final Color color;
  final double radius;
  final Animation<double>? pulse;

  @override
  void paint(Canvas canvas, Size size) {
    // Never to nothing: a block that comes and goes reads as flashing.
    const floor = SakinaMotion.nafasFloor;
    final strength = floor + (1 - floor) * (pulse?.value ?? 1);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      Paint()..color = color.withValues(alpha: color.a * strength),
    );
  }

  @override
  bool shouldRepaint(_BlockPainter old) =>
      old.color != color || old.radius != radius || old.pulse != pulse;
}

/// Says that a screen is being read: to a screen reader always, and on the
/// screen itself when nothing on it moves.
class _Loading extends StatelessWidget {
  const _Loading({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final words = L10n.of(context).t('kit.loading');
    return Semantics(
      container: true,
      label: words,
      excludeSemantics: true,
      child: SkeletonPulse(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (SakinaMotion.reduced(context))
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  SakinaSpace.x16,
                  SakinaSpace.x12,
                  SakinaSpace.x16,
                  SakinaSpace.x8,
                ),
                child: Text(
                  words,
                  textAlign: TextAlign.center,
                  style: SakinaType.sub
                      .copyWith(color: SakinaPalette.of(context).ink2),
                ),
              ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

/// Drives every [Skeleton] beneath it from a single controller.
///
/// Wrap a loading screen in one of these. Without it the skeletons render
/// static, which is a correct-if-plain fallback rather than a failure.
class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({super.key, required this.child});

  final Widget child;

  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PulseScope>()?.animation;

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SakinaMotion.pulse,
  );

  late final Animation<double> _animation =
      CurvedAnimation(parent: _controller, curve: SakinaMotion.both);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (SakinaMotion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      // reverse: true rather than repeat(): a sawtooth pulse snaps back to dim
      // at the top of each cycle, which is exactly the flashing this is meant
      // to avoid.
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _PulseScope(animation: _animation, child: widget.child);
}

class _PulseScope extends InheritedWidget {
  const _PulseScope({required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(_PulseScope oldWidget) => oldWidget.animation != animation;
}

/// What the chat list looks like while SQLite is opening.
///
/// Sized to the rows it replaces — same avatar diameter, same two lines, same
/// row height — so the real list does not shift anything when it lands. A
/// skeleton whose geometry does not match its content is worse than none: it
/// replaces "nothing is happening" with "everything jumped".
class ChatListSkeleton extends StatelessWidget {
  const ChatListSkeleton({super.key, this.rows = 7});

  final int rows;

  @override
  Widget build(BuildContext context) {
    final layout = SakinaLayout.of(context);

    return _Loading(
      child: ListView.builder(
        // Nothing here scrolls meaningfully; it exists for a few hundred
        // milliseconds and must not steal a fling that was meant for the real
        // list underneath it.
        physics: const NeverScrollableScrollPhysics(),
        itemCount: rows,
        itemBuilder: (context, index) => Padding(
          padding: EdgeInsets.symmetric(horizontal: layout.gutter),
          child: SizedBox(
            height: 72,
            child: Row(
              children: [
                Skeleton(
                  width: layout.avatarSize,
                  height: layout.avatarSize,
                  radius: layout.avatarSize / 2,
                ),
                const SizedBox(width: SakinaSpace.x12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Varied widths, from a fixed pattern rather than a random
                      // number: a skeleton that reshuffles on every rebuild is a
                      // distraction, and guardrail G17 rules out randomised
                      // jitter used to look human.
                      Skeleton(width: 120 + (index % 3) * 34, height: 12),
                      const SizedBox(height: 10),
                      Skeleton(width: 180 + (index % 4) * 26, height: 10),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What a conversation looks like before its history is read off disk.
///
/// Alternating sides and varied widths, because a column of identical grey
/// rectangles does not read as a conversation — and the point of a skeleton is
/// to say what is coming, not merely that something is.
class MessageListSkeleton extends StatelessWidget {
  const MessageListSkeleton({super.key, this.rows = 8});

  final int rows;

  /// A fixed pattern: width fraction, and whether it is on the sending side.
  static const _shape = <(double, bool)>[
    (0.55, false),
    (0.34, true),
    (0.72, false),
    (0.46, true),
    (0.60, true),
    (0.38, false),
    (0.66, true),
    (0.50, false),
  ];

  @override
  Widget build(BuildContext context) {
    final layout = SakinaLayout.of(context);
    final available = layout.detailPaneWidth - layout.gutter * 2;

    return _Loading(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(vertical: layout.gap),
        itemCount: rows,
        itemBuilder: (context, index) {
          final (fraction, mine) = _shape[index % _shape.length];
          return Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: layout.gutter, vertical: 3),
              child: Skeleton(
                width: (available * fraction).clamp(80.0, layout.bubbleMaxWidth(available)),
                height: 38,
                radius: SakinaShape.of(context).bubble,
              ),
            ),
          );
        },
      ),
    );
  }
}
