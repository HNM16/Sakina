// MOTION: ENTRANCE — the way back to the newest message comes in its place and
// goes from it.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../motion.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../glass.dart';
import '../../../icons.dart';
import '../../../indicators.dart';

/// Takes the reader back to the newest message, and says how many wait there.
/// It is there while they are [away] from it.
class ToNewest extends StatefulWidget {
  const ToNewest({
    super.key,
    required this.away,
    required this.unread,
    required this.onPressed,
  });

  final ValueListenable<bool> away;
  final int unread;
  final VoidCallback onPressed;

  static double sideOf(BuildContext context) =>
      isApple(context) ? _apple : SakinaLayout.tapTarget;

  static const double _apple = 44;

  @override
  State<ToNewest> createState() => _ToNewestState();
}

class _ToNewestState extends State<ToNewest>
    with SingleTickerProviderStateMixin {
  late final AnimationController _here;

  /// Whether the page has been drawn with it. A chat that opens further up
  /// opens with the way back already there: that is no news to move for.
  bool _drawn = false;

  @override
  void initState() {
    super.initState();
    _drawnAfter(frames: 3);
    _here = AnimationController(
      vsync: this,
      duration: SakinaMotion.base,
      value: widget.away.value ? 1 : 0,
    );
    widget.away.addListener(_follow);
  }

  @override
  void didUpdateWidget(ToNewest oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.away == widget.away) return;
    oldWidget.away.removeListener(_follow);
    widget.away.addListener(_follow);
    _follow();
  }

  @override
  void dispose() {
    widget.away.removeListener(_follow);
    _here.dispose();
    super.dispose();
  }

  /// A list knows where it stands a frame or two after it is there.
  void _drawnAfter({required int frames}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (frames > 1) {
          _drawnAfter(frames: frames - 1);
        } else {
          _drawn = true;
        }
      });

  void _follow() {
    final to = widget.away.value ? 1.0 : 0.0;
    if (!_drawn || SakinaMotion.reduced(context)) {
      _here.value = to;
    } else {
      _here.animateTo(to, duration: SakinaMotion.base, curve: SakinaMotion.settle);
    }
  }

  static const double _least = .8;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _here,
        // Not there at all while it is not wanted: to a finger and to a screen
        // reader as well.
        builder: (context, child) => _here.value == 0
            ? const SizedBox.shrink()
            : Transform.scale(
                scale: _least + (1 - _least) * _here.value,
                child: child,
              ),
        child: _Button(unread: widget.unread, onPressed: widget.onPressed),
      );
}

class _Button extends StatelessWidget {
  const _Button({required this.unread, required this.onPressed});

  final int unread;
  final VoidCallback onPressed;

  static const double _ring = 2;
  static const double _badgeUp = 10;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final shape = SakinaShape.of(context);
    final apple = isApple(context);
    final side = ToNewest.sideOf(context);
    final label = unread > 0
        ? l10n.t('conversations.to_newest_n', {'n': unread})
        : l10n.t('conversations.to_newest');
    final icon = SizedBox.square(
      dimension: side,
      child: Icon(SakinaIcons.down, size: 24, color: palette.ink),
    );

    final Widget button;
    if (apple) {
      final round = BorderRadius.circular(side / 2);
      button = SakinaGlass(
        borderRadius: round,
        child: SakinaPress(
          onTap: onPressed,
          label: label,
          corner: side / 2,
          tone: palette.ink.withValues(alpha: .10),
          grow: 1.06,
          child: icon,
        ),
      );
    } else {
      button = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(shape.control + _ring),
          border: Border.all(
            color: palette.chat,
            width: _ring,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
        ),
        child: SakinaPress(
          onTap: onPressed,
          label: label,
          ground: palette.pressed,
          tone: palette.btnPressed,
          corner: shape.control,
          held: shape.held,
          child: icon,
        ),
      );
    }
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        button,
        if (unread > 0)
          Positioned(
            top: -_badgeUp,
            child: ExcludeSemantics(
              child: IgnorePointer(child: UnreadBadge(count: unread)),
            ),
          ),
      ],
    );
  }
}
