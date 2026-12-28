// MOTION: ENTRANCE — a question appears once, over everything, and stands
// still.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../still.dart';
import '../theme.dart';
import 'button.dart';
import 'moving.dart';

/// Opens a [SakinaDialog] over everything, the tab bar included.
///
/// [builder] returns the dialog. It closes with a tap beside it or with Back,
/// and then gives null.
Future<T?> showSakinaDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _DialogRoute<T>(
      builder: builder,
      apple: isApple(context),
      dark: sakinaDark(context),
      closeLabel: L10n.of(context).t('kit.close'),
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    ),
  );
}

class _DialogRoute<T> extends PopupRoute<T> {
  _DialogRoute({
    required this.builder,
    required this.apple,
    required this.dark,
    required this.closeLabel,
    required this.themes,
  });

  final WidgetBuilder builder;
  final bool apple;
  final Color dark;
  final String closeLabel;
  final CapturedThemes themes;

  late final Crossing _crossing;
  final _picture = KeptPicture();

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => closeLabel;

  @override
  Duration get transitionDuration => SakinaMotion.duration(
        navigator!.context,
        apple ? SakinaMotion.rise : SakinaMotion.quick,
      );

  @override
  Duration get reverseTransitionDuration =>
      SakinaMotion.duration(navigator!.context, SakinaMotion.quick);

  @override
  void install() {
    super.install();
    _crossing = Crossing(controller!);
  }

  @override
  void dispose() {
    _crossing.dispose();
    super.dispose();
  }

  @override
  Widget buildModalBarrier() => RepaintBoundary(
        child: CustomPaint(
          painter: DarkPainter(animation!, dark),
          child: super.buildModalBarrier(),
        ),
      );

  /// The question comes by itself, and nothing around it with it.
  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      _picture.of(animation, secondaryAnimation, child, () => child);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) =>
      Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        child: RouteHere(
          route: this,
          child: themes.wrap(
            _Comes(way: animation, child: Builder(builder: builder)),
          ),
        ),
      );
}

/// How far a question has come, for the piece it stands on.
class _Comes extends InheritedWidget {
  const _Comes({required this.way, required super.child});

  final Animation<double> way;

  @override
  bool updateShouldNotify(_Comes old) => old.way != way;
}

/// A question in the middle of the screen.
///
/// The answers stand under each other, each as wide as the dialog, so that a
/// long word in Tajik or in large letters has the whole width. They stay in
/// view and the words above them scroll, as long as that leaves room for the
/// words; over a keyboard on a small phone everything scrolls together. A bar
/// at the side says that there is more. [actions] are given in the order they
/// are read: what the question is about first, the way out of it last.
class SakinaDialog extends StatelessWidget {
  const SakinaDialog({
    super.key,
    this.title,
    this.content,
    required this.actions,
  });

  final String? title;
  final Widget? content;
  final List<Widget> actions;

  /// The words have at least so many lines when the answers stay in view.
  static const _lines = 6;

  static const double _width = 312;
  static const double _side = 20;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context);
    final free = size.height -
        MediaQuery.viewInsetsOf(context).bottom -
        MediaQuery.viewPaddingOf(context).top;
    final answers = actions.length *
        (scale.scale(SakinaSpace.x24) + SakinaSpace.x24 + SakinaSpace.x8);
    final together = free - answers - SakinaSpace.x24 * 4 <
        scale.scale(SakinaSpace.x24) * _lines;

    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final answersOf = SakinaPlateScope(
      plate: SakinaPlate.round,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SakinaSpace.x8,
        children: actions,
      ),
    );
    final words = [
      if (title != null)
        Semantics(
          namesRoute: !apple,
          container: true,
          child: Text(
            title!,
            style: SakinaType.title.copyWith(color: palette.ink),
          ),
        ),
      if (title != null && content != null) const SizedBox(height: SakinaSpace.x8),
      if (content != null)
        DefaultTextStyle.merge(
          style: SakinaType.body.copyWith(color: palette.ink),
          child: content!,
        ),
    ];

    // Its edges stand as far from its words however large those are.
    final list = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              _side,
              SakinaSpace.x24,
              _side,
              together ? SakinaSpace.x16 : 0,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...words,
                if (together) ...[
                  const SizedBox(height: SakinaSpace.x24),
                  answersOf,
                ],
              ],
            ),
          ),
        ),
        if (!together)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              _side,
              SakinaSpace.x24,
              _side,
              SakinaSpace.x16,
            ),
            child: answersOf,
          ),
      ],
    );

    final corners = BorderRadius.circular(SakinaShape.of(context).dialog);
    Widget piece = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: palette.shadowMenu,
      ),
      child: Material(
      color: palette.paper,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: corners,
        // On an iPhone its edge is seen on the dark.
        side: apple
            ? BorderSide(color: palette.ink.withValues(alpha: .16), width: .5)
            : BorderSide.none,
      ),
      child: list,
      ),
    );
    final way =
        context.dependOnInheritedWidgetOfExactType<_Comes>()?.way;
    if (way != null) {
      final come = way.drive(CurveTween(curve: SakinaMotion.settle));
      // Only the piece grows stronger, and not the screen it stands on.
      piece = FadeTransition(opacity: come, child: RepaintBoundary(child: piece));
      if (apple && !SakinaMotion.reduced(context)) {
        // On an iPhone it comes a little towards the person as it does.
        piece = Moved.scaled(
          by: come.drive(Tween<double>(begin: .96, end: 1)),
          child: piece,
        );
      }
    }

    final edges = MediaQuery.viewPaddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final least = together ? SakinaSpace.x8 : SakinaSpace.x24;
    // In the middle of the screen, and with a keyboard of what is left over it.
    final over = math.max(least, edges.top);
    final under = keyboard > 0
        ? keyboard + least
        : math.max(together ? least + edges.bottom : over, edges.bottom);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        SakinaSpace.x24 + edges.left,
        over,
        SakinaSpace.x24 + edges.right,
        under,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _width),
          child: SizedBox(
            width: double.infinity,
            child: ScrollConfiguration(
              behavior: const _ShowsMore(),
              child: MediaQuery.removeViewInsets(
                context: context,
                removeBottom: true,
                child: piece,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A bar that is there for as long as there is more than can be seen.
class _ShowsMore extends MaterialScrollBehavior {
  const _ShowsMore();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      details.controller == null ||
              axisDirectionToAxis(details.direction) == Axis.horizontal
          ? child
          : Scrollbar(
              controller: details.controller,
              thumbVisibility: true,
              child: child,
            );
}
