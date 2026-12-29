// MOTION: ТОБ — the light pass, once, when something becomes true.
// MOTION: НАФАС — the breath, while something is in doubt.
// MOTION: ЧАРХ — black and white change places, while something is working.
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
/// Every other messenger expresses change by moving something. We light it —
/// which is both the more distinctive choice and the quieter one, and quiet is
/// the brand. Only the mark itself moves, and only while something works.
///
///   ТОБ    a single band of light crossing once, when something becomes true
///   НАФАС  the thing being waited on breathes
///   ЧАРХ   the mark's black and white change places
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
    // it — a band at 45°.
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
// ЧАРХ — black and white change places
// ---------------------------------------------------------------------------

/// The mark at work: its black runs down, white comes after it, and once they
/// have changed places the mark stands for a moment before it goes back.
///
/// It is a mark at each stop, never a shape on the way to one, which is what
/// makes it read as deliberate rather than anxious.
///
/// Used only where there is no object to breathe — app-level loading, or a
/// refresh already in flight. Where there *is* one, use [Breathing].
///
/// Under [smallest] a plain ring turns in its place.
class PouringMark extends StatefulWidget {
  const PouringMark({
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

  /// How often the two have changed places at [value], 0 to 1, of a round:
  /// they pour for [SakinaMotion.charkhPour] of each change and stand for the
  /// rest of it. For [SakinaMark.poured].
  static double pouredAt(double value) {
    final changes = value * 2;
    final before = changes.floorToDouble();
    final within = (changes - before) / SakinaMotion.charkhPour;
    return before + (within < 1 ? SakinaMotion.both.transform(within) : 1);
  }

  static const Animatable<double> _pouring = _At(pouredAt);

  /// [SakinaMark.poured] for a controller that runs a round again and again.
  static Animation<double> pouring(Animation<double> round) => round.drive(_pouring);

  /// Where the ring stands at [value], 0 to 1, of a whole turn: turn, then
  /// hold.
  static double angleAt(double value) {
    final scaled = value * SakinaMotion.charkhPositions;
    final index = scaled.floor();
    final within = (scaled - index) / SakinaMotion.charkhTurnFraction;
    return (index + (within < 1 ? SakinaMotion.both.transform(within) : 1.0)) *
        (math.pi / 4);
  }

  @override
  State<PouringMark> createState() => _PouringMarkState();
}

class _At extends Animatable<double> {
  const _At(this.at);

  final double Function(double value) at;

  @override
  double transform(double t) => at(t);
}

class _PouringMarkState extends State<PouringMark> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  late final Animation<double> _poured = PouringMark.pouring(_controller);

  bool get _small => widget.size < PouringMark.smallest;

  @override
  void didUpdateWidget(PouringMark old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    final works = widget.working && !SakinaMotion.reduced(context);
    if (works && !_controller.isAnimating) {
      _controller.repeat(
        period: _small
            ? SakinaMotion.charkhStep * SakinaMotion.charkhPositions
            : SakinaMotion.charkhRound,
      );
    } else if (!works && _controller.isAnimating) {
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
    final moves = !SakinaMotion.reduced(context);
    if (_small && moves) {
      // Built and painted once, and turned.
      return Moved.turned(
        on: _controller,
        by: () => PouringMark.angleAt(_controller.value),
        child: _Ring(size: widget.size, color: widget.color),
      );
    }
    final mark = _small
        ? _Ring(size: widget.size, color: widget.color)
        : RepaintBoundary(
            child: SakinaMark(size: widget.size, poured: moves ? _poured : null),
          );
    if (moves || !widget.working) return mark;

    final words = Text(
      widget.label ?? L10n.of(context).t('kit.loading'),
      textAlign: TextAlign.center,
      style: SakinaType.sub.copyWith(color: SakinaPalette.of(context).ink2),
    );
    if (_small) return words;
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
