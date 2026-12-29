// MOTION: SECTION — the sections stand side by side and the strip moves
// sideways. Nothing fades, and the bar stands still.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../chat_repository.dart';
import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../still.dart';
import 'moving.dart';
import 'sections/section.dart';
import 'sections/sections.dart';
import 'tab_bar.dart';

/// Sent up from the shell when the strip sets off for another section.
class SectionLeaves extends Notification {
  const SectionLeaves(this.strip);

  /// Moves for as long as the strip does.
  final Animation<double> strip;
}

/// The first page of the app: the sections side by side, and the bar.
///
/// Three things it is responsible for, and nothing else — every other decision
/// belongs to a section, which is what keeps this file from growing every time
/// the app does.
///
///  1. **The strip.** All sections stay alive beside each other with the place
///     their lists were left at, and the strip moves to the one that was
///     chosen, from wherever it is.
///  2. **The bar**, and how much of a section it covers.
///  3. **Back**: from another section to Chats, and from Chats out of the app,
///     which is the system's own to show.
///
/// It is a page like any other. What a section opens is pushed over it, and the
/// bar goes and comes back with it.
class SakinaShell extends StatefulWidget {
  const SakinaShell({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<SakinaShell> createState() => _SakinaShellState();
}

class _SakinaShellState extends State<SakinaShell>
    with SingleTickerProviderStateMixin {
  /// Where the strip stands: 0 with the first section in view, 1 with the
  /// second, and all that is between.
  late final AnimationController _strip = AnimationController(
    vsync: this,
    upperBound: sakinaSections.length - 1,
    value: _index.toDouble(),
  );

  /// One for each section, for a tap on the tab one is in.
  final _tops = [for (final _ in sakinaSections) ScrollController()];

  late List<Widget> _sections = _build();
  late final _waiting = ValueNotifier<int>(_count());
  final _reading = _Reading();

  late int _index = math.max(0, _named(_tab.value));

  /// The sections out of sight come after the first frame.
  bool _all = false;

  /// From the tap until the strip is in place. Every section is awake then.
  bool _moving = false;

  /// The section the strip last stood still at.
  late int _at = _index;

  /// Lets go of the page this one waits for, or null.
  VoidCallback? _covering;

  ChatRepository get _repository => widget.scope.repository;
  ValueNotifier<String> get _tab => widget.scope.tab;

  static int _named(String id) =>
      sakinaSections.indexWhere((section) => section.id == id);

  List<Widget> _build() => [
        for (final (index, section) in sakinaSections.indexed)
          PrimaryScrollController(
            controller: _tops[index],
            child: _SectionPage(section: section, scope: widget.scope),
          ),
      ];

  @override
  void initState() {
    super.initState();
    _repository.addListener(_recount);
    _tab.addListener(_follow);
    _strip.addStatusListener(_onStrip);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_all) setState(() => _all = true);
    });
  }

  @override
  void didUpdateWidget(SakinaShell old) {
    super.didUpdateWidget(old);
    if (old.scope == widget.scope) return;
    old.scope.repository.removeListener(_recount);
    _repository.addListener(_recount);
    _sections = _build();
    _waiting.value = _count();
    if (old.scope.tab != _tab) {
      old.scope.tab.removeListener(_follow);
      _tab.addListener(_follow);
      _follow();
    }
  }

  @override
  void dispose() {
    _repository.removeListener(_recount);
    _tab.removeListener(_follow);
    _covering?.call();
    Stillness.ends(this);
    _strip.dispose();
    _waiting.dispose();
    _reading.dispose();
    for (final top in _tops) {
      top.dispose();
    }
    super.dispose();
  }

  /// The chats that are waiting to be read. One without sound is not counted,
  /// and nothing is while the list is read for the first time.
  int _count() => _repository.loading
      ? 0
      : _repository.chats
          .where((chat) => chat.unread > 0 && !chat.muted && !chat.archived)
          .length;

  void _recount() => _waiting.value = _count();

  /// The section that has left falls asleep, and the other takes the keyboard,
  /// in the frame after the last one of the strip, when nothing moves any more.
  void _onStrip(AnimationStatus status) {
    if (!status.isCompleted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _moving && !_strip.isAnimating) {
        setState(() {
          _moving = false;
          _at = _index;
        });
        Stillness.ends(this);
      }
    });
  }

  /// A tap on the bar, or Back.
  void _select(int next) {
    _reading.open();
    if (next == _index) {
      _toTop(next);
      return;
    }
    SakinaHaptics.threshold(context);
    _tab.value = sakinaSections[next].id;
  }

  /// The section the app says is shown, whoever said it.
  void _follow() {
    final next = _named(_tab.value);
    if (next < 0 || next == _index) return;
    _reading.open();
    final route = RouteHere.of(context);
    if (SakinaMotion.reduced(context)) {
      _stand(next);
    } else if (route == null || route.isCurrent) {
      _move(next);
    } else {
      _standUnder(route.secondaryAnimation!);
    }
  }

  /// A page lies over this one, or is on its way there. Nothing slides under
  /// it, and nothing changes while there is still something to see.
  void _standUnder(Animation<double> page) {
    _covering?.call();
    _covering = null;
    void there() {
      final next = _named(_tab.value);
      if (next >= 0 && next != _index) _stand(next);
    }

    if (!page.isAnimating) return there();
    void onStatus(AnimationStatus status) {
      if (status.isAnimating) return;
      _covering?.call();
      _covering = null;
      // The page is in place when the frame that put it there is over.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) there();
      });
    }

    page.addStatusListener(onStatus);
    _covering = () => page.removeStatusListener(onStatus);
  }

  void _stand(int next) {
    setState(() {
      _index = _at = next;
      _all = true;
      _moving = false;
    });
    Stillness.ends(this);
    _strip.value = next.toDouble();
  }

  void _move(int next) {
    setState(() {
      _index = next;
      _all = true;
      _moving = true;
    });
    Stillness.begins(this);
    final from = _strip.value;
    _strip.animateWith(
      SakinaRun(
        from: from,
        to: next.toDouble(),
        time: SakinaMotion.stripFor((next - from).abs().round()),
        curve: SakinaMotion.stripCurve,
      ),
    );
    SectionLeaves(_strip).dispatch(context);
  }

  void _toTop(int index) {
    for (final position in _tops[index].positions) {
      // From far down only the last of the way is seen, so that no more rows
      // are built than are looked at.
      final near = position.viewportDimension * 2;
      if (position.pixels > near) position.jumpTo(near);
      if (SakinaMotion.reduced(context)) {
        position.jumpTo(0);
      } else {
        position.animateTo(
          0,
          duration: SakinaMotion.long,
          curve: SakinaMotion.settle,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final apple = isApple(context);
    final shown = [
      for (var index = 0; index < _sections.length; index += 1)
        if (_all || index == _index) index,
    ];

    return PopScope(
      // On Chats the system closes the app and shows where that leads.
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(0);
      },
      child: Scaffold(
        extendBody: apple,
        body: _Uncovered(
          covers: SakinaTabBar.covers(context),
          // No picture flies between a section and what it opens.
          child: HeroMode(
            enabled: false,
            child: NotificationListener<ScrollNotification>(
              onNotification: _reading.onScroll,
              // The strip is seen through this one opening, wherever the shell
              // itself is on its way in or out.
              child: ClipRect(
                child: Flow(
                  clipBehavior: Clip.none,
                  delegate: _Strip(
                    _strip,
                    places: shown,
                    direction: Directionality.of(context),
                  ),
                  children: [
                    for (final index in shown)
                      _Place(
                        key: ValueKey(sakinaSections[index].id),
                        moving: _moving,
                        inView: index == _at,
                        child: _sections[index],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: ValueListenableBuilder<int>(
          valueListenable: _waiting,
          builder: (context, waiting, _) => SakinaTabBar(
            tabs: [
              for (final section in sakinaSections)
                SakinaTab(
                  id: section.id,
                  icon: section.icon,
                  selectedIcon: section.selectedIcon,
                  label: l10n.t(section.labelKey),
                  waiting: section.id == 'chats' ? waiting : 0,
                ),
            ],
            current: _index,
            position: _strip,
            onTap: _select,
            small: _reading,
            onOpen: _reading.open,
          ),
        ),
      ),
    );
  }
}

/// A section's own place in the tree, so that the shell can be built again
/// without building the sections.
class _SectionPage extends StatelessWidget {
  const _SectionPage({required this.section, required this.scope});

  final SakinaSection section;
  final SectionScope scope;

  @override
  Widget build(BuildContext context) => section.build(context, scope);
}

/// Tells the sections how much of the bottom the bar covers.
///
/// The iPhone's bar floats over a section: its rows run under it, and what they
/// leave free at the end is in the padding, as for anything the phone itself
/// covers. On Android the bar has its own place and covers nothing.
class _Uncovered extends StatelessWidget {
  const _Uncovered({required this.covers, required this.child});

  final double covers;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(bottom: covers),
        viewPadding: media.viewPadding.copyWith(bottom: covers),
      ),
      child: child,
    );
  }
}

/// Where each section is. A step of the strip builds nothing and lays nothing
/// out: it only paints what is there somewhere else.
class _Strip extends FlowDelegate {
  _Strip(this.strip, {required this.places, required this.direction})
      : super(repaint: strip);

  final Animation<double> strip;

  /// Which place each child has, from the first.
  final List<int> places;
  final TextDirection direction;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(constraints.biggest);

  @override
  void paintChildren(FlowPaintingContext context) {
    final way = context.size.width * (direction == TextDirection.rtl ? -1 : 1);
    for (final (i, place) in places.indexed) {
      context.paintChild(
        i,
        transform: Matrix4.translationValues((place - strip.value) * way, 0, 0),
      );
    }
  }

  @override
  bool shouldRepaint(_Strip old) =>
      old.strip != strip ||
      old.direction != direction ||
      !listEquals(old.places, places);
}

/// One section on the strip, moved whole.
///
/// The strip paints it once and keeps it painted beside the screen, so that the
/// first step only has to move it. Out of sight it does not tick, takes
/// no focus and is not read out.
class _Place extends StatelessWidget {
  const _Place({
    super.key,
    required this.moving,
    required this.inView,
    required this.child,
  });

  final bool moving;
  final bool inView;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final awake = moving || inView;
    // Under a strip on its way there is nothing to aim at.
    return AbsorbPointer(
      absorbing: moving,
      child: ExcludeSemantics(
        excluding: !awake,
        child: ExcludeFocus(
          excluding: !inView,
          child: TickerMode(
            enabled: awake,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Whether the list in view is being read on, which is when the iPhone's bar
/// makes room for it.
class _Reading extends ValueNotifier<bool> {
  _Reading() : super(false);

  /// So far on, and the bar makes room.
  static const double _on = 24;

  /// So far back, and it is there again.
  static const double _back = 12;

  /// It is always there this near the top,
  static const double _top = 8;

  /// and over a list that has less than this to scroll.
  static const double _short = 80;

  double _last = 0;

  /// How far the list has gone since it last turned.
  double _way = 0;

  void open() {
    _way = 0;
    value = false;
  }

  bool onScroll(ScrollNotification notification) {
    final list = notification.metrics;
    if (list.axis != Axis.vertical || notification.depth != 0) return false;
    // A bounce past an end is not reading.
    final at = list.pixels.clamp(list.minScrollExtent, list.maxScrollExtent) -
        list.minScrollExtent;
    if (notification is ScrollStartNotification) _last = at;
    if (notification is! ScrollUpdateNotification) return false;
    final by = at - _last;
    _last = at;
    if (by == 0) return false;
    _way = by.sign == _way.sign ? _way + by : by;
    if (at < _top || _way <= -_back) {
      value = false;
    } else if (_way >= _on &&
        list.maxScrollExtent - list.minScrollExtent >= _short) {
      value = true;
    }
    return false;
  }
}
