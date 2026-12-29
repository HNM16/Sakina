// MOTION: НАФАС — a skeleton breathes while content is being read.
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../still.dart';
import '../theme.dart';
import 'bubble.dart';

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
    this.radius = 4,
    this.corners,
    this.color,
  });

  /// `double.infinity` is fine and common — a line of text filling its row.
  final double width;
  final double height;
  final double radius;

  /// Instead of [radius], where the corners are not all the same.
  final BorderRadius? corners;

  /// The tone of a pressed thing when null.
  final Color? color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _BlockPainter(
            color: color ?? SakinaPalette.of(context).pressed,
            corners: corners ?? BorderRadius.circular(radius),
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
    required this.corners,
    required this.pulse,
  }) : super(repaint: pulse);

  final Color color;
  final BorderRadius corners;
  final Animation<double>? pulse;

  @override
  void paint(Canvas canvas, Size size) {
    // Never to nothing: a block that comes and goes reads as flashing.
    const floor = SakinaMotion.nafasFloor;
    final strength = floor + (1 - floor) * (pulse?.value ?? 1);
    canvas.drawRRect(
      corners.toRRect(Offset.zero & size),
      Paint()..color = color.withValues(alpha: color.a * strength),
    );
  }

  @override
  bool shouldRepaint(_BlockPainter old) =>
      old.color != color || old.corners != corners || old.pulse != pulse;
}

/// Says that a screen is being read: to a screen reader always, and on the
/// screen itself when nothing on it moves.
class _Loading extends StatelessWidget {
  const _Loading({required this.rows, this.says = true});

  final List<Widget> rows;

  /// False where the page says in its own words what is happening.
  final bool says;

  @override
  Widget build(BuildContext context) {
    final words = L10n.of(context).t('kit.loading');
    return Semantics(
      container: true,
      label: says ? words : null,
      excludeSemantics: true,
      child: SkeletonPulse(
        // It stands for a few hundred milliseconds: it does not scroll, and
        // what has no room is cut.
        child: SingleChildScrollView(
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (says && SakinaMotion.reduced(context))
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
              ...rows,
            ],
          ),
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

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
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
      // On a page that is on its way it stands still: the page moves, and
      // nothing on it.
      Stillness.when(_breathe, once: this);
    }
  }

  void _breathe() {
    if (!mounted || SakinaMotion.reduced(context) || _controller.isAnimating) return;
    // reverse: true rather than repeat(): a sawtooth pulse snaps back to dim
    // at the top of each cycle, which is exactly the flashing this is meant
    // to avoid.
    _controller.repeat(reverse: true);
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
  bool updateShouldNotify(_PulseScope oldWidget) =>
      oldWidget.animation != animation;
}

/// How wide the lines are, in parts of the room they have. A fixed pattern and
/// not a random one: a skeleton that changes at every build is a distraction.
const _titleWidths = [.52, .38, .61, .44, .57, .35, .48];
const _lineWidths = [.78, .64, .84, .71, .58, .80, .66];

/// A row to come: a circle and two lines, of the sizes of the row itself.
class _RowSkeleton extends StatelessWidget {
  const _RowSkeleton({
    required this.index,
    required this.height,
    required this.face,
  });

  final int index;
  final double height;
  final double face;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: SakinaLayout.of(context).gutter,
          ),
          child: Row(
            children: [
              Skeleton(width: face, height: face, radius: face / 2),
              const SizedBox(width: SakinaSpace.x12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    for (final (widths, height) in [
                      (_titleWidths, 12.0),
                      (_lineWidths, 10.0),
                    ])
                      FractionallySizedBox(
                        widthFactor: widths[index % widths.length],
                        child: Skeleton(
                          width: double.infinity,
                          height: height,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

/// What the chat list looks like while it is being read.
///
/// Sized to the rows it replaces, so the real list does not shift anything when
/// it lands: a skeleton of another size puts "everything jumped" in the place
/// of "nothing is happening".
class ChatListSkeleton extends StatelessWidget {
  const ChatListSkeleton({super.key, this.rows = 7, this.says = true});

  final int rows;

  /// Whether it says "Loading" itself. False where the page does that.
  final bool says;

  @override
  Widget build(BuildContext context) => _Loading(
        says: says,
        rows: [
          for (var index = 0; index < rows; index++)
            _RowSkeleton(index: index, height: 72, face: 52),
        ],
      );
}

/// What a list of people looks like while it is being read.
class PersonListSkeleton extends StatelessWidget {
  const PersonListSkeleton({super.key, this.rows = 7});

  final int rows;

  @override
  Widget build(BuildContext context) => _Loading(
        rows: [
          for (var index = 0; index < rows; index++)
            _RowSkeleton(index: index, height: 64, face: 48),
        ],
      );
}

/// What a conversation looks like before its history is read off disk.
///
/// Both sides and several widths, because a column of identical grey rectangles
/// does not read as a conversation, and a skeleton is there to say what is
/// coming.
class MessageListSkeleton extends StatelessWidget {
  const MessageListSkeleton({super.key, this.rows = 8});

  final int rows;

  @override
  Widget build(BuildContext context) {
    final shape = SakinaShape.of(context);
    final color = SakinaPalette.of(context).theirs;
    final side = bubbleSide(context);

    return _Loading(
      rows: [
        for (var index = 0; index < rows; index++)
          Padding(
            padding: EdgeInsets.fromLTRB(side, 10, side, 0),
            child: FractionallySizedBox(
              alignment:
                  index % 3 == 2 ? Alignment.centerRight : Alignment.centerLeft,
              widthFactor: _lineWidths[index % _lineWidths.length] - .12,
              child: Skeleton(
                width: double.infinity,
                height: index.isEven ? 58 : 36,
                corners: SakinaBubble.cornersOf(
                  shape,
                  mine: index % 3 == 2,
                  chain: BubbleChain.only,
                ),
                color: color,
              ),
            ),
          ),
      ],
    );
  }
}
