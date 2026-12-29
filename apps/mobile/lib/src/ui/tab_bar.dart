// MOTION: SECTION — what is under the current tab travels with the strip.
// MOTION: GESTURE — the iPhone's bar makes room while a list is read on.
import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../text_size.dart';
import '../theme.dart';
import 'glass.dart';
import 'indicators.dart';

/// One tab of [SakinaTabBar].
@immutable
class SakinaTab {
  const SakinaTab({
    required this.id,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.waiting = 0,
  });

  final String id;
  final IconData icon;
  final IconData selectedIcon;

  /// In the person's language.
  final String label;

  /// How many chats are waiting to be read.
  final int waiting;
}

/// The bar with the sections of the app, in the two looks of the design.
///
/// On Android it stands on the bottom of the screen and the section stands on
/// it. On iPhone it floats over the section, which runs under it, and becomes
/// one small button while a list is read on.
///
/// What marks the current tab is drawn where [position] says, 0 for the first
/// tab and 1 for the second, so it moves with the strip and not after it.
class SakinaTabBar extends StatelessWidget {
  const SakinaTabBar({
    super.key,
    required this.tabs,
    required this.current,
    required this.position,
    required this.onTap,
    required this.small,
    required this.onOpen,
  });

  final List<SakinaTab> tabs;
  final int current;
  final Animation<double> position;
  final ValueChanged<int> onTap;

  /// Whether the iPhone's bar makes room.
  final ValueListenable<bool> small;

  /// Asks for the whole bar back.
  final VoidCallback onOpen;

  /// The height of the bar itself, without what lies under it.
  static double heightOf(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final turned = size.width > size.height;
    if (isApple(context)) {
      return turned && size.height < SakinaLayout.shortHeight ? 48 : 60;
    }
    final low = turned && size.height <= SakinaLayout.shortHeight;
    return size.width <= SakinaLayout.tightWidth || low ? 60 : 64;
  }

  /// How far the iPhone's bar floats over the bottom edge.
  static double _lift(BuildContext context) =>
      math.max(12, MediaQuery.viewPaddingOf(context).bottom - 10);

  /// How much of a section the bar covers. On Android the section ends where
  /// the bar begins.
  static double covers(BuildContext context) =>
      isApple(context) ? heightOf(context) + _lift(context) : 0;

  @override
  Widget build(BuildContext context) {
    // Not `textScaler:` on each word: a number beside the icon grows as they do.
    final words = MediaQuery.withClampedTextScaling(
      maxScaleFactor: SakinaTextSize.tabCap,
      child: Builder(
        builder: (context) =>
            isApple(context) ? _Capsule(bar: this) : _Standing(bar: this),
      ),
    );
    return RepaintBoundary(
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        role: SemanticsRole.tabBar,
        child: words,
      ),
    );
  }
}

/// One tab: the target, what it says, and its icon, number and word.
class _Tab extends StatefulWidget {
  const _Tab({
    super.key,
    required this.tab,
    required this.current,
    required this.onTap,
    required this.builder,
    this.onFocus,
  });

  final SakinaTab tab;
  final bool current;
  final VoidCallback onTap;
  final ValueChanged<bool>? onFocus;
  final Widget Function(BuildContext context, bool held) builder;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool _held = false;

  @override
  Widget build(BuildContext context) {
    final tab = widget.tab;
    final clear = SakinaPalette.of(context).bar.withValues(alpha: 0);

    return Semantics(
      container: true,
      role: SemanticsRole.tab,
      selected: widget.current,
      label: tab.waiting == 0
          ? tab.label
          : '${tab.label}. '
              '${L10n.of(context).t('kit.unread_chats', {'n': tab.waiting})}',
      // The Material gives the ring of a keyboard its place, and nothing else.
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onFocusChange: widget.onFocus,
          onHighlightChanged: (held) => setState(() => _held = held),
          splashFactory: NoSplash.splashFactory,
          overlayColor: WidgetStatePropertyAll(clear),
          child: ExcludeSemantics(child: widget.builder(context, _held)),
        ),
      ),
    );
  }
}

class _Word extends StatelessWidget {
  const _Word(this.label, {required this.color, required this.current});

  final String label;
  final Color color;
  final bool current;

  @override
  Widget build(BuildContext context) => Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: SakinaType.tab.copyWith(
          color: color,
          fontWeight: current ? FontWeight.w600 : null,
        ),
      );
}

// ---------------------------------------------------------------------------
// Android
// ---------------------------------------------------------------------------

class _Standing extends StatelessWidget {
  const _Standing({required this.bar});

  final SakinaTabBar bar;

  static const cell = Size(56, 32);
  static const double gap = 4;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final edge = MediaQuery.viewPaddingOf(context);

    return ColoredBox(
      color: palette.bar,
      child: Padding(
        padding: EdgeInsets.only(
          left: edge.left,
          right: edge.right,
          bottom: edge.bottom,
        ),
        child: SizedBox(
          height: SakinaTabBar.heightOf(context),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: _PillPainter(
                    position: bar.position,
                    tabs: bar.tabs.length,
                    color: palette.pressed,
                    edge: MediaQuery.highContrastOf(context) ? palette.ink : null,
                    // The icon and the word stand in the middle together.
                    below: gap +
                        MediaQuery.textScalerOf(context)
                            .scale(SakinaType.tab.fontSize! * SakinaType.tab.height!),
                    direction: Directionality.of(context),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (index, tab) in bar.tabs.indexed)
                    Expanded(
                      child: _Tab(
                        key: ValueKey(tab.id),
                        tab: tab,
                        current: index == bar.current,
                        onTap: () => bar.onTap(index),
                        builder: (context, held) =>
                            _content(palette, tab, index == bar.current, held),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(
    SakinaPalette palette,
    SakinaTab tab,
    bool current,
    bool held,
  ) {
    final ink = current ? palette.ink : palette.ink2;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox.fromSize(
          size: cell,
          child: DecoratedBox(
            decoration: BoxDecoration(
              // Held is tight, at once.
              color: held ? palette.pressed : null,
              borderRadius:
                  BorderRadius.circular(const SakinaShape.android().held),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: Icon(
                    current ? tab.selectedIcon : tab.icon,
                    size: 24,
                    color: ink,
                  ),
                ),
                PositionedDirectional(
                  top: -2,
                  start: 30,
                  child: UnreadBadge(count: tab.waiting, ring: palette.bar),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: gap),
        _Word(tab.label, color: ink, current: current),
      ],
    );
  }
}

/// The pill behind the current icon.
class _PillPainter extends CustomPainter {
  _PillPainter({
    required this.position,
    required this.tabs,
    required this.color,
    required this.edge,
    required this.below,
    required this.direction,
  }) : super(repaint: position);

  final Animation<double> position;
  final int tabs;
  final Color color;
  final Color? edge;

  /// What stands under the icon's cell.
  final double below;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final wide = size.width / tabs;
    final along = (position.value + .5) * wide;
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(
          direction == TextDirection.rtl ? size.width - along : along,
          (size.height - below) / 2,
        ),
        width: _Standing.cell.width,
        height: _Standing.cell.height,
      ),
      const Radius.circular(16),
    );
    canvas.drawRRect(pill, Paint()..color = color);
    if (edge case final edge?) {
      canvas.drawRRect(
        pill.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = edge,
      );
    }
  }

  @override
  bool shouldRepaint(_PillPainter old) =>
      old.position != position ||
      old.tabs != tabs ||
      old.color != color ||
      old.edge != edge ||
      old.below != below ||
      old.direction != direction;
}

// ---------------------------------------------------------------------------
// iPhone
// ---------------------------------------------------------------------------

class _Capsule extends StatefulWidget {
  const _Capsule({required this.bar});

  final SakinaTabBar bar;

  static const double corner = 30;
  static const double lensInset = 4;
  static const double lensCorner = 26;

  /// The most a tab takes, and the most the rows of a wide screen take.
  static const double tabWidth = 132;
  static const double column = 480;
  static const double side = 16;

  /// The bar when it has made room.
  static const double smallWidth = 60;

  @override
  State<_Capsule> createState() => _CapsuleState();
}

class _CapsuleState extends State<_Capsule> with SingleTickerProviderStateMixin {
  /// 0 is the whole bar, 1 the small one.
  late final AnimationController _room = AnimationController(
    vsync: this,
    duration: SakinaMotion.barGlide,
  );
  double _to = 0;

  /// The tabs a keyboard is on. The bar never leaves from under a ring.
  int _focused = 0;

  /// With a screen reader all tabs are there all the time.
  bool get _wanted =>
      widget.bar.small.value &&
      _focused == 0 &&
      !MediaQuery.accessibleNavigationOf(context);

  @override
  void initState() {
    super.initState();
    widget.bar.small.addListener(_go);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _go();
  }

  @override
  void didUpdateWidget(_Capsule old) {
    super.didUpdateWidget(old);
    if (old.bar.small == widget.bar.small) return;
    old.bar.small.removeListener(_go);
    widget.bar.small.addListener(_go);
  }

  @override
  void dispose() {
    widget.bar.small.removeListener(_go);
    _room.dispose();
    super.dispose();
  }

  void _go() {
    final to = _wanted ? 1.0 : 0.0;
    if (to == _to) return;
    _to = to;
    if (SakinaMotion.reduced(context)) {
      _room.value = to;
      return;
    }
    _room.animateWith(
      SakinaRun(
        from: _room.value,
        to: to,
        time: SakinaMotion.barGlide,
        curve: SakinaMotion.stripCurve,
      ),
    );
  }

  void _onFocus(bool has) {
    _focused += has ? 1 : -1;
    if (has) widget.bar.onOpen();
    _go();
  }

  @override
  Widget build(BuildContext context) {
    final bar = widget.bar;
    final palette = SakinaPalette.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final edge = MediaQuery.viewPaddingOf(context);
    final height = SakinaTabBar.heightOf(context);
    final count = bar.tabs.length;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final row = math.max(_Capsule.side, (width - _Capsule.column) / 2);
    final tabs = math.max(row, (width - count * _Capsule.tabWidth) / 2);
    final whole = Rect.fromLTRB(
      math.max(tabs, edge.left),
      0,
      width - math.max(tabs, edge.right),
      height,
    );
    // The small one stands at the leading side, on the line the rows are on.
    final start = math.max(row, rtl ? edge.right : edge.left);
    final small = Rect.fromLTWH(
      rtl ? width - start - _Capsule.smallWidth : start,
      8,
      _Capsule.smallWidth,
      height - 8,
    );
    final inner = whole.deflate(_Capsule.lensInset);
    final each = inner.width / count;
    final lens = palette.ink.withValues(alpha: dark ? .10 : .08);

    double centreOf(int index) {
      final along = (index + .5) * each;
      return rtl ? inner.right - along : inner.left + along;
    }

    return SizedBox(
      height: SakinaTabBar.covers(context),
      child: AnimatedBuilder(
        animation: _room,
        builder: (context, _) {
          final room = _room.value;
          final glass = Rect.lerp(whole, small, room)!;
          // What is left over goes in the first part of the way.
          final shown = (1 - room * 2.5).clamp(0.0, 1.0);

          return Stack(
            children: [
              Positioned.fromRect(
                key: const ValueKey('glass'),
                rect: glass,
                child: SakinaGlass(
                  borderRadius: BorderRadius.circular(
                    math.min(_Capsule.corner, glass.height / 2),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              Positioned.fromRect(
                rect: inner,
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _LensPainter(
                        position: bar.position,
                        tabs: count,
                        color: lens.withValues(alpha: lens.a * shown),
                        direction: Directionality.of(context),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: Rect.fromLTRB(inner.left, 0, inner.right, height),
                child: IgnorePointer(
                  ignoring: room > 0,
                  child: Row(
                    children: [
                      for (final (index, tab) in bar.tabs.indexed)
                        Expanded(
                          child: _Tab(
                            key: ValueKey(tab.id),
                            tab: tab,
                            current: index == bar.current,
                            onTap: () => bar.onTap(index),
                            onFocus: _onFocus,
                            builder: (context, held) => _content(
                              palette,
                              tab,
                              current: index == bar.current,
                              held: held,
                              shown: shown,
                              lens: lens,
                              // The current one goes with the glass.
                              aside: index == bar.current
                                  ? Offset(
                                      (small.center.dx - centreOf(index)) * room,
                                      (small.center.dy - height / 2) * room,
                                    )
                                  : Offset.zero,
                              room: room,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // Small, it is one button, and the first tap only opens it.
              if (room > 0)
                Positioned(
                  left: glass.left,
                  width: glass.width,
                  top: 0,
                  height: height,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: bar.onOpen,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _content(
    SakinaPalette palette,
    SakinaTab tab, {
    required bool current,
    required bool held,
    required double shown,
    required double room,
    required Offset aside,
    required Color lens,
  }) {
    final still = SakinaMotion.reduced(context);
    // Every word is ink: a quieter one cannot be read on glass.
    final word = _Word(tab.label, color: palette.ink, current: current);
    final wordHeight = MediaQuery.textScalerOf(context)
        .scale(SakinaType.tab.fontSize! * SakinaType.tab.height!);

    Widget icon = Stack(
      clipBehavior: Clip.none,
      children: [
        Icon(
          current ? tab.selectedIcon : tab.icon,
          size: 24,
          color: palette.ink,
        ),
        PositionedDirectional(
          top: -5,
          start: 16,
          child: UnreadBadge(count: tab.waiting),
        ),
      ],
    );
    icon = AnimatedScale(
      scale: held && !still ? 1.06 : 1,
      duration: SakinaMotion.duration(
        context,
        held ? SakinaMotion.quick : SakinaMotion.travel,
      ),
      curve: SakinaMotion.settle,
      child: icon,
    );
    if (still && held) {
      icon = DecoratedBox(
        decoration: ShapeDecoration(color: lens, shape: const StadiumBorder()),
        child: icon,
      );
    }

    final whole = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // On its way to being the only thing in the glass it goes to the
        // middle of it, over the place its word had.
        Transform.translate(
          offset: aside + Offset(0, (wordHeight + 2) / 2 * room),
          child: icon,
        ),
        const SizedBox(height: 2),
        if (shown == 1) word else Opacity(opacity: shown, child: word),
      ],
    );
    return current || shown == 1 ? whole : Opacity(opacity: shown, child: whole);
  }
}

/// The lens under the current tab.
class _LensPainter extends CustomPainter {
  _LensPainter({
    required this.position,
    required this.tabs,
    required this.color,
    required this.direction,
  }) : super(repaint: position);

  final Animation<double> position;
  final int tabs;
  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0) return;
    final wide = size.width / tabs;
    final from = position.value * wide;
    final corner = Radius.circular(
      math.min(_Capsule.lensCorner, size.height / 2),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          direction == TextDirection.rtl ? size.width - from - wide : from,
          0,
          wide,
          size.height,
        ),
        corner,
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_LensPainter old) =>
      old.position != position ||
      old.tabs != tabs ||
      old.color != color ||
      old.direction != direction;
}
