// MOTION: PAGE — a sheet comes up over everything and goes down again.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../theme.dart';

/// Opens a sheet over everything, the tab bar included.
///
/// [builder] returns the content only: the paper, its corners, the handle and
/// the dark behind it are drawn here, and so is what the sheet needs to stand
/// over the keyboard and clear of the phone's edges. The content is as high as
/// it wants to be and is scrolled when that is more than there is room for.
///
/// A [tall] sheet takes all the height a sheet may have from the start, and its
/// content is given exactly that: for a list that scrolls by itself, or one
/// that is still being read.
///
/// It closes with a tap beside it, with Back, or when it is pulled down.
Future<T?> showSakinaSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool tall = false,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _SheetRoute<T>(
      builder: builder,
      tall: tall,
      closeLabel: L10n.of(context).t('kit.close'),
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    ),
  );
}

/// Every sheet that is open on one navigator, in the order they came.
///
/// There is one dark however many there are. A sheet opened from a sheet, or in
/// the place of one that is closing, takes the dark over as strong as it finds
/// it, so that only the new sheet is seen to move.
class _Dark {
  static final _darks = Expando<_Dark>();

  static _Dark of(NavigatorState navigator) =>
      _darks[navigator] ??= _Dark();

  final sheets = <_SheetRoute<dynamic>>[];

  /// The sheet the dark is drawn behind: the last that stays.
  _SheetRoute<dynamic> get _behind => sheets.lastWhere(
        (sheet) => sheet.animation!.status != AnimationStatus.reverse,
        orElse: () => sheets.last,
      );

  double get strength => sheets.isEmpty ? 0 : _behind.strength;

  double strengthFor(_SheetRoute<dynamic> sheet) =>
      sheets.isNotEmpty && identical(_behind, sheet) ? sheet.strength : 0;
}

class _SheetRoute<T> extends PopupRoute<T> {
  _SheetRoute({
    required this.builder,
    required this.tall,
    required this.closeLabel,
    required this.themes,
  });

  final WidgetBuilder builder;
  final bool tall;
  final String closeLabel;
  final CapturedThemes themes;

  /// True while the second tap of a double tap would land on the sheet or
  /// beside it.
  final held = ValueNotifier<bool>(true);
  Timer? _guard;
  late final _Dark _dark = _Dark.of(navigator!);

  AnimationController get _place => controller!;

  /// The dark that was there when this sheet began to rise.
  double _found = 0;

  /// What the dark goes down by when the sheet leaves before it has risen.
  double _share = 1;

  /// How strong the dark is for where this sheet is, 0 to 1.
  double get strength {
    final up = _place.value;
    return _place.status == AnimationStatus.reverse
        ? up * _share
        : _found + (1 - _found) * up;
  }

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => closeLabel;

  @override
  Duration get transitionDuration => SakinaMotion.sheetUp;

  @override
  Duration get reverseTransitionDuration => SakinaMotion.sheetDown;

  @override
  void install() {
    super.install();
    _found = _dark.strength;
    _dark.sheets.add(this);
    animation!.addStatusListener((status) {
      // Alone, the dark is this sheet's own from now on.
      if (status.isCompleted && _dark.sheets.length == 1) _found = 0;
    });
    _guard = Timer(SakinaMotion.tapGuard, () => held.value = false);
  }

  @override
  bool didPop(T? result) {
    if (_place.value > 0) _share = strength / _place.value;
    return super.didPop(result);
  }

  @override
  void dispose() {
    _dark.sheets.remove(this);
    _guard?.cancel();
    held.dispose();
    super.dispose();
  }

  @override
  Simulation createSimulation({required bool forward}) {
    final context = navigator!.context;
    if (SakinaMotion.reduced(context)) {
      final place = forward ? 1.0 : 0.0;
      return SakinaRun(
        from: place,
        to: place,
        time: Duration.zero,
        curve: SakinaMotion.sheetCurve,
      );
    }
    if (forward) {
      return SakinaArrival(
        from: 0,
        to: 1,
        time: SakinaMotion.sheetUp,
        curve: SakinaMotion.sheetCurve,
      );
    }
    // From wherever a finger left it.
    return SakinaRun(
      from: _place.value,
      to: 0,
      time: SakinaRun.share(
        SakinaMotion.sheetDown,
        _place.value,
        least: SakinaMotion.sheetDownLeast,
      ),
      curve: SakinaMotion.sheetCurve,
    );
  }

  void _home() {
    if (_place.isCompleted) return;
    _place.animateWith(
      SakinaRun(
        from: _place.value,
        to: 1,
        time: SakinaMotion.base,
        curve: SakinaMotion.sheetCurve,
      ),
    );
  }

  @override
  Widget buildModalBarrier() => RepaintBoundary(
        child: Builder(
          builder: (context) => CustomPaint(
            painter: _DarkPainter(
              sheet: this,
              color: SakinaPalette.of(context).scrim,
            ),
            child: _WhileHeld(held: held, child: super.buildModalBarrier()),
          ),
        ),
      );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) =>
      Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: themes.wrap(_Paper(route: this)),
      );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final keyboard = media.viewInsets.bottom;
    final most = math.min(
      size.height * _Paper.mostHeight,
      size.height - keyboard - media.viewPadding.top,
    );
    // Another sheet has come in the place of this one.
    final covered = secondaryAnimation.isForwardOrCompleted;

    return Stack(
      fit: StackFit.expand,
      children: [
        // No tap reaches the page until the sheet is gone.
        AbsorbPointer(
          absorbing: animation.status == AnimationStatus.reverse,
          child: const SizedBox.expand(),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(bottom: keyboard),
            child: FractionalTranslation(
              translation: Offset(0, 1 - animation.value),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: math.min(size.width, _Paper.mostWidth),
                  maxWidth: size.width >= SakinaLayout.compactWidth
                      ? _Paper.mostWidth
                      : double.infinity,
                  minHeight: tall ? math.max(0, most) : 0,
                  maxHeight: math.max(0, most),
                ),
                child: Visibility.maintain(visible: !covered, child: child),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Takes the taps that would fall through to [child] while [held].
class _WhileHeld extends StatelessWidget {
  const _WhileHeld({required this.held, required this.child});

  final ValueNotifier<bool> held;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: held,
        builder: (context, held, child) =>
            AbsorbPointer(absorbing: held, child: child),
        child: child,
      );
}

/// The dark: one plain rectangle over the whole screen.
class _DarkPainter extends CustomPainter {
  _DarkPainter({required this.sheet, required this.color})
      : super(
          repaint: Listenable.merge([sheet.animation, sheet.secondaryAnimation]),
        );

  final _SheetRoute<dynamic> sheet;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final strength = sheet._dark.strengthFor(sheet);
    if (strength <= 0) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = color.withValues(alpha: color.a * strength),
    );
  }

  @override
  bool shouldRepaint(_DarkPainter old) =>
      old.sheet != sheet || old.color != color;
}

/// The sheet itself, and the finger that pulls it down.
class _Paper extends StatefulWidget {
  const _Paper({required this.route});

  final _SheetRoute<dynamic> route;

  /// Of the height of the screen.
  static const double mostHeight = .88;
  static const double mostWidth = SakinaLayout.readableColumnWidth;

  /// Pulled further than this, it closes.
  static const double far = 80;

  /// Or this far at this speed, in logical pixels a second.
  static const double flickFrom = 24;
  static const double flick = 400;

  /// From the top edge to the handle.
  static const double overHandle = 8;
  static const double underHandle = 12;

  @override
  State<_Paper> createState() => _PaperState();
}

class _PaperState extends State<_Paper> {
  /// How far down the sheet was when the finger took it. Null while no finger
  /// has it.
  double? _taken;

  /// How far the finger has gone since.
  double _way = 0;

  AnimationController get _place => widget.route._place;

  bool get _mayPull =>
      widget.route.isCurrent && _place.status != AnimationStatus.reverse;

  void _take() {
    if (!_mayPull) return;
    _taken = (1 - _place.value) * context.size!.height;
    _way = 0;
    _place.stop();
  }

  void _follow(double by) {
    final taken = _taken;
    if (taken == null || !_mayPull) return;
    _way += by;
    if (SakinaMotion.reduced(context)) return;
    _place.value = 1 - math.max(0, taken + _way) / context.size!.height;
  }

  void _letGo(double pace) {
    final taken = _taken;
    if (taken == null) return;
    _taken = null;
    if (!_mayPull) return;
    final down = taken + _way;
    final closes =
        down > _Paper.far || (down > _Paper.flickFrom && pace > _Paper.flick);
    final asks = widget.route.popDisposition == RoutePopDisposition.doNotPop;
    if (closes && !asks) {
      Navigator.of(context).pop();
      return;
    }
    widget.route._home();
    if (closes) unawaited(Navigator.of(context).maybePop());
  }

  /// A list that is at its top and is pulled further takes the sheet with it.
  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is OverscrollNotification &&
        notification.overscroll < 0 &&
        notification.dragDetails != null) {
      if (_taken == null) _take();
      _follow(-notification.overscroll);
    } else if (notification is ScrollEndNotification && _taken != null) {
      _letGo(notification.dragDetails?.primaryVelocity ?? 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final theme = Theme.of(context).bottomSheetTheme;
    final corners = BorderRadius.vertical(
      top: Radius.circular(SakinaShape.of(context).sheet),
    );
    final handle = theme.dragHandleSize ?? const Size(32, 4);
    final tall = widget.route.tall;

    Widget content = Builder(builder: widget.route.builder);
    if (!tall) content = SingleChildScrollView(child: content);

    return GestureDetector(
      // Opaque, so that a tap on bare paper is not a tap beside the sheet.
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onVerticalDragStart: (_) => _take(),
      onVerticalDragUpdate: (details) => _follow(details.delta.dy),
      onVerticalDragEnd: (details) => _letGo(details.velocity.pixelsPerSecond.dy),
      onVerticalDragCancel: () => _letGo(double.negativeInfinity),
      child: _WhileHeld(
        held: widget.route.held,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: corners,
            boxShadow: palette.shadowSheet,
          ),
          child: Material(
            color: palette.paper,
            borderRadius: corners,
            clipBehavior: Clip.antiAlias,
            child: MediaQuery.removeViewInsets(
              context: context,
              removeBottom: true,
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: tall ? MainAxisSize.max : MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (theme.showDragHandle ?? true)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: _Paper.overHandle,
                          bottom: _Paper.underHandle,
                        ),
                        child: Center(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: theme.dragHandleColor ?? palette.switchOff,
                              borderRadius:
                                  BorderRadius.circular(handle.height / 2),
                            ),
                            child: SizedBox.fromSize(size: handle),
                          ),
                        ),
                      )
                    else
                      const SizedBox(height: _Paper.overHandle),
                    Flexible(
                      fit: tall ? FlexFit.tight : FlexFit.loose,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _onScroll,
                        child: ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context).copyWith(
                            physics: const ClampingScrollPhysics(),
                            overscroll: false,
                          ),
                          child: content,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
