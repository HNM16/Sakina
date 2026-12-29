// MOTION: ENTRANCE — a notice comes up once, stands, and goes.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../chat_repository.dart';
import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../text_size.dart';
import '../theme.dart';
import '../when.dart';
import 'button.dart';
import 'glass.dart';
import 'icons.dart';

/// Says a sentence to somebody who does not see the screen. For everyone else
/// nothing happens.
abstract final class Spoken {
  static void say(BuildContext context, String sentence) {
    if (!WidgetsBinding.instance.semanticsEnabled) return;
    if (MediaQuery.supportsAnnounceOf(context)) {
      SemanticsService.sendAnnouncement(
        View.of(context),
        sentence,
        Directionality.of(context),
      );
      return;
    }
    // A newer Android says what changes on the screen and nothing else, so the
    // sentence is there for a second without being seen.
    final overlay = Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (overlay == null) return;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => Align(
        alignment: Alignment.topLeft,
        child: Semantics(
          liveRegion: true,
          label: sentence,
          child: const SizedBox.square(dimension: 1),
        ),
      ),
    );
    overlay.insert(entry);
    Timer(SakinaMotion.onceASecond, () {
      if (entry.mounted) entry.remove();
      entry.dispose();
    });
  }
}

/// The place on a page over which a notice stands: the top of its foot, or its
/// lower edge where it has none.
///
/// A page puts one there. The notice keeps to it while the page or the keyboard
/// moves, and [room] tells the page how much of its end it covers.
class SakinaFloor extends StatefulWidget {
  const SakinaFloor({super.key, required this.room});

  final ValueNotifier<double> room;

  @override
  State<SakinaFloor> createState() => _SakinaFloorState();
}

class _SakinaFloorState extends State<SakinaFloor> {
  static final _floors = <_SakinaFloorState>[];

  final link = LayerLink();
  ModalRoute<dynamic>? _route;
  bool _shown = true;

  /// The one a person looks at.
  static _SakinaFloorState? get top {
    for (final floor in _floors.reversed) {
      if (floor._shown && (floor._route?.isCurrent ?? true)) return floor;
    }
    return null;
  }

  /// The page over it is closing: it is the next one a person looks at.
  static bool get coming => _floors.any(
        (floor) => !floor._shown && (floor._route?.isCurrent ?? false),
      );

  @override
  void initState() {
    super.initState();
    _floors.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    // The section beside the one that is shown is there too, and does not tick.
    _shown = TickerMode.valuesOf(context).enabled;
    final now = _Snack._now;
    if (now == null) return;
    if (now.waiting && _shown && (_route?.isCurrent ?? true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_Snack._now == now && now.waiting) now.show();
      });
      return;
    }
    if (now.floor != this) return;
    if (_route?.isCurrent ?? true) return;
    // Covered by another page: that one has things of its own to say. Closed:
    // what was said goes on over the page that is there now.
    final covered = _route!.isActive;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_Snack._now != now) return;
      covered ? now.close() : now.stand();
    });
  }

  @override
  void dispose() {
    _floors.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CompositedTransformTarget(
        link: link,
        child: const SizedBox(width: double.infinity),
      );
}

/// Says at the foot of the page what has just happened, and offers to undo it.
///
/// One at a time: another takes the place of the one that is there. It stays
/// [stays], twice as long for a person who hears the screen, and as long as a
/// finger or the keyboard is on it. A page that closes itself closes first and
/// speaks after: `Navigator.pop(context)`, then this.
void showSakinaSnack(
  BuildContext context,
  String text, {
  String? action,
  VoidCallback? onAction,
  Duration stays = SakinaMotion.notice,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  _Snack._now?.close(atOnce: true);
  _Snack._now = _Snack(
    navigator: navigator,
    text: text,
    action: action,
    onAction: onAction,
    stays: MediaQuery.accessibleNavigationOf(context) ? stays * 2 : stays,
  )..show();
}

class _Snack {
  _Snack({
    required this.navigator,
    required this.text,
    required this.action,
    required this.onAction,
    required this.stays,
  });

  static _Snack? _now;

  final NavigatorState navigator;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final Duration stays;

  final leaves = ValueNotifier<bool>(false);
  _SakinaFloorState? floor;
  late final entry = OverlayEntry(builder: (_) => _SnackLayer(snack: this));

  /// It is the same notice when it goes over to another page.
  final box = GlobalKey();
  double _height = 0;
  Timer? _clock;
  bool _gone = false;

  /// Said while a page closes: it comes up when the page below is there, so
  /// that nothing is built while the page moves and the notice does not have to
  /// change its place.
  bool waiting = false;

  void show() {
    floor = _SakinaFloorState.top;
    waiting = floor == null && _SakinaFloorState.coming;
    if (waiting) return;
    navigator.overlay!.insert(entry);
    wait();
  }

  /// Stands over the page that is there now.
  void stand() {
    _room(0);
    floor = _SakinaFloorState.top;
    _room(_height);
    entry.markNeedsBuild();
  }

  void wait() {
    _clock?.cancel();
    _clock = Timer(stays, close);
  }

  void hold() => _clock?.cancel();

  void measured(double height) {
    _height = height;
    if (!leaves.value) _room(height);
  }

  void _room(double height) {
    final page = floor;
    if (page != null && page.mounted) {
      page.widget.room.value =
          height == 0 ? 0 : height + _SnackLayer.over(page.context);
    }
  }

  void close({bool atOnce = false}) {
    if (_gone) return;
    _clock?.cancel();
    if (identical(_now, this)) _now = null;
    _room(0);
    if (atOnce || waiting) {
      remove();
    } else {
      leaves.value = true;
    }
  }

  /// The app that said it is not there any more.
  void dropped() {
    _clock?.cancel();
    if (identical(_now, this)) _now = null;
  }

  void remove() {
    if (_gone) return;
    _gone = true;
    if (entry.mounted) entry.remove();
    entry.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) => leaves.dispose());
  }
}

/// Puts the notice in its place over the page.
class _SnackLayer extends StatelessWidget {
  const _SnackLayer({required this.snack});

  final _Snack snack;

  static double over(BuildContext context) => SakinaSpace.x12;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final apple = isApple(context);
    final side = apple ? SakinaSpace.x16 : SakinaSpace.x12;
    final wide = math.min(
      media.size.width - side * 2 - media.viewPadding.horizontal,
      apple ? 480.0 : SakinaLayout.readableColumnWidth,
    );
    final link =
        snack.floor != null && snack.floor!.mounted ? snack.floor!.link : null;
    final box =
        SizedBox(width: wide, child: _SnackBox(key: snack.box, snack: snack));

    if (link == null) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(
            bottom:
                math.max(media.viewInsets.bottom, media.viewPadding.bottom) +
                    over(context),
          ),
          child: box,
        ),
      );
    }
    return Align(
      alignment: Alignment.topLeft,
      child: CompositedTransformFollower(
        link: link,
        showWhenUnlinked: false,
        targetAnchor: Alignment.topCenter,
        followerAnchor: Alignment.bottomCenter,
        offset: Offset(0, -over(context)),
        child: box,
      ),
    );
  }
}

class _SnackBox extends StatefulWidget {
  const _SnackBox({super.key, required this.snack});

  final _Snack snack;

  @override
  State<_SnackBox> createState() => _SnackBoxState();
}

class _SnackBoxState extends State<_SnackBox>
    with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this);
  bool _began = false;

  _Snack get _snack => widget.snack;

  @override
  void initState() {
    super.initState();
    _snack.leaves.addListener(_leave);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_began) return;
    _began = true;
    if (SakinaMotion.reduced(context)) {
      _in.value = 1;
    } else {
      _in.animateTo(
        1,
        duration: SakinaMotion.snackIn,
        curve: SakinaMotion.settle,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _measure() {
    if (mounted) _snack.measured(context.size!.height);
  }

  void _leave() {
    if (!_snack.leaves.value) return;
    if (SakinaMotion.reduced(context)) {
      _snack.remove();
      return;
    }
    _in
        .animateTo(0, duration: SakinaMotion.quick, curve: SakinaMotion.leave)
        .whenCompleteOrCancel(_snack.remove);
  }

  @override
  void dispose() {
    _snack.leaves.removeListener(_leave);
    _snack.dropped();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final action = _snack.action;
    final corners = BorderRadius.circular(SakinaShape.of(context).snack);

    final box = Listener(
      onPointerDown: (_) => _snack.hold(),
      onPointerUp: (_) => _snack.leaves.value ? null : _snack.wait(),
      onPointerCancel: (_) => _snack.leaves.value ? null : _snack.wait(),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onFocusChange: (inside) {
          if (_snack.leaves.value) return;
          inside ? _snack.hold() : _snack.wait();
        },
        child: Material(
          type: MaterialType.transparency,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.snack,
              borderRadius: corners,
              boxShadow: apple ? palette.shadowMenu : null,
            ),
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(minHeight: SakinaLayout.tapTarget),
              child: Padding(
                padding: EdgeInsets.only(
                  left: SakinaSpace.x16,
                  right: action == null ? SakinaSpace.x16 : SakinaSpace.x4,
                ),
                child: _SnackLine(
                  action: action,
                  words: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: SakinaSpace.x12),
                    child: Text(
                      _snack.text,
                      style: SakinaType.body.copyWith(color: palette.onSnack),
                    ),
                  ),
                  button: action == null
                      ? null
                      : SakinaPress(
                          label: action,
                          onTap: () {
                            _snack.close();
                            _snack.onAction?.call();
                          },
                          tone: palette.onSnack.withValues(alpha: .18),
                          corner: SakinaShape.of(context).control,
                          held: SakinaShape.of(context).held,
                          minimum: SakinaLayout.tapTarget,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: SakinaLayout.tapTarget,
                            ),
                            child: Center(
                              widthFactor: 1,
                              heightFactor: 1,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: SakinaSpace.x12,
                                  vertical: SakinaSpace.x4,
                                ),
                                child: Text(
                                  action,
                                  textAlign: TextAlign.center,
                                  style: SakinaType.row
                                      .copyWith(color: palette.snackAction),
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      container: true,
      liveRegion: true,
      child: FadeTransition(
        opacity: _in,
        child: AnimatedBuilder(
          animation: _in,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, SakinaSpace.x12 * (1 - _in.value)),
            child: child,
          ),
          child: RepaintBoundary(child: box),
        ),
      ),
    );
  }
}

/// The words and the button on one line, or the button under them where the
/// words would have less than nine letters of room.
class _SnackLine extends StatelessWidget {
  const _SnackLine({required this.words, required this.button, this.action});

  final Widget words;
  final Widget? button;
  final String? action;

  @override
  Widget build(BuildContext context) {
    final button = this.button;
    if (button == null) return Row(children: [Expanded(child: words)]);
    final scaler = MediaQuery.textScalerOf(context);
    final painter = TextPainter(
      text: TextSpan(
        text: action,
        style: DefaultTextStyle.of(context).style.merge(SakinaType.row),
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout();
    final taken = painter.width + SakinaSpace.x12 * 2 + SakinaSpace.x8;
    painter.dispose();

    return LayoutBuilder(
      builder: (context, box) => box.maxWidth - taken >= scaler.scale(16) * 9
          ? Row(
              spacing: SakinaSpace.x8,
              children: [Expanded(child: words), button],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                words,
                Align(alignment: Alignment.centerRight, child: button),
              ],
            ),
    );
  }
}

/// A line across the page about the whole of it: what is wrong now, and what
/// can be done about it. It pushes the page down and lies on nothing.
///
/// On an iPhone it is a capsule under the header; on Android a strip.
class SakinaBanner extends StatelessWidget {
  const SakinaBanner({
    super.key,
    required this.text,
    this.icon,
    this.action,
    this.onAction,
  });

  final String text;
  final IconData? icon;
  final String? action;
  final VoidCallback? onAction;

  static const double _least = 40;

  /// The capsule of an iPhone is as high, 4 under what is above and 8 over what
  /// is below. What can be pressed in it reaches past it, to 48.
  static const double _capsuleTop = 4;
  static const double _capsuleFoot = 8;

  /// Three words held together are wider than a narrow line in large letters,
  /// and the hour would be broken in two: only the last two stay together.
  static String _loose(String text) {
    final last = text.lastIndexOf('\u00a0');
    if (last < 0) return text;
    return text.substring(0, last).replaceAll('\u00a0', ' ') +
        text.substring(last);
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final gutter = SakinaPageSides.of(context);
    // Large words have less air beside them, or an hour would be broken in two
    // on a narrow phone.
    final large = SakinaTextSize.isLarge(context);
    final side = large ? gutter : math.max(SakinaSpace.x16, gutter);
    final inside = large ? 10.0 : 14.0;

    final line = LayoutBuilder(
      builder: (context, room) => Row(
        spacing: apple && large ? 6 : SakinaSpace.x8,
        children: [
          if (icon != null)
            ExcludeSemantics(child: Icon(icon, size: 20, color: palette.ink)),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: apple ? 14 : SakinaSpace.x8),
              child: Text(
                SakinaTextSize.isLarge(context) ? _loose(text) : text,
                style: SakinaType.sub.copyWith(color: palette.ink),
              ),
            ),
          ),
          if (action != null)
            // A long word in large letters takes two lines, and leaves half to
            // the sentence.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: room.maxWidth / 2),
              child: SakinaPress(
                label: action,
                onTap: onAction,
                enabled: onAction != null,
                tone: apple
                    ? palette.ink
                        .withValues(alpha: SakinaIconButton.fill(context))
                    : palette.pressed,
                corner: SakinaShape.of(context).control,
                held: SakinaShape.of(context).held,
                minimum: SakinaLayout.tapTarget,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SakinaSpace.x8,
                    vertical: SakinaSpace.x12,
                  ),
                  child: Text(
                    action!,
                    textAlign: TextAlign.center,
                    style: SakinaType.label.copyWith(color: palette.ink),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return Semantics(
      container: true,
      liveRegion: true,
      explicitChildNodes: action != null,
      child: apple
          ? Stack(
              children: [
                Positioned.fill(
                  left: side,
                  top: _capsuleTop,
                  right: side,
                  bottom: _capsuleFoot,
                  child: const SakinaGlass(
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                    child: SizedBox.expand(),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(
                    left: side + inside,
                    right: side + (action == null ? inside : 6),
                    bottom: _capsuleFoot - _capsuleTop,
                  ),
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minHeight: _least + _capsuleTop * 2),
                    child: line,
                  ),
                ),
              ],
            )
          : ColoredBox(
              color: palette.raised,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _least),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: gutter,
                    right: action == null
                        ? gutter
                        : math.max(0, gutter - SakinaSpace.x8),
                  ),
                  child: line,
                ),
              ),
            ),
    );
  }
}

/// How far the words of a page stand from its edges: the gutter of a phone, or
/// more where the page is wider than one column.
abstract final class SakinaPageSides {
  static double of(BuildContext context) {
    final layout = SakinaLayout.of(context);
    return math.max(
      layout.gutter,
      (layout.width - SakinaLayout.readableColumnWidth) / 2,
    );
  }
}

/// Over the chats while this phone does not have everything: that there is no
/// internet or that our server does not answer, and since when it is so. While
/// all is well it takes no room.
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({super.key, required this.repository});

  final ChatRepository repository;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: repository,
        builder: (context, _) {
          final line = repository.line;
          if (line == LineState.fine) return const SizedBox.shrink();
          return SakinaBanner(
            icon: SakinaIcons.offline,
            text: sentence(
              L10n.of(context),
              internet: line == LineState.noServer,
              since: repository.updatedAt,
            ),
          );
        },
      );

  /// [since] is when this phone last had everything, null when it never had.
  static String sentence(
    L10n l10n, {
    required bool internet,
    required DateTime? since,
    DateTime? now,
  }) {
    final what = internet ? 'no_server' : 'no_internet';
    if (since == null) return l10n.t('app.line_$what');
    final hour = clock(l10n, since);
    final day = listTime(l10n, since, now: now);
    return day == hour
        ? l10n.t(
            internet ? 'kit.server_since' : 'kit.offline_since',
            {'time': hour},
          )
        : l10n.t('app.line_${what}_day', {'when': '$day,\u00a0$hour'});
  }
}
