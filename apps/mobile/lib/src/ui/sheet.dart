// MOTION: PAGE — a sheet comes up over everything and goes down again.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../still.dart';
import '../theme.dart';
import 'button.dart';
import 'icons.dart';
import 'moving.dart';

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
/// With a [title] the sheet has a head: the title, and a [cross] that closes it.
/// Without the cross one of the [actions] is the way out.
/// [actions] stand at its foot, under one another, and are not scrolled.
///
/// It closes with a tap beside it, with Back, or when it is pulled down.
///
/// On an iPhone a sheet floats, 8 from the edges of the screen, and a [tall]
/// one meets them.
Future<T?> showSakinaSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool tall = false,
  String? title,
  bool cross = true,
  List<Widget> actions = const [],
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _SheetRoute<T>(
      builder: builder,
      tall: tall,
      title: title,
      cross: cross,
      actions: actions,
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
    required this.title,
    required this.cross,
    required this.actions,
    required this.closeLabel,
    required this.themes,
  });

  final WidgetBuilder builder;
  final bool tall;
  final String? title;
  final bool cross;
  final List<Widget> actions;
  final String closeLabel;
  final CapturedThemes themes;

  /// True while the second tap of a double tap would land on the sheet or
  /// beside it.
  final held = ValueNotifier<bool>(true);

  /// On an iPhone: it is too high to float, and meets the edges of the screen as
  /// a [tall] one does.
  final meets = ValueNotifier<bool>(false);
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
    _crossing = Crossing(_place);
  }

  late final Crossing _crossing;
  final _picture = KeptPicture();

  @override
  bool didPop(T? result) {
    if (_place.value > 0) _share = strength / _place.value;
    return super.didPop(result);
  }

  @override
  void dispose() {
    _crossing.dispose();
    _dark.sheets.remove(this);
    _guard?.cancel();
    held.dispose();
    meets.dispose();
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
              color: sakinaDark(context),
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
        child: RouteHere(route: this, child: themes.wrap(_Paper(route: this))),
      );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      _picture.of(
        animation,
        secondaryAnimation,
        child,
        () => OnStatus(
          of: [animation, secondaryAnimation],
          builder: (context) => ListenableBuilder(
            listenable: meets,
            builder: (context, _) =>
                _stands(context, animation, secondaryAnimation, child),
          ),
        ),
      );

  Widget _stands(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final size = MediaQuery.sizeOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final most = math.min(
      size.height * _Paper.mostHeight,
      size.height - keyboard - MediaQuery.viewPaddingOf(context).top,
    );
    final gap = _Paper.gapOf(context, tall: tall || meets.value);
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
            child: Moved.aside(
              on: animation,
              by: (size) => Offset(0, (1 - animation.value) * size.height),
              child: Padding(
                // Goes down with the sheet, so that nothing is left of it.
                padding: EdgeInsets.fromLTRB(gap, 0, gap, gap),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: math.min(size.width - gap * 2, _Paper.mostWidth),
                    maxWidth: size.width >= SakinaLayout.compactWidth
                        ? _Paper.mostWidth
                        : double.infinity,
                    minHeight: tall ? math.max(0, most) : 0,
                    maxHeight: math.max(0, most - gap),
                  ),
                  child: Visibility.maintain(visible: !covered, child: child),
                ),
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

  /// One that floats takes no more of the screen than this.
  static const double floatsTo = .72;

  /// Pulled further than this, it closes.
  static const double far = 80;

  /// Or this far at this speed, in logical pixels a second.
  static const double flickFrom = 24;
  static const double flick = 400;

  /// From the top edge to the handle.
  static const double overHandle = 8;
  static const double underHandle = 12;
  static const double overHandleApple = 6;

  /// Between a sheet that floats and the edges of the screen.
  static double gapOf(BuildContext context, {required bool tall}) =>
      isApple(context) && !tall ? SakinaSpace.x8 : 0;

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

  /// All the way from up to gone.
  double get _height =>
      context.size!.height + _Paper.gapOf(context, tall: _meets);

  bool get _meets => widget.route.tall || widget.route.meets.value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _measure();
  }

  /// Its height is known once it has been laid out, and that is before any of it
  /// is in sight. It can grow while it is open, and does not float again.
  bool _measure() {
    if (_meets || !isApple(context)) return true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _meets) return;
      final most = MediaQuery.sizeOf(context).height * _Paper.floatsTo;
      if (context.size!.height <= most) return;
      setState(() => widget.route.meets.value = true);
    });
    return true;
  }

  bool get _mayPull =>
      widget.route.isCurrent && _place.status != AnimationStatus.reverse;

  void _take() {
    if (!_mayPull) return;
    _taken = (1 - _place.value) * _height;
    _way = 0;
    _place.stop();
  }

  void _follow(double by) {
    final taken = _taken;
    if (taken == null || !_mayPull) return;
    _way += by;
    if (SakinaMotion.reduced(context)) return;
    _place.value = 1 - math.max(0, taken + _way) / _height;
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
    final route = widget.route;
    final tall = route.tall;
    final floats = _Paper.gapOf(context, tall: _meets) > 0;
    final apple = isApple(context);
    final corner = Radius.circular(SakinaShape.of(context).sheet);
    final corners =
        floats ? BorderRadius.all(corner) : BorderRadius.vertical(top: corner);

    Widget content = Builder(builder: route.builder);
    if (!tall) {
      content = SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: SakinaSpace.x8),
        child: content,
      );
    }
    content = NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(
          physics: const ClampingScrollPhysics(),
          overscroll: false,
        ),
        child: content,
      ),
    );

    final handle = SizedBox.fromSize(
      size: apple ? const Size(36, 5) : const Size(32, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: apple ? palette.ink.withValues(alpha: .28) : palette.switchOff,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
    final overHandle = apple ? _Paper.overHandleApple : _Paper.overHandle;
    final title = route.title;

    final body = Column(
      mainAxisSize: tall ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title == null)
          const SizedBox(
            height: _Paper.overHandle + 4 + _Paper.underHandle,
          )
        else
          _Head(title: title, cross: route.cross),
        Flexible(
          fit: tall ? FlexFit.tight : FlexFit.loose,
          child: content,
        ),
        if (route.actions.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(
              SakinaLayout.of(context).gutter,
              SakinaSpace.x8,
              SakinaLayout.of(context).gutter,
              SakinaSpace.x16,
            ),
            child: SakinaFootScope(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: SakinaSpace.x8,
                children: route.actions,
              ),
            ),
          ),
      ],
    );

    final paper = GestureDetector(
      // Opaque, so that a tap on bare paper is not a tap beside the sheet.
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onVerticalDragStart: (_) => _take(),
      onVerticalDragUpdate: (details) => _follow(details.delta.dy),
      onVerticalDragEnd: (details) => _letGo(details.velocity.pixelsPerSecond.dy),
      onVerticalDragCancel: () => _letGo(double.negativeInfinity),
      child: _WhileHeld(
        held: route.held,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: corners,
            boxShadow: palette.shadowSheet,
          ),
          child: Material(
            color: palette.paper,
            // The rim says where it ends at night, when all around is as dark.
            shape: RoundedRectangleBorder(
              borderRadius: corners,
              side: MediaQuery.highContrastOf(context)
                  ? BorderSide(color: palette.ink, width: 2)
                  : floats
                      ? BorderSide(
                          color: palette.ink.withValues(alpha: .16),
                          width: .5,
                        )
                      : BorderSide.none,
            ),
            clipBehavior: Clip.antiAlias,
            child: MediaQuery.removeViewInsets(
              context: context,
              removeBottom: true,
              child: SafeArea(
                top: false,
                // One that floats is over the line of the phone already.
                bottom: !floats,
                left: !floats,
                right: !floats,
                minimum: EdgeInsets.only(bottom: floats ? SakinaSpace.x8 : 0),
                child: Stack(
                  children: [
                    body,
                    Positioned(
                      top: overHandle,
                      left: 0,
                      right: 0,
                      child: Center(child: handle),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) => _measure(),
      child: SizeChangedLayoutNotifier(child: paper),
    );
  }
}

/// The title of a sheet and the cross that closes it.
class _Head extends StatelessWidget {
  const _Head({required this.title, required this.cross});

  final String title;
  final bool cross;

  @override
  Widget build(BuildContext context) {
    final apple = isApple(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: apple ? 56 : 64),
      child: Padding(
        padding: EdgeInsets.only(
          left: SakinaLayout.of(context).gutter,
          // The cross is drawn 30 in 48 on an iPhone: its edge stands where the
          // words of the sheet end.
          right: apple ? SakinaSpace.x8 : SakinaSpace.x4,
          top: apple ? SakinaSpace.x8 : SakinaSpace.x12,
        ),
        child: Row(
          spacing: SakinaSpace.x8,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: SakinaSpace.x8),
                child: Semantics(
                  header: true,
                  namesRoute: true,
                  child: Text(
                    title,
                    style: SakinaType.title
                        .copyWith(color: SakinaPalette.of(context).ink),
                  ),
                ),
              ),
            ),
            if (cross)
              SakinaPlateScope(
                plate: SakinaPlate.round,
                child: SakinaIconButton(
                  icon: SakinaIcons.close,
                  label: L10n.of(context).t('kit.close'),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
