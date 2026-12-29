import 'dart:math' as math;

import 'package:flutter/cupertino.dart'
    show CupertinoTextThemeData, NoDefaultCupertinoThemeData;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'layout.dart';
import 'motion.dart';
import 'ui/themes/day_theme.dart' show dayPalette;
import 'ui/themes/night_theme.dart' show nightPalette;

/// Sakina's visual identity: black and white, one typeface, tone and space
/// instead of outlines.
///
/// The values are the ones of the approved design,
/// `docs/design/app/kit/tokens.css`, and `tools/design-check.mjs` compares the
/// two. Each theme's values stand in its own file in `ui/themes/`; this file
/// holds what every theme shares.

/// The colours of one theme, one field for each token of the approved design.
@immutable
class SakinaPalette extends ThemeExtension<SakinaPalette> {
  const SakinaPalette({
    required this.ground,
    required this.bar,
    required this.raised,
    required this.pressed,
    required this.chat,
    required this.paper,
    required this.menu,
    required this.menuPressed,
    required this.ink,
    required this.ink2,
    required this.inkOff,
    required this.mountain,
    required this.accent,
    required this.onAccent,
    required this.accentPressed,
    required this.accentInk,
    required this.saffron,
    required this.loss,
    required this.lossInk,
    required this.mine,
    required this.mineInk,
    required this.mineInk2,
    required this.mineIn,
    required this.mineTrack,
    required this.theirs,
    required this.theirsInk2,
    required this.theirsIn,
    required this.theirsTrack,
    required this.field,
    required this.fieldBar,
    required this.badgeQuiet,
    required this.onBadgeQuiet,
    required this.switchOff,
    required this.snack,
    required this.onSnack,
    required this.snackAction,
    required this.btn,
    required this.btnPressed,
    required this.scrim,
    required this.viewer,
    required this.onViewer,
    required this.chip,
    required this.onChip,
    required this.pageDim,
    required this.glazes,
    required this.shadowMenu,
    required this.shadowSheet,
  });

  /// Behind a screen, and behind the list of chats.
  final Color ground;

  /// The header and the tab bar.
  final Color bar;

  /// A step up from the ground: a row under a finger, a banner, a card.
  final Color raised;

  /// Two steps up: a control under a finger, a divider.
  final Color pressed;

  /// Behind an open conversation.
  final Color chat;

  /// Sheets and dialogs.
  final Color paper;

  final Color menu;
  final Color menuPressed;

  /// Words.
  final Color ink;

  /// Secondary words.
  final Color ink2;

  /// Words of a control that cannot be used now.
  final Color inkOff;

  final Color mountain;

  /// The one accent: what can be acted on.
  final Color accent;
  final Color onAccent;
  final Color accentPressed;
  final Color accentInk;

  /// Rare warmth. For marks, not for small words.
  final Color saffron;

  /// Something lost or destroyed: [loss] for edges, [lossInk] for words.
  final Color loss;
  final Color lossInk;

  /// A message of one's own, and what stands inside it.
  final Color mine;
  final Color mineInk;
  final Color mineInk2;
  final Color mineIn;
  final Color mineTrack;

  /// Someone else's message. Its words are [ink].
  final Color theirs;
  final Color theirsInk2;
  final Color theirsIn;
  final Color theirsTrack;

  final Color field;
  final Color fieldBar;
  final Color badgeQuiet;
  final Color onBadgeQuiet;
  final Color switchOff;
  final Color snack;
  final Color onSnack;
  final Color snackAction;

  /// A plain button.
  final Color btn;
  final Color btnPressed;

  /// The dark behind a sheet or a dialog.
  final Color scrim;

  /// Behind a photo or a video, full screen, and what stands on it. The same in
  /// every theme.
  final Color viewer;
  final Color onViewer;

  /// The small label that lies on a picture.
  final Color chip;
  final Color onChip;

  /// The dark over the page underneath while a page slides over it.
  final Color pageDim;

  /// The colours of a picture with initials.
  final List<SakinaGlaze> glazes;

  final List<BoxShadow> shadowMenu;
  final List<BoxShadow> shadowSheet;

  /// The names screens already use.
  Color get bubbleMine => mine;
  Color get bubbleTheirs => theirs;
  Color get muted => ink2;
  Color get anor => lossInk;
  Color get line => pressed;
  Color get mediaGround => raised;
  Color get mediaChrome => onViewer;

  static const night = nightPalette;
  static const day = dayPalette;

  static SakinaPalette of(BuildContext context) =>
      Theme.of(context).extension<SakinaPalette>() ?? night;

  @override
  SakinaPalette copyWith({
    Color? ground,
    Color? bar,
    Color? raised,
    Color? pressed,
    Color? chat,
    Color? paper,
    Color? menu,
    Color? menuPressed,
    Color? ink,
    Color? ink2,
    Color? inkOff,
    Color? mountain,
    Color? accent,
    Color? onAccent,
    Color? accentPressed,
    Color? accentInk,
    Color? saffron,
    Color? loss,
    Color? lossInk,
    Color? mine,
    Color? mineInk,
    Color? mineInk2,
    Color? mineIn,
    Color? mineTrack,
    Color? theirs,
    Color? theirsInk2,
    Color? theirsIn,
    Color? theirsTrack,
    Color? field,
    Color? fieldBar,
    Color? badgeQuiet,
    Color? onBadgeQuiet,
    Color? switchOff,
    Color? snack,
    Color? onSnack,
    Color? snackAction,
    Color? btn,
    Color? btnPressed,
    Color? scrim,
    Color? viewer,
    Color? onViewer,
    Color? chip,
    Color? onChip,
    Color? pageDim,
    List<SakinaGlaze>? glazes,
    List<BoxShadow>? shadowMenu,
    List<BoxShadow>? shadowSheet,
    Color? bubbleMine,
    Color? bubbleTheirs,
    Color? muted,
    Color? anor,
    Color? line,
    Color? mediaGround,
    Color? mediaChrome,
  }) {
    return SakinaPalette(
      ground: ground ?? this.ground,
      bar: bar ?? this.bar,
      raised: raised ?? mediaGround ?? this.raised,
      pressed: pressed ?? line ?? this.pressed,
      chat: chat ?? this.chat,
      paper: paper ?? this.paper,
      menu: menu ?? this.menu,
      menuPressed: menuPressed ?? this.menuPressed,
      ink: ink ?? this.ink,
      ink2: ink2 ?? muted ?? this.ink2,
      inkOff: inkOff ?? this.inkOff,
      mountain: mountain ?? this.mountain,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentPressed: accentPressed ?? this.accentPressed,
      accentInk: accentInk ?? this.accentInk,
      saffron: saffron ?? this.saffron,
      loss: loss ?? this.loss,
      lossInk: lossInk ?? anor ?? this.lossInk,
      mine: mine ?? bubbleMine ?? this.mine,
      mineInk: mineInk ?? this.mineInk,
      mineInk2: mineInk2 ?? this.mineInk2,
      mineIn: mineIn ?? this.mineIn,
      mineTrack: mineTrack ?? this.mineTrack,
      theirs: theirs ?? bubbleTheirs ?? this.theirs,
      theirsInk2: theirsInk2 ?? this.theirsInk2,
      theirsIn: theirsIn ?? this.theirsIn,
      theirsTrack: theirsTrack ?? this.theirsTrack,
      field: field ?? this.field,
      fieldBar: fieldBar ?? this.fieldBar,
      badgeQuiet: badgeQuiet ?? this.badgeQuiet,
      onBadgeQuiet: onBadgeQuiet ?? this.onBadgeQuiet,
      switchOff: switchOff ?? this.switchOff,
      snack: snack ?? this.snack,
      onSnack: onSnack ?? this.onSnack,
      snackAction: snackAction ?? this.snackAction,
      btn: btn ?? this.btn,
      btnPressed: btnPressed ?? this.btnPressed,
      scrim: scrim ?? this.scrim,
      viewer: viewer ?? this.viewer,
      onViewer: onViewer ?? mediaChrome ?? this.onViewer,
      chip: chip ?? this.chip,
      onChip: onChip ?? this.onChip,
      pageDim: pageDim ?? this.pageDim,
      glazes: glazes ?? this.glazes,
      shadowMenu: shadowMenu ?? this.shadowMenu,
      shadowSheet: shadowSheet ?? this.shadowSheet,
    );
  }

  @override
  SakinaPalette lerp(SakinaPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return SakinaPalette(
      ground: mix(ground, other.ground),
      bar: mix(bar, other.bar),
      raised: mix(raised, other.raised),
      pressed: mix(pressed, other.pressed),
      chat: mix(chat, other.chat),
      paper: mix(paper, other.paper),
      menu: mix(menu, other.menu),
      menuPressed: mix(menuPressed, other.menuPressed),
      ink: mix(ink, other.ink),
      ink2: mix(ink2, other.ink2),
      inkOff: mix(inkOff, other.inkOff),
      mountain: mix(mountain, other.mountain),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentPressed: mix(accentPressed, other.accentPressed),
      accentInk: mix(accentInk, other.accentInk),
      saffron: mix(saffron, other.saffron),
      loss: mix(loss, other.loss),
      lossInk: mix(lossInk, other.lossInk),
      mine: mix(mine, other.mine),
      mineInk: mix(mineInk, other.mineInk),
      mineInk2: mix(mineInk2, other.mineInk2),
      mineIn: mix(mineIn, other.mineIn),
      mineTrack: mix(mineTrack, other.mineTrack),
      theirs: mix(theirs, other.theirs),
      theirsInk2: mix(theirsInk2, other.theirsInk2),
      theirsIn: mix(theirsIn, other.theirsIn),
      theirsTrack: mix(theirsTrack, other.theirsTrack),
      field: mix(field, other.field),
      fieldBar: mix(fieldBar, other.fieldBar),
      badgeQuiet: mix(badgeQuiet, other.badgeQuiet),
      onBadgeQuiet: mix(onBadgeQuiet, other.onBadgeQuiet),
      switchOff: mix(switchOff, other.switchOff),
      snack: mix(snack, other.snack),
      onSnack: mix(onSnack, other.onSnack),
      snackAction: mix(snackAction, other.snackAction),
      btn: mix(btn, other.btn),
      btnPressed: mix(btnPressed, other.btnPressed),
      scrim: mix(scrim, other.scrim),
      viewer: mix(viewer, other.viewer),
      onViewer: mix(onViewer, other.onViewer),
      chip: mix(chip, other.chip),
      onChip: mix(onChip, other.onChip),
      pageDim: mix(pageDim, other.pageDim),
      glazes: [
        for (var i = 0; i < glazes.length; i++)
          SakinaGlaze(
            glazes[i].name,
            mix(glazes[i].ground, other.glazes[i].ground),
            mix(glazes[i].ink, other.glazes[i].ink),
          ),
      ],
      shadowMenu: BoxShadow.lerpList(shadowMenu, other.shadowMenu, t)!,
      shadowSheet: BoxShadow.lerpList(shadowSheet, other.shadowSheet, t)!,
    );
  }
}

/// A colour for a picture with initials, and the colour of the initials.
@immutable
class SakinaGlaze {
  const SakinaGlaze(this.name, this.ground, this.ink);

  final String name;
  final Color ground;
  final Color ink;

  static final _words = Expando<Map<SakinaGlaze, Color>>();

  /// The same colour as words in a message of [palette]: of the hue of
  /// [ground], and lighter or darker than it by as little as makes the words
  /// 4.5 to 1 on the message, on a quotation in it and on the page behind it.
  Color words(SakinaPalette palette) => (_words[palette] ??= {})[this] ??= () {
        final grounds = [palette.theirs, palette.theirsIn, palette.raised];
        final dark = palette.theirs.computeLuminance() < .18;
        var words = HSLColor.fromColor(ground);
        while (grounds.any((g) => contrastOf(words.toColor(), g) < 4.5)) {
          final next = words.lightness + (dark ? .01 : -.01);
          if (next < 0 || next > 1) break;
          words = words.withLightness(next);
        }
        return words.toColor();
      }();
}

/// The dark over a page while a sheet, a question or a menu lies over it. An
/// iPhone has less of it by day.
Color sakinaDark(BuildContext context) {
  final palette = SakinaPalette.of(context);
  if (!isApple(context)) return palette.scrim;
  final night = Theme.of(context).brightness == Brightness.dark;
  return palette.viewer.withValues(alpha: night ? .48 : .26);
}

/// How far two colours stand apart, 1 to 21, as WCAG counts it.
double contrastOf(Color one, Color other) {
  final a = one.computeLuminance() + .05;
  final b = other.computeLuminance() + .05;
  return a > b ? a / b : b / a;
}

/// The colours of the drawn pictures. The same in every theme.
abstract final class SakinaPictures {
  static const Color pic1 = Color(0xFF2B3F63);
  static const Color pic2 = Color(0xFFE4DCCB);
  static const Color pic3 = Color(0xFFD79A45);
  static const Color pic4 = Color(0xFFE9BE74);
  static const Color pic5 = Color(0xFFBF8234);
  static const Color pic6 = Color(0xFFD9A85C);
  static const Color pic7 = Color(0xFF9A6224);
  static const Color picLand = Color(0xFFD9DED6);
  static const Color picWater = Color(0xFF9CCFDA);
  static const Color picRoad = Color(0xFFFFFFFF);
  static const Color picMark = Color(0xFFB23B36);
  static const Color picRed = Color(0xFFC9362C);
  static const Color picRedDeep = Color(0xFF99251F);
  static const Color picLeaf = Color(0xFF5E8C47);
  static const Color picLeafDeep = Color(0xFF3B6737);
  static const Color picSky = Color(0xFFA8D2DF);
  static const Color picSnow = Color(0xFFF4F7FB);
  static const Color picRockFar = Color(0xFF7C98B5);
  static const Color picRock = Color(0xFF476083);
  static const Color picRockDeep = Color(0xFF2E4466);
  static const Color picLake = Color(0xFF1D7F91);
  static const Color picLakeDeep = Color(0xFF196B7F);
  static const Color picCobalt = Color(0xFF22468F);
  static const Color picCobaltDeep = Color(0xFF162F66);
  static const Color picPorcelain = Color(0xFFF3EFE4);
}

/// The nine text styles of the design. Without colour; the family comes from
/// the theme.
///
/// Every field Material would otherwise fill in is stated, so that no size or
/// spacing of Material's own reaches a screen.
abstract final class SakinaType {
  /// The title of a screen.
  static const TextStyle large = TextStyle(
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// A code being typed in. 0.08em between the digits.
  static const TextStyle code = TextStyle(
    fontSize: 28,
    height: 36 / 28,
    fontWeight: FontWeight.w500,
    letterSpacing: 2.24,
    fontFeatures: [FontFeature.tabularFigures()],
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// The title of a header, a sheet or a dialog.
  static const TextStyle title = TextStyle(
    fontSize: 20,
    height: 26 / 20,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// A name in a list.
  static const TextStyle row = TextStyle(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Running text and messages.
  static const TextStyle body = TextStyle(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// The label of a field or a group.
  static const TextStyle label = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// A second line.
  static const TextStyle sub = TextStyle(
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Times, counts and sizes, with figures of one width.
  static const TextStyle num = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    fontFeatures: [FontFeature.tabularFigures()],
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Under an icon in the tab bar. The current tab is w600.
  static const TextStyle tab = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    textBaseline: TextBaseline.alphabetic,
    leadingDistribution: TextLeadingDistribution.even,
  );
}

/// The six steps of space.
abstract final class SakinaSpace {
  static const double x4 = 4;
  static const double x8 = 8;
  static const double x12 = 12;
  static const double x16 = 16;
  static const double x24 = 24;
  static const double x40 = 40;
}

/// Corners, by platform.
@immutable
class SakinaShape {
  const SakinaShape.android() : _apple = false;
  const SakinaShape.apple() : _apple = true;

  final bool _apple;

  static SakinaShape of(BuildContext context) => isApple(context)
      ? const SakinaShape.apple()
      : const SakinaShape.android();

  double get bubble => 18;

  /// The one corner of a bubble that points at its writer.
  double get tail => 6;

  /// Buttons, fields, menus and notices.
  double get control => _apple ? 14 : 16;

  double get sheet => _apple ? 34 : 28;
  double get dialog => _apple ? 30 : 28;

  /// What opens over a page out of the thing that was pressed.
  double get menu => _apple ? 26 : 16;

  /// A notice over a page.
  double get snack => _apple ? 22 : 16;

  /// A control under a finger; 12 when it is taller than 56.
  double get held => 8;

  /// The corner of a room's picture, for its [side].
  static double room(double side) => side * .30;
}

abstract final class SakinaTheme {
  /// IBM Plex Sans, bundled with the app rather than borrowed from the phone,
  /// so that every phone shows the same letters and has the six of Tajik.
  ///
  /// See assets/fonts/ and tools/build-fonts.mjs.
  static const fontFamily = 'IBM Plex Sans';

  /// For anything outside the bundled subset — emoji, CJK, Perso-Arabic — the
  /// platform still answers.
  static const fontFallback = <String>['Roboto', 'Noto Sans'];

  static ThemeData night({TargetPlatform? platform}) => build(
        brightness: Brightness.dark,
        palette: SakinaPalette.night,
        platform: platform,
      );

  static ThemeData day({TargetPlatform? platform}) => build(
        brightness: Brightness.light,
        palette: SakinaPalette.day,
        platform: platform,
      );

  /// Assembles a [ThemeData] from a theme's palette.
  ///
  /// Every theme goes through here, so a theme decides its colours and nothing
  /// else: type, shapes and the parts of every control are the same in all of
  /// them.
  ///
  /// Corners, sizes and what a finger does differ between iPhone and Android,
  /// so the theme is assembled for one [platform]: the phone's own unless a
  /// test or a tool names another.
  static ThemeData build({
    required Brightness brightness,
    required SakinaPalette palette,
    TargetPlatform? platform,
  }) {
    final p = palette;
    final target = platform ?? defaultTargetPlatform;
    final apple =
        target == TargetPlatform.iOS || target == TargetPlatform.macOS;
    final shape = apple
        ? const SakinaShape.apple()
        : const SakinaShape.android();
    final dark = brightness == Brightness.dark;
    const clear = Colors.transparent;

    TextStyle style(TextStyle base, Color color) => base.copyWith(
          color: color,
          fontFamily: fontFamily,
          fontFamilyFallback: fontFallback,
        );

    TextTheme words(Color color) => TextTheme(
          displayLarge: style(SakinaType.large, color),
          displayMedium: style(SakinaType.large, color),
          displaySmall: style(SakinaType.large, color),
          headlineLarge: style(SakinaType.large, color),
          headlineMedium: style(SakinaType.large, color),
          headlineSmall: style(SakinaType.large, color),
          titleLarge: style(SakinaType.title, color),
          titleMedium: style(SakinaType.row, color),
          titleSmall: style(SakinaType.label, color),
          bodyLarge: style(SakinaType.body, color),
          bodyMedium: style(SakinaType.body, color),
          bodySmall: style(SakinaType.sub, color),
          labelLarge: style(SakinaType.label, color),
          labelMedium: style(SakinaType.label, color),
          labelSmall: style(SakinaType.num, color),
        );

    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      primaryContainer: p.raised,
      onPrimaryContainer: p.ink,
      primaryFixed: p.accent,
      primaryFixedDim: p.accentPressed,
      onPrimaryFixed: p.onAccent,
      onPrimaryFixedVariant: p.onAccent,
      secondary: p.ink2,
      onSecondary: p.ground,
      secondaryContainer: p.pressed,
      onSecondaryContainer: p.ink,
      secondaryFixed: p.pressed,
      secondaryFixedDim: p.raised,
      onSecondaryFixed: p.ink,
      onSecondaryFixedVariant: p.ink,
      tertiary: p.saffron,
      onTertiary: p.chip,
      tertiaryContainer: p.raised,
      onTertiaryContainer: p.ink,
      tertiaryFixed: p.saffron,
      tertiaryFixedDim: p.saffron,
      onTertiaryFixed: p.chip,
      onTertiaryFixedVariant: p.chip,
      error: p.lossInk,
      onError: p.ground,
      errorContainer: p.raised,
      onErrorContainer: p.lossInk,
      surface: p.ground,
      onSurface: p.ink,
      surfaceDim: p.raised,
      surfaceBright: p.paper,
      surfaceContainerLowest: p.ground,
      surfaceContainerLow: p.paper,
      surfaceContainer: p.bar,
      surfaceContainerHigh: p.raised,
      surfaceContainerHighest: p.pressed,
      onSurfaceVariant: p.ink2,
      outline: p.switchOff,
      outlineVariant: p.pressed,
      shadow: p.viewer,
      scrim: p.scrim,
      inverseSurface: p.snack,
      onInverseSurface: p.onSnack,
      inversePrimary: p.snackAction,
      surfaceTint: clear,
    );

    // A finger: Android draws a ripple in `pressed`, iPhone holds a tone.
    final splash =
        apple ? NoSplash.splashFactory : InkRipple.splashFactory;
    final held = apple ? p.raised : p.pressed;

    OutlinedBorder corner(double radius) =>
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));

    final control = corner(shape.control);

    // Buttons. The held state is a change of the button's own tone, and the
    // ring for a keyboard is drawn by SakinaFocusRing.
    ButtonStyle button({
      required Color background,
      required Color backgroundHeld,
      required Color foreground,
      required Color backgroundOff,
      Color? overlay,
    }) =>
        ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return backgroundOff;
            if (states.contains(WidgetState.pressed)) return backgroundHeld;
            return background;
          }),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.inkOff
                : foreground,
          ),
          iconColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.inkOff
                : foreground,
          ),
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? overlay ?? clear
                : clear,
          ),
          shadowColor: const WidgetStatePropertyAll(clear),
          surfaceTintColor: const WidgetStatePropertyAll(clear),
          elevation: const WidgetStatePropertyAll(0),
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: WidgetStatePropertyAll(control),
          // A height and never a width: a button that should fill its row says
          // so where it stands.
          minimumSize: const WidgetStatePropertyAll(
            Size(64, SakinaLayout.tapTarget),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
          textStyle: WidgetStatePropertyAll(style(SakinaType.label, foreground)),
          // Words that take a second line stand in the middle, as one line does.
          foregroundBuilder: (context, states, child) => DefaultTextStyle.merge(
            textAlign: TextAlign.center,
            child: child ?? const SizedBox.shrink(),
          ),
          tapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
          splashFactory: splash,
        );

    final filled = button(
      background: p.accent,
      backgroundHeld: p.accentPressed,
      foreground: p.onAccent,
      backgroundOff: p.raised,
    );
    final plain = button(
      background: p.btn,
      backgroundHeld: p.btnPressed,
      foreground: p.ink,
      backgroundOff: p.raised,
    );
    final text = button(
      background: clear,
      backgroundHeld: apple ? p.raised : clear,
      foreground: p.accentInk,
      backgroundOff: clear,
      overlay: apple ? null : p.pressed,
    );

    WidgetStateProperty<Color?> overlay() =>
        WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) return held;
          if (states.contains(WidgetState.hovered)) return p.raised;
          return clear;
        });

    OutlineInputBorder fieldEdge([Color? color]) => SakinaFieldBorder(
          borderRadius: BorderRadius.circular(shape.control),
          borderSide: color == null
              ? BorderSide.none
              : BorderSide(color: color, width: 2),
        );

    final menuShape = control;
    final menuShadow = p.shadowMenu.first.color;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      platform: target,
      colorScheme: scheme,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFallback,
      extensions: [p],
      textTheme: words(p.ink),
      primaryTextTheme: words(p.onAccent),
      iconTheme: IconThemeData(color: p.ink, size: 24),
      primaryIconTheme: IconThemeData(color: p.onAccent, size: 24),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,

      scaffoldBackgroundColor: p.ground,
      canvasColor: p.ground,
      cardColor: p.raised,
      primaryColor: p.accent,
      primaryColorDark: p.accentPressed,
      primaryColorLight: p.raised,
      secondaryHeaderColor: p.raised,
      unselectedWidgetColor: p.switchOff,
      disabledColor: p.inkOff,
      dividerColor: p.pressed,
      hintColor: p.ink2,
      shadowColor: p.viewer,
      splashColor: apple ? clear : p.pressed,
      highlightColor: apple ? p.raised : clear,
      hoverColor: p.raised,
      focusColor: p.raised,
      splashFactory: splash,

      dividerTheme: DividerThemeData(color: p.pressed, thickness: 1, space: 1),

      appBarTheme: AppBarThemeData(
        toolbarHeight:
            apple ? SakinaLayout.barHeight : SakinaLayout.tallBarHeight,
        // On Android the bar takes its own tone once something is under it.
        backgroundColor: apple
            ? p.ground
            : WidgetStateColor.resolveWith(
                (states) => states.contains(WidgetState.scrolledUnder)
                    ? p.bar
                    : p.ground,
              ),
        foregroundColor: p.ink,
        surfaceTintColor: clear,
        shadowColor: clear,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: const Border(),
        // The opacity makes these differ from Material's own, which is what
        // has the header give its buttons this ink.
        iconTheme: IconThemeData(color: p.ink, size: 24, opacity: 1),
        actionsIconTheme: IconThemeData(color: p.ink, size: 24, opacity: 1),
        centerTitle: apple,
        titleSpacing: SakinaSpace.x16,
        titleTextStyle: style(apple ? SakinaType.row : SakinaType.title, p.ink),
        toolbarTextStyle: style(SakinaType.body, p.ink),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: clear,
          statusBarBrightness: brightness,
          statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          systemNavigationBarColor: p.ground,
          systemNavigationBarDividerColor: clear,
          systemNavigationBarIconBrightness:
              dark ? Brightness.light : Brightness.dark,
        ),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.paper,
        modalBackgroundColor: p.paper,
        modalBarrierColor: p.scrim,
        surfaceTintColor: clear,
        shadowColor: clear,
        elevation: 0,
        modalElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(shape.sheet),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        showDragHandle: true,
        dragHandleColor: p.switchOff,
        dragHandleSize: apple ? const Size(36, 5) : const Size(32, 4),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: p.paper,
        surfaceTintColor: clear,
        shadowColor: p.shadowSheet.first.color,
        elevation: 0,
        barrierColor: p.scrim,
        iconColor: p.accent,
        shape: corner(shape.dialog),
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 312),
        insetPadding: const EdgeInsets.all(SakinaSpace.x24),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        titleTextStyle: style(SakinaType.title, p.ink),
        contentTextStyle: style(SakinaType.body, p.ink),
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: p.menu,
        surfaceTintColor: clear,
        shadowColor: menuShadow,
        elevation: 8,
        shape: menuShape,
        menuPadding: const EdgeInsets.symmetric(vertical: 6),
        iconColor: p.ink,
        textStyle: style(SakinaType.body, p.ink),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => style(
            SakinaType.body,
            states.contains(WidgetState.disabled) ? p.inkOff : p.ink,
          ),
        ),
      ),

      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(p.menu),
          surfaceTintColor: const WidgetStatePropertyAll(clear),
          shadowColor: WidgetStatePropertyAll(menuShadow),
          elevation: const WidgetStatePropertyAll(8),
          side: const WidgetStatePropertyAll(BorderSide.none),
          shape: WidgetStatePropertyAll(menuShape),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 6),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(220, 0)),
          maximumSize: const WidgetStatePropertyAll(
            Size(280, double.infinity),
          ),
        ),
      ),

      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.inkOff
                : p.ink,
          ),
          iconColor: WidgetStatePropertyAll(p.ink),
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed) ||
                    states.contains(WidgetState.hovered) ||
                    states.contains(WidgetState.focused)
                ? p.menuPressed
                : clear,
          ),
          minimumSize: const WidgetStatePropertyAll(
            Size(0, SakinaLayout.tapTarget),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          ),
          textStyle: WidgetStatePropertyAll(style(SakinaType.body, p.ink)),
          splashFactory: splash,
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.snack,
        actionTextColor: p.snackAction,
        disabledActionTextColor: p.onSnack,
        closeIconColor: p.onSnack,
        contentTextStyle: style(SakinaType.body, p.onSnack),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: control,
        insetPadding: const EdgeInsets.all(SakinaSpace.x12),
      ),

      listTileTheme: ListTileThemeData(
        iconColor: p.ink2,
        selectedColor: p.accentInk,
        titleTextStyle: style(SakinaType.body, p.ink),
        subtitleTextStyle: style(SakinaType.sub, p.ink2),
        leadingAndTrailingTextStyle: style(SakinaType.num, p.ink2),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: SakinaSpace.x16,
        ),
        horizontalTitleGap: SakinaSpace.x12,
        minVerticalPadding: SakinaSpace.x8,
        minTileHeight: 52,
      ),

      // Filled, with no edge at rest. The label stays inside the fill.
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: p.field,
        hoverColor: clear,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        constraints: const BoxConstraints(minHeight: SakinaLayout.tapTarget),
        border: fieldEdge(),
        enabledBorder: fieldEdge(),
        disabledBorder: fieldEdge(),
        focusedBorder: fieldEdge(p.accent),
        errorBorder: fieldEdge(p.loss),
        focusedErrorBorder: fieldEdge(p.loss),
        hintStyle: style(SakinaType.body, p.ink2),
        labelStyle: style(SakinaType.body, p.ink2),
        // No field has words that rise out of it. Flutter would still build a
        // field again in every frame of that, each time it takes or loses the
        // keyboard.
        floatingLabelBehavior: FloatingLabelBehavior.never,
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (states) => style(
            SakinaType.label,
            states.contains(WidgetState.error) ? p.lossInk : p.ink2,
          ),
        ),
        helperStyle: style(SakinaType.sub, p.ink2),
        errorStyle: style(SakinaType.sub, p.lossInk),
        counterStyle: style(SakinaType.num, p.ink2),
        prefixStyle: style(SakinaType.body, p.ink),
        suffixStyle: style(SakinaType.body, p.ink),
        iconColor: p.ink2,
        prefixIconColor: p.ink2,
        suffixIconColor: p.ink2,
        helperMaxLines: 3,
        errorMaxLines: 3,
      ),

      // The older button theme, which a few of Material's own parts read.
      buttonTheme: ButtonThemeData(colorScheme: scheme, buttonColor: p.btn),
      filledButtonTheme: FilledButtonThemeData(style: filled),
      elevatedButtonTheme: ElevatedButtonThemeData(style: plain),
      outlinedButtonTheme: OutlinedButtonThemeData(style: plain),
      textButtonTheme: TextButtonThemeData(style: text),

      // No colour of its own while it can be used: the filled kinds keep the
      // ink that shows on their fill, a header's buttons are ink (see
      // appBarTheme) and a button standing by itself is the quieter ink.
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? p.inkOff : null,
          ),
          overlayColor: overlay(),
          // A 40 round tone inside a 48 target.
          minimumSize: const WidgetStatePropertyAll(Size(40, 40)),
          iconSize: const WidgetStatePropertyAll(24),
          shape: const WidgetStatePropertyAll(CircleBorder()),
          tapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
          splashFactory: splash,
        ),
      ),

      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return p.btn;
            return states.contains(WidgetState.selected) ? p.accent : p.btn;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return p.inkOff;
            return states.contains(WidgetState.selected) ? p.onAccent : p.ink;
          }),
          iconColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return p.inkOff;
            return states.contains(WidgetState.selected) ? p.onAccent : p.ink;
          }),
          overlayColor: const WidgetStatePropertyAll(clear),
          side: WidgetStatePropertyAll(BorderSide(color: p.switchOff)),
          shape: WidgetStatePropertyAll(control),
          minimumSize: const WidgetStatePropertyAll(
            Size(SakinaLayout.tapTarget, SakinaLayout.tapTarget),
          ),
          textStyle: WidgetStatePropertyAll(style(SakinaType.label, p.ink)),
          tapTargetSize: MaterialTapTargetSize.padded,
          visualDensity: VisualDensity.standard,
          splashFactory: splash,
        ),
      ),

      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        splashColor: apple ? clear : p.accentPressed,
        focusColor: clear,
        hoverColor: clear,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        disabledElevation: 0,
        shape: corner(16),
        sizeConstraints: const BoxConstraints.tightFor(width: 56, height: 56),
        extendedSizeConstraints: const BoxConstraints(minHeight: 56),
        extendedTextStyle: style(SakinaType.label, p.onAccent),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return p.inkOff;
          return states.contains(WidgetState.selected) ? p.onAccent : p.ground;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return p.raised;
          return states.contains(WidgetState.selected)
              ? p.accent
              : p.switchOff;
        }),
        trackOutlineColor: const WidgetStatePropertyAll(clear),
        trackOutlineWidth: const WidgetStatePropertyAll(0),
        overlayColor: overlay(),
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),

      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (!states.contains(WidgetState.selected)) return clear;
          return states.contains(WidgetState.disabled) ? p.inkOff : p.accent;
        }),
        checkColor: WidgetStatePropertyAll(p.onAccent),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return BorderSide.none;
          if (states.contains(WidgetState.disabled)) {
            return BorderSide(color: p.inkOff, width: 2);
          }
          return BorderSide(
            color: states.contains(WidgetState.error) ? p.loss : p.switchOff,
            width: 2,
          );
        }),
        shape: corner(6),
        overlayColor: overlay(),
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),

      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return p.inkOff;
          return states.contains(WidgetState.selected)
              ? p.accent
              : p.switchOff;
        }),
        overlayColor: overlay(),
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),

      sliderTheme: SliderThemeData(
        activeTrackColor: p.accent,
        inactiveTrackColor: p.switchOff,
        secondaryActiveTrackColor: p.ink2,
        thumbColor: p.accent,
        activeTickMarkColor: p.onAccent,
        inactiveTickMarkColor: p.onAccent,
        disabledActiveTrackColor: p.inkOff,
        disabledInactiveTrackColor: p.raised,
        disabledSecondaryActiveTrackColor: p.inkOff,
        disabledThumbColor: p.inkOff,
        disabledActiveTickMarkColor: p.raised,
        disabledInactiveTickMarkColor: p.inkOff,
        overlayColor: p.pressed,
        overlappingShapeStrokeColor: p.ground,
        valueIndicatorColor: p.snack,
        valueIndicatorStrokeColor: clear,
        valueIndicatorTextStyle: style(SakinaType.num, p.onSnack),
      ),

      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.accent,
        linearTrackColor: p.pressed,
        circularTrackColor: clear,
        refreshBackgroundColor: p.menu,
        stopIndicatorColor: p.accent,
      ),

      tooltipTheme: TooltipThemeData(
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: p.snack,
          borderRadius: BorderRadius.circular(shape.held),
        ),
        textStyle: style(SakinaType.sub, p.onSnack),
      ),

      chipTheme: ChipThemeData(
        color: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return p.raised;
          return states.contains(WidgetState.selected) ? p.accent : p.raised;
        }),
        backgroundColor: p.raised,
        selectedColor: p.accent,
        secondarySelectedColor: p.accent,
        disabledColor: p.raised,
        surfaceTintColor: clear,
        shadowColor: clear,
        selectedShadowColor: clear,
        checkmarkColor: p.onAccent,
        deleteIconColor: p.ink2,
        labelStyle: style(SakinaType.label, p.ink).copyWith(
          color: WidgetStateColor.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return p.inkOff;
            return states.contains(WidgetState.selected) ? p.onAccent : p.ink;
          }),
        ),
        secondaryLabelStyle: style(SakinaType.label, p.onAccent),
        iconTheme: IconThemeData(color: p.ink2, size: 18),
        side: BorderSide.none,
        shape: control,
        padding: const EdgeInsets.all(SakinaSpace.x8),
        brightness: brightness,
        elevation: 0,
        pressElevation: 0,
      ),

      navigationBarTheme: NavigationBarThemeData(
        height: apple ? 60 : 64,
        backgroundColor: p.bar,
        surfaceTintColor: clear,
        shadowColor: clear,
        elevation: 0,
        indicatorColor: p.pressed,
        indicatorShape: const StadiumBorder(),
        overlayColor: const WidgetStatePropertyAll(clear),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final current = states.contains(WidgetState.selected);
          return style(SakinaType.tab, current ? p.ink : p.ink2).copyWith(
            fontWeight: current ? FontWeight.w600 : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected) ? p.ink : p.ink2,
          ),
        ),
      ),

      tabBarTheme: TabBarThemeData(
        labelColor: p.ink,
        unselectedLabelColor: p.ink2,
        labelStyle: style(SakinaType.tab, p.ink).copyWith(
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: style(SakinaType.tab, p.ink2),
        indicatorColor: p.accent,
        dividerColor: p.pressed,
        overlayColor: overlay(),
        splashFactory: splash,
      ),

      badgeTheme: BadgeThemeData(
        backgroundColor: p.accent,
        textColor: p.onAccent,
        textStyle: style(SakinaType.num, p.onAccent).copyWith(
          fontWeight: FontWeight.w600,
        ),
        largeSize: 20,
        smallSize: 8,
        padding: const EdgeInsets.symmetric(horizontal: 6),
      ),

      cardTheme: CardThemeData(
        color: p.raised,
        surfaceTintColor: clear,
        shadowColor: clear,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: control,
      ),

      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(p.switchOff),
        trackColor: const WidgetStatePropertyAll(clear),
        trackBorderColor: const WidgetStatePropertyAll(clear),
        radius: const Radius.circular(999),
      ),

      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.accent,
        selectionColor: p.accent.withValues(alpha: .3),
        selectionHandleColor: p.accent,
      ),

      cupertinoOverrideTheme: NoDefaultCupertinoThemeData(
        brightness: brightness,
        primaryColor: p.accent,
        primaryContrastingColor: p.onAccent,
        barBackgroundColor: p.bar,
        scaffoldBackgroundColor: p.ground,
        applyThemeToAll: true,
        textTheme: CupertinoTextThemeData(
          primaryColor: p.accentInk,
          textStyle: style(SakinaType.body, p.ink),
          actionTextStyle: style(SakinaType.body, p.accentInk),
          actionSmallTextStyle: style(SakinaType.sub, p.accentInk),
          tabLabelTextStyle: style(SakinaType.tab, p.ink2),
          navTitleTextStyle: style(SakinaType.row, p.ink),
          navLargeTitleTextStyle: style(SakinaType.large, p.ink),
          navActionTextStyle: style(SakinaType.body, p.accentInk),
          pickerTextStyle: style(SakinaType.title, p.ink),
          dateTimePickerTextStyle: style(SakinaType.title, p.ink),
        ),
      ),

      // One builder on every platform: the movement between screens, with its
      // back swipe and its way out under Reduce Motion, is in motion.dart.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: SakinaPageTransitions(),
          TargetPlatform.iOS: SakinaPageTransitions(),
          TargetPlatform.linux: SakinaPageTransitions(),
          TargetPlatform.windows: SakinaPageTransitions(),
          TargetPlatform.macOS: SakinaPageTransitions(),
        },
      ),
    );
  }
}

/// The edge of a field: the whole outline, while the label stays inside the
/// fill instead of sitting across the edge.
class SakinaFieldBorder extends OutlineInputBorder {
  const SakinaFieldBorder({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  SakinaFieldBorder copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) =>
      SakinaFieldBorder(
        borderSide: borderSide ?? this.borderSide,
        borderRadius: borderRadius ?? this.borderRadius,
      );

  @override
  SakinaFieldBorder scale(double t) => SakinaFieldBorder(
        borderSide: borderSide.scale(t),
        borderRadius: borderRadius * t,
      );

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a is OutlineInputBorder ? _between(a, this, t) : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is OutlineInputBorder ? _between(this, b, t) : super.lerpTo(b, t);

  static SakinaFieldBorder _between(
    OutlineInputBorder a,
    OutlineInputBorder b,
    double t,
  ) =>
      SakinaFieldBorder(
        borderSide: BorderSide.lerp(a.borderSide, b.borderSide, t),
        borderRadius: BorderRadius.lerp(a.borderRadius, b.borderRadius, t)!,
      );

  // Nothing is cut out of the top edge: the label does not stand there.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) =>
      super.paint(canvas, rect, textDirection: textDirection);
}

/// A ring of 2 in the accent around whatever a keyboard is on.
///
/// One ring for the whole app, drawn over everything, so that a row, a switch
/// and a button of a screen's own making all show it. A field shows its own
/// edge instead. It is drawn only while the app is being driven by keys, and it
/// does not move on its own.
class SakinaFocusRing extends StatefulWidget {
  const SakinaFocusRing({super.key, required this.child});

  final Widget child;

  static const double width = 2;

  @override
  State<SakinaFocusRing> createState() => _SakinaFocusRingState();
}

class _SakinaFocusRingState extends State<SakinaFocusRing> {
  Rect? _target;
  bool _waiting = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_look);
    FocusManager.instance.addHighlightModeListener(_mode);
    _look();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_look);
    FocusManager.instance.removeHighlightModeListener(_mode);
    super.dispose();
  }

  void _mode(FocusHighlightMode mode) => _look();

  /// Measures after the next frame.
  void _look() {
    _await();
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _await() {
    if (_waiting) return;
    _waiting = true;
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  void _measure(Duration _) {
    _waiting = false;
    if (!mounted) return;
    final next = _find();
    if (next != _target) setState(() => _target = next);
    // Follows a list being scrolled: looks again after any later frame, and
    // asks for none of its own.
    if (next != null) _await();
  }

  Rect? _find() {
    final manager = FocusManager.instance;
    if (manager.highlightMode != FocusHighlightMode.traditional) return null;
    final node = manager.primaryFocus;
    if (node == null || node is FocusScopeNode) return null;
    final focused = node.context;
    if (focused == null || !focused.mounted) return null;
    // A field has its own edge.
    if (focused.findAncestorStateOfType<EditableTextState>() != null) {
      return null;
    }
    final own = context.findRenderObject();
    final box = focused.findRenderObject();
    if (own is! RenderBox || box is! RenderBox) return null;
    if (!box.attached || !box.hasSize) return null;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(own),
      Offset.zero & box.size,
    );
    // A whole screen listening for keys is not a control.
    final screen = own.size.width * own.size.height;
    if (rect.width * rect.height > screen * .6) return null;
    return rect;
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _RingPainter(
        target: _target,
        color: SakinaPalette.of(context).accent,
        corner: SakinaShape.of(context).control,
      ),
      child: widget.child,
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.target,
    required this.color,
    required this.corner,
  });

  final Rect? target;
  final Color color;
  final double corner;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = target;
    if (rect == null) return;
    // Two outside the control; inside it when the control spans the screen.
    final inside = rect.left < 4 || rect.right > size.width - 4;
    final ring = inside ? rect.deflate(1) : rect.inflate(3);
    final radius = inside ? 8.0 : corner + 3;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        ring,
        Radius.circular(radius.clamp(0, ring.shortestSide / 2).toDouble()),
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = SakinaFocusRing.width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.target != target || old.color != color || old.corner != corner;
}

/// One of the two halves of the mark.
enum SakinaMarkHalf { above, below }

/// The mark: two shapes that hold each other, one black and one white. The edge
/// between them draws an S, and each half is a letter С.
///
/// Black is always above and white below. The white half of a mark on a light
/// page and the black half of one on a dark page are the page itself, inside a
/// thin edge.
///
/// `tools/android/make-icons.mjs` draws the launcher icons, the notification
/// icon and the launch pictures from this same geometry: change both together.
class SakinaMark extends StatelessWidget {
  const SakinaMark({
    super.key,
    this.size = 40,
    this.color,
    this.poured,
    this.filled = 1,
  });

  final double size;
  final Color? color;

  /// How often black and white have changed places, 0 to 2. In between, the one
  /// runs down and the other comes after it. Null for a mark that stands still.
  final Animation<double>? poured;

  /// How much of its ink the mark has, 0 to 1.
  final double filled;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _MarkPainter(
          ink: color ?? SakinaPalette.of(context).accent,
          poured: poured,
          filled: filled,
        ),
      );

  // In a box of 100.
  static const double _corner = 22;
  static const double _edge = 5;
  static const double _high = 28.5;
  static const double _middle = 50;
  static const double _low = 71.5;
  static const double _left = 40.5;
  static const double _right = 59.5;

  /// Everything above the S, or with [below] what is under it. While it pours,
  /// the S gives a little: at [bend] 1 it leans to the left and is taller.
  static void _side(Path path, double down, double bend, {bool below = false}) {
    final tall = 1 + bend * .12;
    final lean = bend * -9;
    final high = _middle + (_high - _middle) * tall + down;
    final middle = _middle + down;
    final low = _middle + (_low - _middle) * tall + down;
    final round = (middle - high) / 2;
    final left = _left + lean;
    final right = _right + lean;
    final far = below ? 400.0 : -400.0;
    path
      ..moveTo(140, far)
      ..lineTo(140, high)
      ..lineTo(left, high)
      ..arcTo(
        Rect.fromLTRB(left - round, high, left + round, middle),
        -math.pi / 2,
        -math.pi,
        false,
      )
      ..lineTo(right, middle)
      ..arcTo(
        Rect.fromLTRB(right - round, middle, right + round, low),
        -math.pi / 2,
        math.pi,
        false,
      )
      ..lineTo(-40, low)
      ..lineTo(-40, far)
      ..close();
  }

  /// Draws the mark into [box]. With [half] only that one, together with its
  /// piece of the edge.
  static void paint(
    Canvas canvas,
    Rect box, {
    required Color ink,
    double poured = 0,
    double filled = 1,
    SakinaMarkHalf? half,
  }) {
    // Light ink stands below: black is above in both.
    final light = ThemeData.estimateBrightnessForColor(ink) == Brightness.light;
    final paint = Paint()..color = ink;

    canvas
      ..save()
      ..translate(box.left, box.top)
      ..scale(box.width / 100);
    if (half != null) {
      final part = Path();
      _side(part, 0, 0, below: half == SakinaMarkHalf.below);
      canvas.clipPath(part);
    }

    final outer = RRect.fromLTRBR(0, 0, 100, 100, const Radius.circular(_corner));
    canvas.drawDRRect(
      outer,
      RRect.fromLTRBR(
        _edge,
        _edge,
        100 - _edge,
        100 - _edge,
        const Radius.circular(_corner - _edge),
      ),
      paint,
    );

    // The half that is the page itself has no ink, only its piece of the edge.
    if (half != null && (half == SakinaMarkHalf.above) == (light == poured.round().isEven)) {
      canvas.restore();
      return;
    }

    // The ink reaches under the edge, not to the outside of it: there two soft
    // borders would lie over each other.
    canvas.clipRRect(outer.deflate(1));
    final way = poured % 2;
    final down = way * 100 + (1 - filled) * (light ? 72 : -72);
    final bend = math.sin((way % 1) * math.pi);
    final path = Path()..fillType = PathFillType.evenOdd;
    // Black, white and black again, each a whole box above the one before it.
    // Where two of these lie over each other there is no ink.
    // What is still being filled does not pour.
    for (final before in filled < 1 ? const [0.0] : const [0.0, 100.0, 200.0]) {
      _side(path, down - before, bend);
    }
    if (light) path.addRect(const Rect.fromLTRB(-40, -400, 140, 400));
    canvas
      ..drawPath(path, paint)
      ..restore();
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.ink, required this.poured, required this.filled})
      : super(repaint: poured);

  final Color ink;
  final Animation<double>? poured;
  final double filled;

  @override
  void paint(Canvas canvas, Size size) => SakinaMark.paint(
        canvas,
        Offset.zero & size,
        ink: ink,
        poured: poured?.value ?? 0,
        filled: filled,
      );

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.ink != ink || old.poured != poured || old.filled != filled;
}
