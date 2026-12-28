// MOTION: ТОБ — the light pass, once, when something becomes true.
// MOTION: НАФАС — the breath, while something is in doubt.
// MOTION: ЧАРХ — the turn, while something is working.
//
// The three primitives themselves. docs/MOTION.md is the argument for why
// these and not others; this file is what they are.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../motion.dart';
import '../theme.dart';
import 'moving.dart';

/// The widget layer of Sakina's motion language. `motion.dart` holds the
/// numbers; this holds the three things they animate.
///
/// All three come from one fact about our own mark: a chorkhona is not a shape,
/// it is *an opening that lets light into a house*. Every other messenger
/// expresses change by moving something. We light it — which is both the more
/// distinctive choice and the quieter one, and quiet is the brand.
///
///   ТОБ    a single band of light crossing once, when something becomes true
///   НАФАС  the thing being waited on breathes
///   ЧАРХ   the mark turns 45° at a time and holds
///
/// See `docs/MOTION.md`.

// ---------------------------------------------------------------------------
// ТОБ — the light pass
// ---------------------------------------------------------------------------

/// What a light passes over, which decides the tone it can be seen in.
enum LightGround {
  /// A message of one's own.
  mine,

  /// Anything on the ground of a page.
  page,
}

/// A single band of light crossing [child] at 45°, once.
///
/// It says one thing: the server has it. So it runs when [passed] turns from
/// false to true and at no other moment — not when something fails, not while
/// waiting, and not for what was already there when it was first shown.
///
/// **This is not a shimmer, and the difference is the entire point.** A shimmer
/// loops while you wait, which the design-tells catalogue rightly calls a
/// cliché when used as decoration. If this ever loops, it stops meaning
/// "arrived" and we have built the tell we were avoiding.
class LightPass extends StatefulWidget {
  const LightPass({
    super.key,
    required this.child,
    required this.passed,
    this.borderRadius = 16,
    this.enabled = true,
    this.ground = LightGround.mine,
  });

  final Widget child;

  /// True once the server has it.
  final bool passed;

  /// Matches the surface being crossed, so light does not spill past a corner.
  final double borderRadius;

  final bool enabled;

  final LightGround ground;

  @override
  State<LightPass> createState() => _LightPassState();
}

class _LightPassState extends State<LightPass> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SakinaMotion.tob,
  );

  @override
  void didUpdateWidget(LightPass old) {
    super.didUpdateWidget(old);
    if (old.passed || !widget.passed) return;
    if (!widget.enabled) return;
    // Nothing at all under reduce-motion. The information was never in the
    // motion — the tick that lands alongside it carries the meaning — so
    // removing it costs the user nothing.
    if (SakinaMotion.reduced(context)) return;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    // On a message of one's own the accent is the ground itself.
    final light = switch (widget.ground) {
      LightGround.mine => palette.mineInk.withValues(alpha: .40),
      LightGround.page => palette.accent.withValues(alpha: .62),
    };

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            // The light is painted anew and nothing is built for it. At rest,
            // which is almost always, nothing is painted either.
            child: CustomPaint(
              painter: _LightPassPainter(
                way: _controller,
                colour: light,
                corner: widget.borderRadius,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LightPassPainter extends CustomPainter {
  _LightPassPainter({required this.way, required this.colour, required this.corner})
      : super(repaint: way);

  final Animation<double> way;
  final double corner;

  /// Whether there is anything of it to be seen.
  bool get isLit => way.value > 0 && way.value < 1;

  /// The band where it is strongest.
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    if (!isLit) return;
    final progress = way.value;
    // Eased here rather than by the controller, so the envelope below stays on
    // a linear clock and the fade in and out are symmetrical.
    final t = SakinaMotion.settle.transform(progress);

    // Travel is the sum of the sides: the band enters at one corner and leaves
    // at the opposite one, which is what makes the direction read as 45°
    // regardless of how wide or tall the surface is.
    final travel = size.width + size.height;
    final band = travel * SakinaMotion.tobBand;
    final centre = -band + t * (travel + band * 2);

    // The gradient axis runs along the diagonal, so the lit stripe lies across
    // it — a band at 45°, the chorkhona's own angle.
    final from = Offset(centre - band / 2, centre - band / 2);
    final to = Offset(centre + band / 2, centre + band / 2);

    // Fades in over the first fifth and out over the last, so the band never
    // appears or vanishes mid-surface.
    final envelope = progress < 0.18
        ? progress / 0.18
        : progress > 0.82
            ? (1 - progress) / 0.18
            : 1.0;

    final lit = colour.withValues(alpha: colour.a * envelope.clamp(0.0, 1.0));
    final clear = colour.withValues(alpha: 0);

    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(corner)),
      Paint()
        ..shader = ui.Gradient.linear(
          from,
          to,
          [clear, lit, clear],
          [0.0, 0.5, 1.0],
        ),
    );
  }

  @override
  bool shouldRepaint(_LightPassPainter old) =>
      old.way != way || old.colour != colour || old.corner != corner;
}

// ---------------------------------------------------------------------------
// НАФАС — the breath
// ---------------------------------------------------------------------------

/// Breathes [child] while [waiting].
///
/// A spinner is an object that is *not* the thing you care about, placed next
/// to the thing you care about, moving. Breathing lets the object in doubt say
/// so itself — one fewer element on screen, and nothing competing with the
/// conversation for attention.
///
/// Under reduce-motion it holds a single dimmed opacity, so "waiting" stays
/// legible with nothing moving. Reduced motion is not reduced information.
class Breathing extends StatefulWidget {
  const Breathing({
    super.key,
    required this.child,
    required this.waiting,
    this.words = false,
  });

  final Widget child;
  final bool waiting;

  /// The [child] is words, which stay strong enough to be read.
  final bool words;

  @override
  State<Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<Breathing> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SakinaMotion.nafas,
  );

  @override
  void didUpdateWidget(Breathing old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    final shouldBreathe = widget.waiting && !SakinaMotion.reduced(context);
    if (shouldBreathe && !_controller.isAnimating) {
      // Alternating rather than looping: a sawtooth snaps back to dim at the
      // top of every cycle, and that snap is exactly the flashing this avoids.
      _controller.repeat(reverse: true);
    } else if (!shouldBreathe && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.waiting) return widget.child;
    final floor = widget.words ? SakinaMotion.nafasWords : SakinaMotion.nafasFloor;
    if (SakinaMotion.reduced(context)) {
      return Opacity(opacity: math.min(1, floor + 0.17), child: widget.child);
    }
    return FadeTransition(
      opacity: _controller.drive(
        Tween(begin: floor, end: 1.0)
            .chain(CurveTween(curve: SakinaMotion.both)),
      ),
      child: widget.child,
    );
  }
}

// ---------------------------------------------------------------------------
// ЧАРХ — the turn
// ---------------------------------------------------------------------------

/// The chorkhona turning 45° at a time.
///
/// Every loading indicator in the world spins smoothly. Ours steps, because the
/// mark is squares set at 45° to each other and 45° is the smallest rotation
/// that returns the shape to a face. It reads as deliberate rather than
/// anxious — the difference between a spinner and a clock.
///
/// The symmetry is also why stepping is not merely a stylistic choice: the mark
/// has four-fold symmetry, so a smooth spin would look almost static. Stepping
/// makes it visibly turn, and the silhouette alternates square and diamond.
///
/// Used only where there is no object to breathe — app-level loading, or a
/// refresh already in flight. Where there *is* one, use [Breathing].
///
/// The mark cannot be read under [smallest]. Where there is less room than
/// that, a plain ring turns in its place.
class TurningMark extends StatefulWidget {
  const TurningMark({
    super.key,
    this.size = 40,
    this.working = true,
    this.label,
    this.color,
  });

  final double size;
  final bool working;

  /// On the screen as words when the phone asks for reduced motion, "Loading"
  /// if nothing else is said.
  ///
  /// A loading indicator that neither moves nor says anything is not an
  /// indicator, so the state has to be carried by words when it cannot be
  /// carried by movement.
  final String? label;

  /// Of the ring, where it does not stand on the page: on a button of the
  /// accent the quiet ink could not be seen.
  final Color? color;

  static const double smallest = 32;

  /// Where the mark stands at [value], 0 to 1, of a whole turn: turn, then
  /// hold. The eased portion is [SakinaMotion.charkhTurnFraction] of each step;
  /// the rest of the step it stands still, which is what makes it read as
  /// stepping rather than as a jerky spin.
  static double angleAt(double value) {
    final scaled = value * SakinaMotion.charkhPositions;
    final index = scaled.floor();
    final within = scaled - index;
    final turn = within < SakinaMotion.charkhTurnFraction
        ? SakinaMotion.both.transform(within / SakinaMotion.charkhTurnFraction)
        : 1.0;
    return (index + turn) * (math.pi / 4);
  }

  @override
  State<TurningMark> createState() => _TurningMarkState();
}

class _TurningMarkState extends State<TurningMark> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: SakinaMotion.charkhStep * SakinaMotion.charkhPositions,
  );

  @override
  void didUpdateWidget(TurningMark old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    final shouldTurn = widget.working && !SakinaMotion.reduced(context);
    if (shouldTurn && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldTurn && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final small = widget.size < TurningMark.smallest;
    final mark = small
        ? _Ring(size: widget.size, color: widget.color)
        : ChorkhonaMark(size: widget.size);

    if (!SakinaMotion.reduced(context)) {
      // Built and painted once, and turned.
      return Moved.turned(
        on: _controller,
        by: () => TurningMark.angleAt(_controller.value),
        child: mark,
      );
    }
    if (!widget.working) return mark;

    final words = Text(
      widget.label ?? L10n.of(context).t('kit.loading'),
      textAlign: TextAlign.center,
      style: SakinaType.sub.copyWith(color: SakinaPalette.of(context).ink2),
    );
    if (small) return words;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [mark, const SizedBox(height: SakinaSpace.x16), words],
    );
  }
}

/// A ring with a gap, for where the mark is too small to be read.
class _Ring extends StatelessWidget {
  const _Ring({required this.size, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _RingPainter(color ?? SakinaPalette.of(context).ink2),
      );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.color);

  final Color color;

  static const double _width = 2;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawArc(
        (Offset.zero & size).deflate(_width / 2),
        0,
        math.pi * 1.5,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _width
          ..strokeCap = StrokeCap.round
          ..color = color,
      );

  @override
  bool shouldRepaint(_RingPainter old) => old.color != color;
}
