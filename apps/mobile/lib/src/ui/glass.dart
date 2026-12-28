import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart';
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

/// What is under it lies over a photo, a video or the camera, which are on black
/// in every theme: glass is darker there and its rim is light.
class SakinaOnPicture extends InheritedWidget {
  const SakinaOnPicture({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SakinaOnPicture>() != null;

  @override
  bool updateShouldNotify(SakinaOnPicture old) => false;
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

  /// What a piece of glass lays on the page under it, on an iPhone.
  static List<BoxShadow> shadowsOf(SakinaPalette palette, {required bool dark}) => [
        BoxShadow(
          color: palette.viewer.withValues(alpha: dark ? .40 : .14),
          offset: const Offset(0, 6),
          blurRadius: 20,
        ),
        if (!dark)
          BoxShadow(
            color: palette.viewer.withValues(alpha: .08),
            offset: const Offset(0, 1),
            blurRadius: 3,
          ),
      ];

  final Widget child;
  final BorderRadius borderRadius;

  /// A menu is thicker than a bar: it hides more of what is under it.
  final bool menu;

  static const double _rim = .5;
  static const double _plainRim = 1;

  /// The faintest words that may stand on small glass, with a page passing under
  /// it. Off an iPhone there is no glass, and they are as quiet as elsewhere.
  static Color quiet(BuildContext context) {
    final palette = SakinaPalette.of(context);
    return isApple(context) ? palette.ink.withValues(alpha: .84) : palette.ink2;
  }

  /// The edge of glass, in the colours of what it stands on.
  static Border rimOf(BuildContext context) {
    final palette = SakinaPalette.of(context);
    if (SakinaOnPicture.of(context)) {
      return Border.all(color: palette.onViewer.withValues(alpha: .18), width: _rim);
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Border.all(
      color: palette.ink.withValues(alpha: dark ? .16 : .10),
      width: _rim,
    );
  }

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

        final onPicture = SakinaOnPicture.of(context);
        final tone = onPicture ? palette.chip : palette.menu;
        final rim =
            plain ? Border.all(color: palette.ink, width: _plainRim) : rimOf(context);

        final Widget surface;
        switch (look) {
          case GlassLook.solid:
            surface = DecoratedBox(
              decoration: BoxDecoration(
                color: plain ? palette.ground : tone,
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
                    color: tone.withValues(alpha: onPicture ? .66 : opacity),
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
        return CustomPaint(
          painter: GlassShadow(
            shadows: [
              if (apple && !plain) ...shadowsOf(palette, dark: dark),
            ],
            borderRadius: borderRadius,
            under: look == GlassLook.solid,
          ),
          child: surface,
        );
      },
    );
  }
}

/// The shadow of a surface that lies over a page.
class GlassShadow extends CustomPainter {
  const GlassShadow({
    required this.shadows,
    required this.borderRadius,
    required this.under,
  });

  final List<BoxShadow> shadows;
  final BorderRadius borderRadius;

  /// The surface hides what is under it, and the shadow may lie there. Where
  /// the page shows through, the shadow ends at the surface's own edge and does
  /// not darken it.
  final bool under;

  @override
  void paint(Canvas canvas, Size size) {
    if (shadows.isEmpty) return;
    final shape = borderRadius.toRRect(Offset.zero & size);
    if (!under) {
      canvas.save();
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect((Offset.zero & size).inflate(64))
          ..addRRect(shape),
      );
    }
    for (final shadow in shadows) {
      canvas.drawRRect(shape.shift(shadow.offset), shadow.toPaint());
    }
    if (!under) canvas.restore();
  }

  @override
  bool shouldRepaint(GlassShadow old) =>
      !listEquals(old.shadows, shadows) ||
      old.borderRadius != borderRadius ||
      old.under != under;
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
