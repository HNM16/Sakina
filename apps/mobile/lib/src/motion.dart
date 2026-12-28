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

  /// A message that was pulled to be answered comes home.
  static const swipeHome = Duration(milliseconds: 150);

  /// Something crossing a part of the screen: a bubble leaving the composer.
  static const travel = Duration(milliseconds: 260);

  /// The longest thing we do. A full-screen transition on a slow device.
  static const long = Duration(milliseconds: 320);

  /// A message that was just sent, rising from the field to its place. Longer
  /// than [base], because it carries words the eye goes on reading, and shorter
  /// than [travel], because fifty of them go up in an evening.
  static const rise = Duration(milliseconds: 200);

  /// How long a notice stays on screen before it leaves on its own.
  ///
  /// Not an animation — a *reading* duration, and the reason it belongs here
  /// rather than at the call site is that it is the one timing a user can
  /// fail. Six seconds is long enough to read a sentence in Tajik, which runs
  /// about a third longer than the English, and to reach the undo next to it.
  /// Written inline it would drift per snackbar until one of them was too
  /// short to act on.
  static const notice = Duration(seconds: 6);

  /// A notice coming up from under the edge. It goes in [quick].
  static const snackIn = Duration(milliseconds: 180);

  /// How long something thrown away can still be brought back.
  ///
  /// Longer than [notice]: whoever loses a recording has first to understand
  /// that it is gone, and only then looks for the way back.
  static const bringBack = Duration(seconds: 10);

  /// How long the message that was looked for keeps its tone. The page has just
  /// come and the eye still looks for the place, so a passing tone would be over
  /// before it is seen.
  static const found = Duration(milliseconds: 900);

  /// What is under a finger taking its pressed shape on Android: the corners
  /// draw in while the tone is already there.
  static const heldAt = Duration(milliseconds: 120);

  // Waits. Nothing moves in them, and they are named here because they are felt
  // like a movement is: too short and a word flickers, too long and the app
  // seems not to have heard.

  /// A clock that counts: the length of a recording, the seconds until a code
  /// can be asked for again.
  static const onceASecond = Duration(seconds: 1);

  /// How long after the last letter the server is asked whether a name is free.
  static const ask = Duration(milliseconds: 600);

  /// How long after the last letter a draft is written down on the phone.
  static const typedPause = Duration(milliseconds: 500);

  // Loop periods. A repeating indicator's duration is one cycle, not a
  // transition — but it is still motion, and the check in tools/motion-check.mjs
  // is right to insist it be named here rather than written at the call site.

  /// A skeleton breathing while content loads.
  static const pulse = Duration(milliseconds: 900);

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

  /// Words that wait never get so faint that they cannot be read.
  static const double nafasWords = 0.74;

  /// ЧАРХ — the mark's black and white change places, and change back. Half of
  /// it is one change: black runs down, white comes after it, and then the mark
  /// stands.
  static const charkhRound = Duration(milliseconds: 3000);

  /// How much of a change is spent pouring rather than standing.
  static const double charkhPour = 950 / 1500;

  /// The same for the ring that stands in where the mark has no room: eight
  /// steps to a revolution, each a turn and a hold.
  static const charkhStep = Duration(milliseconds: 230);
  static const int charkhPositions = 8;
  static const double charkhTurnFraction = 110 / 230;

  // ------------------------------------------------------------------
  // The opening — the mark while the app is being got ready
  // ------------------------------------------------------------------

  /// The longest the mark moves. After it the page comes, ready or not.
  static const openingLimit = Duration(milliseconds: 3000);

  /// When the app is not ready by then, it says so.
  static const openingPatience = Duration(seconds: 10);

  /// The halves come to rest, wherever they were.
  static const openingGather = Duration(milliseconds: 110);

  /// They go apart, one up and one down, and the page is between them.
  static const openingParts = Duration(milliseconds: 290);
  static const openingCurve = Cubic(.6, 0, .4, 1);

  /// The first time: the halves fly to the mark's place on the first page, one
  /// a little after the other, and the page comes up round them.
  static const openingFlight = Duration(milliseconds: 560);
  static const openingAfter = Duration(milliseconds: 110);
  static const flightCurve = Cubic(.5, 0, .14, 1);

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

  /// A switch or a mark going from one state to the other. The knob on an
  /// iPhone is the longer way.
  static const knob = Duration(milliseconds: 260);
  static const flip = Duration(milliseconds: 180);

  /// A menu growing out of what was pressed, with that lifted over the dark, and
  /// both going back. In takes longer than out: on the way in there is something
  /// to find, on the way out the hand is already elsewhere.
  static const menuIn = Duration(milliseconds: 260);
  static const menuOut = Duration(milliseconds: 180);

  /// A picture growing from its place in the chat to the whole screen, and back
  /// into it. The way of a menu, because it is one: from a thing to more of it.
  static const viewer = Duration(milliseconds: 260);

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
