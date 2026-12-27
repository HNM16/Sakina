import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../layout.dart';
import '../phone.dart';
import '../theme.dart';

/// What a bar, a menu or anything else that lies over a page is made of.
enum GlassLook {
  /// A plain tone. The default.
  solid,

  /// What is underneath shows through, out of focus.
  blur,

  /// Glass that bends what is underneath. Drawn as [blur] until its shader
  /// exists.
  glass,
}

/// Chooses the look for everything under it. Without one the look is solid.
class SakinaGlassLook extends InheritedWidget {
  const SakinaGlassLook({
    super.key,
    required this.look,
    required super.child,
  });

  final GlassLook look;

  static GlassLook of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SakinaGlassLook>()?.look ??
      GlassLook.solid;

  @override
  bool updateShouldNotify(SakinaGlassLook oldWidget) => look != oldWidget.look;
}

/// A surface that lies over a page: a bar or a menu.
///
/// On iPhone it is solid, blurred or glass as [SakinaGlassLook] says. Android
/// always has it solid, without a shadow. With high contrast, or with less
/// transparency asked for, it is the ground with an edge of 1 in ink.
class SakinaGlass extends StatelessWidget {
  const SakinaGlass({
    super.key,
    required this.child,
    this.borderRadius = BorderRadius.zero,
    this.menu = false,
  });

  final Widget child;
  final BorderRadius borderRadius;

  /// A menu is thicker than a bar: it hides more of what is under it.
  final bool menu;

  static const double _rim = .5;
  static const double _plainRim = 1;

  @override
  Widget build(BuildContext context) {
    final apple = isApple(context);
    final asked = apple ? SakinaGlassLook.of(context) : GlassLook.solid;
    final highContrast = MediaQuery.highContrastOf(context);

    return ValueListenableBuilder<bool>(
      valueListenable: _LessTransparency.instance.value,
      // Material, so that a finger's ripple or tone shows on the surface.
      child: Material(type: MaterialType.transparency, child: child),
      builder: (context, lessTransparency, content) {
        final palette = SakinaPalette.of(context);
        final dark = Theme.of(context).brightness == Brightness.dark;
        final plain = highContrast || lessTransparency;
        final look = plain ? GlassLook.solid : asked;

        final rim = plain
            ? Border.all(color: palette.ink, width: _plainRim)
            : Border.all(
                color: palette.ink.withValues(alpha: .16),
                width: _rim,
              );

        final Widget surface;
        switch (look) {
          case GlassLook.solid:
            surface = DecoratedBox(
              decoration: BoxDecoration(
                color: plain ? palette.ground : palette.menu,
                border: rim,
                borderRadius: borderRadius,
              ),
              child: content,
            );
          // The shader of `glass` goes here, as a case of its own.
          case GlassLook.blur:
          case GlassLook.glass:
            final sigma = menu ? 30.0 : 18.0;
            // How much of the tone lies over the blur, as kit/ios has it.
            final opacity = menu ? (dark ? .92 : .86) : (dark ? .80 : .70);
            surface = ClipRRect(
              borderRadius: borderRadius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.menu.withValues(alpha: opacity),
                    border: rim,
                    borderRadius: borderRadius,
                  ),
                  child: content,
                ),
              ),
            );
        }

        // Always one box around the surface, so that a change of setting does
        // not rebuild what stands on it from nothing.
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: borderRadius,
            boxShadow: [
              if (apple && !plain)
                BoxShadow(
                  color: palette.viewer.withValues(alpha: dark ? .40 : .14),
                  offset: const Offset(0, 6),
                  blurRadius: 20,
                  // Outside the surface only, so that it does not darken what
                  // shows through.
                  blurStyle: BlurStyle.outer,
                ),
            ],
          ),
          child: surface,
        );
      },
    );
  }
}

/// Whether less transparency was asked for on the phone. Asked once, and again
/// each time the app comes back, since the setting is changed outside it.
class _LessTransparency with WidgetsBindingObserver {
  _LessTransparency() {
    WidgetsBinding.instance.addObserver(this);
    _ask();
  }

  static _LessTransparency? _instance;
  static _LessTransparency get instance => _instance ??= _LessTransparency();

  final value = ValueNotifier<bool>(false);

  Future<void> _ask() async {
    value.value = await Phone.reduceTransparency();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _ask();
  }
}
