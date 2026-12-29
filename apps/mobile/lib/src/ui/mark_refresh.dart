// MOTION: GESTURE — the mark fills with ink under the finger.
// MOTION: ЧАРХ — its black and white change places while a refresh is in flight.
import 'package:flutter/cupertino.dart';

import '../l10n.dart';
import '../motion.dart';
import '../theme.dart';
import 'motion_primitives.dart';

/// Pull down and the mark fills with ink. Full, it can be let go, and pours for
/// as long as the list is read again.
///
/// A brand moment placed where people already pull, which is the cheapest kind
/// there is — no new gesture to teach, no new affordance on screen.
///
/// **On the choice of [CupertinoSliverRefreshControl] on every platform.**
/// Material's `RefreshIndicator` is not extensible — it draws its own circle
/// and exposes no pull fraction, so there is nowhere to put a custom painter.
/// The Cupertino control is the only Flutter API that hands the builder the
/// pull extent, and it is not iOS-specific in behaviour, only in origin. The
/// cost is that the list follows the finger instead of a circle floating over
/// it, which is a real deviation from Android convention — accepted here
/// because `docs/UX.md` reserves convention for *navigation and layout*, and
/// this is neither.
class MarkRefresh extends StatelessWidget {
  const MarkRefresh({super.key, required this.onRefresh});

  final Future<void> Function() onRefresh;

  /// How far to pull before releasing does something.
  static const double triggerDistance = 96;

  /// How much room the indicator occupies while it is working.
  static const double indicatorExtent = 68;

  @override
  Widget build(BuildContext context) {
    return CupertinoSliverRefreshControl(
      onRefresh: onRefresh,
      refreshTriggerPullDistance: triggerDistance,
      refreshIndicatorExtent: indicatorExtent,
      builder: (context, mode, pulledExtent, triggerPull, indicatorSize) {
        // Progress is what the user has actually pulled, before release. Once
        // the refresh is running the mark is full and pours instead.
        final progress = (pulledExtent / triggerPull).clamp(0.0, 1.0);
        final working = mode == RefreshIndicatorMode.refresh ||
            mode == RefreshIndicatorMode.armed;

        return Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _FillingMark(
              // It goes away full, and does not run empty on the way.
              progress: working || mode == RefreshIndicatorMode.done ? 1 : progress,
              working: mode == RefreshIndicatorMode.refresh,
              // Fades out as the list settles back, so a cancelled pull does
              // not leave the mark hanging at full strength.
              opacity: mode == RefreshIndicatorMode.done ? 0 : 1,
            ),
          ),
        );
      },
    );
  }
}

class _FillingMark extends StatefulWidget {
  const _FillingMark({
    required this.progress,
    required this.working,
    required this.opacity,
  });

  final double progress;
  final bool working;
  final double opacity;

  @override
  State<_FillingMark> createState() => _FillingMarkState();
}

class _FillingMarkState extends State<_FillingMark> with SingleTickerProviderStateMixin {
  late final AnimationController _round = AnimationController(
    vsync: this,
    duration: SakinaMotion.charkhRound,
  );
  late final Animation<double> _poured = PouringMark.pouring(_round);

  @override
  void didUpdateWidget(_FillingMark old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    // Under reduce-motion the mark still fills as you pull — that is direct
    // response to a finger, not decoration — but it never pours on its own.
    final works = widget.working && !SakinaMotion.reduced(context);
    if (works && !_round.isAnimating) {
      _round
        ..value = 0
        ..repeat();
    } else if (!works) {
      // Where it is, as long as it is seen: it is on its way out.
      _round.stop();
      if (widget.progress < 1) _round.value = 0;
    }
  }

  @override
  void dispose() {
    _round.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);

    Widget mark = RepaintBoundary(
      child: SakinaMark(size: 34, filled: widget.progress, poured: _poured),
    );
    // A mark that stands still says nothing, so the words do. Beside it: the
    // list leaves a fixed height, and words grow.
    if (widget.working && SakinaMotion.reduced(context)) {
      mark = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          const SizedBox(width: SakinaSpace.x12),
          Flexible(
            child: Text(
              L10n.of(context).t('kit.loading'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SakinaType.sub.copyWith(color: palette.ink2),
            ),
          ),
        ],
      );
    }

    return AnimatedOpacity(
      opacity: widget.opacity,
      duration: SakinaMotion.duration(context, SakinaMotion.quick),
      child: mark,
    );
  }
}
