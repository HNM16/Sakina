import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

export 'ui/page_route.dart';

/// Every animation and every vibration in the app, in one place.
///
/// Two reasons this is a module rather than a handful of constants scattered
/// through widgets:
///
///  1. **Guardrail G2.** Motion needs a path that *removes* it, not one that
///     shortens it. Routing everything through [SakinaMotion] means the
///     reduce-motion branch is written once and cannot be forgotten in the
///     thirteenth widget. `tools/motion-check.mjs` fails the build if an
///     animation API is used with a raw `Duration` instead.
///
///  2. **Haptics are the cheapest way to feel expensive and the easiest thing
///     to overdo.** A phone that buzzes on every scroll tick is a phone someone
///     turns the haptics off on, and then the feedback that mattered is gone
///     too. Writing the vocabulary down is what stops it drifting.
///
/// The durations come from `docs/BRAND.md` rule 3: motion settles, never
/// bounces. No curve here overshoots. The default is 180ms because that is fast
/// enough to feel immediate and slow enough to be followed by the eye; only a
/// page and the strip of sections, which cross the whole screen, take longer.
///
/// Everything that crosses the screen keeps one rule of speed: from frame to
/// frame only a place or a strength changes. What moves is built, laid out and
/// painted before it starts, so that a frame fits in the 8.3ms of a 120 Hz
/// screen.
abstract final class SakinaMotion {
  // --------------------------------------------------------------------
  // Durations. Named for what they are *for*, not for how long they are —
  // "quick" survives a change of mind about milliseconds; "ms120" does not.
  // --------------------------------------------------------------------

  /// A state flip: a tick appearing, a badge changing, a colour settling.
  static const quick = Duration(milliseconds: 120);

  /// The default. A sheet, a fade, a list row arriving.
  static const base = Duration(milliseconds: 180);

  /// Something crossing a part of the screen: a bubble leaving the composer.
  static const travel = Duration(milliseconds: 260);

  /// The longest thing we do. A full-screen transition on a slow device.
  static const long = Duration(milliseconds: 320);

  /// How long a notice stays on screen before it leaves on its own.
  ///
  /// Not an animation — a *reading* duration, and the reason it belongs here
  /// rather than at the call site is that it is the one timing a user can
  /// fail. Six seconds is long enough to read a sentence in Tajik, which runs
  /// about a third longer than the English, and to reach the undo next to it.
  /// Written inline it would drift per snackbar until one of them was too
  /// short to act on.
  static const notice = Duration(seconds: 6);

  // Loop periods. A repeating indicator's duration is one cycle, not a
  // transition — but it is still motion, and the check in tools/motion-check.mjs
  // is right to insist it be named here rather than written at the call site.

  /// A skeleton breathing while content loads.
  static const pulse = Duration(milliseconds: 900);

  /// One trip of the highlight across the typing dots.
  static const typing = Duration(milliseconds: 1100);

  // ------------------------------------------------------------------
  // The three primitives. See docs/MOTION.md for why these and not others.
  // ------------------------------------------------------------------

  /// ТОБ — one crossing of the light pass.
  ///
  /// Fires when something becomes *true*, once, and never loops. That is the
  /// whole distinction between this and a loading shimmer, which means the
  /// opposite: a shimmer says "waiting", this says "done".
  static const tob = Duration(milliseconds: 320);

  /// The band's share of the surface it crosses.
  static const double tobBand = 0.28;

  /// НАФАС — the breath, for whatever is being waited on.
  ///
  /// The object in doubt expresses its own state, so there is never a separate
  /// spinner next to the thing you actually care about.
  static const nafas = Duration(milliseconds: 900);
  static const double nafasFloor = 0.55;

  /// ЧАРХ — one step of the turning mark, turn plus hold.
  ///
  /// Eight positions to a revolution. The chorkhona has four-fold symmetry, so
  /// a smooth spin would look almost static; stepping makes it visibly turn and
  /// alternates the silhouette between square and diamond.
  static const charkhStep = Duration(milliseconds: 230);
  static const int charkhPositions = 8;

  /// How much of a step is spent turning rather than held.
  static const double charkhTurnFraction = 110 / 230;

  // ------------------------------------------------------------------
  // PAGE — a page over a page, and a sheet over everything
  // ------------------------------------------------------------------

  /// A page crossing the whole width: opening, and Back by a button.
  static const page = Duration(milliseconds: 320);

  /// A page let go by a finger, for a whole width. What is left of the way
  /// takes its share of this, and never less than [pageLeaveLeast].
  static const pageLeave = Duration(milliseconds: 200);
  static const pageLeaveLeast = Duration(milliseconds: 80);

  /// A page that stays after a finger had it, for a whole width.
  static const pageHome = Duration(milliseconds: 320);
  static const pageHomeLeast = Duration(milliseconds: 120);

  /// How long a page that has just come into view takes no taps, so that the
  /// second tap of a double tap presses nothing on it. Kept under reduce-motion.
  static const tapGuard = Duration(milliseconds: 330);

  /// A sheet coming up, and going down.
  static const sheetUp = Duration(milliseconds: 260);
  static const sheetDown = Duration(milliseconds: 200);
  static const sheetDownLeast = Duration(milliseconds: 80);

  // ------------------------------------------------------------------
  // SECTION — the strip of sections, side by side
  // ------------------------------------------------------------------

  static const strip = Duration(milliseconds: 280);
  static const stripTwo = Duration(milliseconds: 340);
  static const stripThree = Duration(milliseconds: 400);

  /// The time for a move over [sections] of them. The longest way is the
  /// longest time, however many there are.
  static Duration stripFor(int sections) => switch (sections) {
        <= 1 => strip,
        2 => stripTwo,
        _ => stripThree,
      };

  /// The iPhone's bar becoming small while reading on, and full again.
  static const barGlide = Duration(milliseconds: 320);

  /// How long a staggered list takes in total, however many rows it has.
  ///
  /// Bounded on purpose: a per-row delay makes a twelve-row list elegant and a
  /// sixty-row list insufferable. See [staggerFor].
  static const staggerWindow = Duration(milliseconds: 220);

  // --------------------------------------------------------------------
  // Curves
  // --------------------------------------------------------------------

  /// Everything that arrives and stops. Decelerating, no overshoot.
  static const settle = Curves.easeOutCubic;

  /// Something leaving. Slightly faster out than in, so exits do not linger.
  static const leave = Curves.easeInCubic;

  /// Two-way motion that has to feel symmetrical — a drawer, a pane.
  static const both = Curves.easeInOutCubic;

  /// A gesture returning to rest after being released.
  ///
  /// The obvious choice is `easeOutBack`, which overshoots and springs — and
  /// which `docs/BRAND.md` rule 3 rules out by name. So this is the same
  /// deceleration as [settle]; the elasticity comes from the gesture tracking
  /// the finger, not from the curve.
  static const snapBack = Curves.easeOutCubic;

  /// A page over a page. Most of the way is behind it early, and it comes to
  /// rest slowly.
  static const pageCurve = Cubic(.2, .75, .2, 1);

  /// A sheet, up and down.
  static const sheetCurve = Cubic(.215, .61, .355, 1);

  /// The strip of sections, and the iPhone's bar.
  static const stripCurve = Cubic(.32, .08, .12, 1);

  // --------------------------------------------------------------------
  // The reduce-motion gate
  // --------------------------------------------------------------------

  /// True when the platform asks for reduced motion.
  ///
  /// Android says it as "remove animations", which Flutter puts into
  /// `MediaQuery.disableAnimations`. The iPhone's Settings → Accessibility →
  /// Motion → Reduce Motion is a flag of its own, so both are asked. A widget
  /// under [SakinaReduceMotion] is also built again when either changes.
  static bool reduced(BuildContext context) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
      _phoneReduces(WidgetsBinding.instance);

  static bool _phoneReduces(WidgetsBinding binding) {
    final asked = binding.platformDispatcher.accessibilityFeatures;
    return asked.disableAnimations || asked.reduceMotion;
  }

  /// The duration to actually use.
  ///
  /// Returns exactly [Duration.zero] under reduce-motion rather than something
  /// small, because a 40ms animation is still an animation and G2 is explicit
  /// that shortening is not disabling.
  static Duration duration(BuildContext context, [Duration value = base]) =>
      reduced(context) ? Duration.zero : value;

  /// The curve to use. Linear under reduce-motion, where it will never be seen
  /// anyway, but a curve on a zero duration is a needless multiplication.
  static Curve curve(BuildContext context, [Curve value = settle]) =>
      reduced(context) ? Curves.linear : value;

  /// The delay for row [index] of a staggered list.
  ///
  /// The whole sequence finishes within [staggerWindow] no matter how many rows
  /// there are, so a long list does not turn into a slow reveal. Rows past
  /// [visibleCap] get no delay at all — they are below the fold, and animating
  /// something nobody is looking at is work a cheap phone should not do.
  static Duration staggerFor(BuildContext context, int index, {int visibleCap = 12}) {
    if (reduced(context) || index >= visibleCap) return Duration.zero;
    final step = staggerWindow.inMilliseconds / visibleCap;
    return Duration(milliseconds: (step * index).round());
  }
}

/// What the phone is allowed to do with its vibration motor.
///
/// The rule behind the list: **haptics confirm, they do not decorate.** Every
/// entry here fires in response to something the user did, at the moment its
/// result becomes true. Nothing fires on scroll, on arrival of someone else's
/// message, or on anything the user did not cause — a buzz for an incoming
/// message is what notifications are for, and doubling it is how an app becomes
/// the one that will not stop vibrating.
///
/// All of it is suppressed under reduce-motion. That is a slight
/// over-reach — the setting is about motion, not vibration — but the two
/// settings travel together for the people who need either, and a user who
/// asked for less stimulation did not mean "except in your hands".
abstract final class SakinaHaptics {
  static bool _allowed(BuildContext context) => !SakinaMotion.reduced(context);

  /// A message left the phone. The most-repeated interaction in the product,
  /// so it gets the lightest possible tick — anything heavier becomes fatigue
  /// by the fiftieth message of the evening.
  static void sent(BuildContext context) {
    if (_allowed(context)) HapticFeedback.lightImpact();
  }

  /// A gesture crossed the point where releasing it will do something.
  ///
  /// This is the highest-value haptic in the app: it lets someone swipe to
  /// reply without watching the screen, because the phone tells their thumb
  /// when to let go. `selectionClick` is the quietest option and the right one.
  static void threshold(BuildContext context) {
    if (_allowed(context)) HapticFeedback.selectionClick();
  }

  /// A long press opened something. Matches the platform convention that a
  /// long press is confirmed by feel rather than by waiting.
  static void pressed(BuildContext context) {
    if (_allowed(context)) HapticFeedback.mediumImpact();
  }

  /// Something the user tried did not work. Heavier, because it is rare and it
  /// needs to be distinguishable from [sent] without looking.
  static void failed(BuildContext context) {
    if (_allowed(context)) HapticFeedback.heavyImpact();
  }
}

/// Makes `MediaQuery.disableAnimations` true for everything below it when the
/// phone asks for less movement in either of its two ways.
class SakinaReduceMotion extends StatefulWidget {
  const SakinaReduceMotion({super.key, required this.child});

  final Widget child;

  @override
  State<SakinaReduceMotion> createState() => _SakinaReduceMotionState();
}

class _SakinaReduceMotionState extends State<SakinaReduceMotion>
    with WidgetsBindingObserver {
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _asked = SakinaMotion._phoneReduces(WidgetsBinding.instance);
  }

  @override
  void didChangeAccessibilityFeatures() {
    final asked = SakinaMotion._phoneReduces(WidgetsBinding.instance);
    if (asked != _asked) setState(() => _asked = asked);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Always the same widget, so that a change of the setting does not build
    // the app from nothing.
    return MediaQuery(
      data: media.copyWith(disableAnimations: media.disableAnimations || _asked),
      child: widget.child,
    );
  }
}

/// The way from where something is to where it goes, in a time and on a curve
/// from [SakinaMotion].
///
/// A controller driven by this holds the place itself, with the curve already
/// in it. So a finger, a Back or a second tap can take it over at any moment
/// from exactly where it is seen to be.
class SakinaRun extends Simulation {
  SakinaRun({
    required this.from,
    required this.to,
    required Duration time,
    required this.curve,
  }) : _seconds = time.inMicroseconds / Duration.microsecondsPerSecond;

  final double from;
  final double to;
  final Curve curve;
  final double _seconds;

  /// The share of [whole] that belongs to the [part] of the way still to go.
  static Duration share(Duration whole, double part, {Duration least = Duration.zero}) {
    final time = whole * part.clamp(0.0, 1.0);
    return time < least ? least : time;
  }

  /// A microsecond, so that adding up frames does not cost another frame.
  static const _hair = 1e-6;

  bool _over(double time) => time >= _seconds - _hair;

  double _at(double time) => _over(time)
      ? to
      : from + (to - from) * curve.transform((time / _seconds).clamp(0.0, 1.0));

  @override
  double x(double time) => _at(time);

  @override
  double dx(double time) {
    const step = 1e-3;
    return (_at(time + step) - _at(time)) / step;
  }

  @override
  bool isDone(double time) => _over(time);
}

/// A [SakinaRun] of something that is not on the screen yet.
///
/// Its first frame builds and lays it out, its second paints it. Both are done
/// before it moves: the clock starts with the second frame, so that the time
/// they took is not taken from the way.
class SakinaArrival extends SakinaRun {
  SakinaArrival({
    required super.from,
    required super.to,
    required super.time,
    required super.curve,
  });

  /// Once when the run is started, then once for each frame.
  static const _asksBefore = 2;
  int _asked = 0;
  double? _since;

  @override
  double x(double time) {
    if (_since == null && _asked++ >= _asksBefore) _since = time;
    final since = _since;
    return since == null ? from : _at(time - since);
  }

  @override
  double dx(double time) {
    final since = _since;
    return since == null ? 0 : super.dx(time - since);
  }

  @override
  bool isDone(double time) {
    final since = _since;
    return since != null && _over(time - since);
  }
}

/// Fades and slides a child in once, on first build.
///
/// Used for staggered list entry. Deliberately a one-shot: it animates when the
/// widget is created and never again, so a list that rebuilds because a message
/// arrived does not re-run the whole entrance.
///
/// Whether it moves at all is decided when it first appears and then kept:
/// taking the wrapper away later would rebuild what is inside, and lose a
/// gesture in progress or the light on its way across a bubble.
class EntranceFade extends StatefulWidget {
  const EntranceFade({
    super.key,
    required this.child,
    this.enters = true,
    this.delay = Duration.zero,
    this.offset = 0.06,
    this.scaleFrom = 1.0,
    this.duration = SakinaMotion.base,
  });

  final Widget child;

  /// False for what does not arrive but is only scrolled to: it is there.
  final bool enters;

  final Duration delay;

  /// How far it travels, as a fraction of its own height.
  final double offset;

  /// Starting scale. 1.0 means no scaling — the usual case for a list row.
  ///
  /// A2 uses a value slightly under 1 so a sent message grows as it rises,
  /// which is what makes it read as lifting out of the composer rather than
  /// sliding in from off-screen.
  final double scaleFrom;

  final Duration duration;

  @override
  State<EntranceFade> createState() => _EntranceFadeState();
}

class _EntranceFadeState extends State<EntranceFade> with SingleTickerProviderStateMixin {
  /// Null when it does not move.
  AnimationController? _controller;

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    // Read reduce-motion here rather than in initState: MediaQuery is not
    // available until dependencies resolve, and asking too early throws.
    if (!widget.enters || SakinaMotion.reduced(context)) return;
    final controller = AnimationController(vsync: this, duration: widget.duration);
    _controller = controller;
    if (widget.delay == Duration.zero) {
      controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return widget.child;
    final curved = CurvedAnimation(parent: controller, curve: SakinaMotion.settle);
    Widget child = SlideTransition(
      position: Tween(begin: Offset(0, widget.offset), end: Offset.zero).animate(curved),
      child: widget.child,
    );
    if (widget.scaleFrom != 1.0) {
      child = ScaleTransition(
        scale: Tween(begin: widget.scaleFrom, end: 1.0).animate(curved),
        child: child,
      );
    }
    return FadeTransition(opacity: curved, child: child);
  }
}
