import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/theme.dart';

/// Every colour and every text style that a theme holds, found by walking what
/// the theme says about itself.
class _Found {
  final colours = <String, Set<Color>>{};
  final styles = <String, TextStyle>{};
  final _seen = <Object>{};

  static const _states = <Set<WidgetState>>[
    {},
    {WidgetState.disabled},
    {WidgetState.selected},
    {WidgetState.pressed},
    {WidgetState.focused},
    {WidgetState.hovered},
    {WidgetState.error},
    {WidgetState.scrolledUnder},
    {WidgetState.selected, WidgetState.disabled},
  ];

  void add(Object? value, String path) {
    if (value == null) return;
    if (value is WidgetStateProperty) {
      for (final states in _states) {
        final resolved = value.resolve(states);
        if (identical(resolved, value)) continue;
        add(resolved, path);
      }
      // A WidgetStateColor or -TextStyle is a value of its own too.
      if (value is! Color && value is! TextStyle) return;
    }
    switch (value) {
      case Color():
        final colour =
            value is WidgetStateColor ? value.resolve(const {}) : value;
        (colours[path] ??= {}).add(Color(colour.toARGB32()));
      case TextStyle():
        styles[path] = value;
        add(value.color, '$path.color');
        add(value.backgroundColor, '$path.background');
      case BorderSide():
        if (value.style != BorderStyle.none) add(value.color, path);
      case InputBorder():
        add(value.borderSide, path);
      case OutlinedBorder():
        add(value.side, '$path.side');
      case Border():
        add(value.top, path);
        add(value.bottom, path);
      case BoxDecoration():
        add(value.color, path);
        add(value.border, path);
      case BoxShadow():
        add(value.color, path);
      case Iterable<Object?>():
        for (final item in value) {
          add(item, path);
        }
      case Diagnosticable():
        // Only against going round: one style may serve two themes.
        if (!_seen.add(value)) return;
        for (final property in value.toDiagnosticsNode().getProperties()) {
          final name = property.name;
          // Material's own type tables, and the palette itself.
          if (name == 'typography' || name == 'extensions') continue;
          add(property.value, '$path.$name');
        }
        _seen.remove(value);
      default:
        break;
    }
  }
}

Set<Color> _palette(SakinaPalette p) => {
      p.ground, p.bar, p.raised, p.pressed, p.chat, p.paper, p.menu,
      p.menuPressed, p.ink, p.ink2, p.inkOff, p.mountain, p.accent,
      p.onAccent, p.accentPressed, p.accentInk, p.saffron, p.loss, p.lossInk,
      p.mine, p.mineInk, p.mineInk2, p.mineIn, p.mineTrack, p.theirs,
      p.theirsInk2, p.theirsIn, p.theirsTrack, p.field, p.fieldBar,
      p.badgeQuiet, p.onBadgeQuiet, p.switchOff, p.snack, p.onSnack,
      p.snackAction, p.btn, p.btnPressed, p.scrim, p.viewer, p.onViewer,
      p.chip, p.onChip, p.pageDim,
      ...p.shadowMenu.map((s) => s.color),
      ...p.shadowSheet.map((s) => s.color),
      // Selected words are the accent at 30%.
      p.accent.withValues(alpha: .3),
    }.map((c) => Color(c.toARGB32())).toSet();

const _nine = [
  SakinaType.large,
  SakinaType.code,
  SakinaType.title,
  SakinaType.row,
  SakinaType.body,
  SakinaType.label,
  SakinaType.sub,
  SakinaType.num,
  SakinaType.tab,
];

bool _isOneOfNine(TextStyle style) => _nine.any(
      (type) =>
          type.fontSize == style.fontSize &&
          type.height == style.height &&
          type.letterSpacing == style.letterSpacing,
    );

/// The widget themes the app can reach.
const _themes = [
  'appBarTheme',
  'bottomSheetTheme',
  'dialogTheme',
  'popupMenuTheme',
  'menuTheme',
  'snackBarTheme',
  'listTileTheme',
  'inputDecorationTheme',
  'filledButtonTheme',
  'elevatedButtonTheme',
  'outlinedButtonTheme',
  'textButtonTheme',
  'iconButtonTheme',
  'segmentedButtonTheme',
  'floatingActionButtonTheme',
  'switchTheme',
  'checkboxTheme',
  'radioTheme',
  'sliderTheme',
  'progressIndicatorTheme',
  'tooltipTheme',
  'chipTheme',
  'navigationBarTheme',
  'tabBarTheme',
  'dividerTheme',
  'badgeTheme',
  'cardTheme',
  'scrollbarTheme',
  'textSelectionTheme',
];

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final (name, theme, palette) in [
      ('night', SakinaTheme.night(platform: platform), SakinaPalette.night),
      ('day', SakinaTheme.day(platform: platform), SakinaPalette.day),
    ]) {
      group('$name, ${platform.name}', () {
        final found = _Found()..add(theme, 'theme');
        final cupertino = theme.cupertinoOverrideTheme!;
        final words = cupertino.textTheme!;
        found
          ..add(cupertino.primaryColor, 'cupertino.primary')
          ..add(cupertino.primaryContrastingColor, 'cupertino.contrasting')
          ..add(cupertino.barBackgroundColor, 'cupertino.bar')
          ..add(cupertino.scaffoldBackgroundColor, 'cupertino.scaffold');
        for (final (slot, style) in [
          ('text', words.textStyle),
          ('action', words.actionTextStyle),
          ('smallAction', words.actionSmallTextStyle),
          ('tab', words.tabLabelTextStyle),
          ('navTitle', words.navTitleTextStyle),
          ('largeTitle', words.navLargeTitleTextStyle),
          ('navAction', words.navActionTextStyle),
          ('picker', words.pickerTextStyle),
          ('dates', words.dateTimePickerTextStyle),
        ]) {
          found.add(style, 'cupertino.$slot');
        }

        test('holds no colour that is not in the palette', () {
          final allowed = _palette(palette);
          final strays = <String>[
            for (final entry in found.colours.entries)
              for (final colour in entry.value)
                if (colour.a != 0 && !allowed.contains(colour))
                  '${entry.key} ${colour.toARGB32().toRadixString(16)}',
          ];
          expect(strays, isEmpty, reason: strays.join('\n'));
          // The walk did reach the colour scheme and the widget themes.
          expect(
            found.colours.keys.where((k) => k.startsWith('theme.colorScheme.')),
            hasLength(greaterThan(40)),
          );
          for (final widget in _themes) {
            expect(
              found.colours.keys.any((k) => k.startsWith('theme.$widget')) ||
                  found.styles.keys.any((k) => k.startsWith('theme.$widget')),
              isTrue,
              reason: '$widget sets nothing',
            );
          }
        });

        test('holds no text size that is not one of the nine', () {
          expect(found.styles.length, greaterThan(60));
          final strays = <String>[
            for (final entry in found.styles.entries)
              if (!_isOneOfNine(entry.value) &&
                  // A style that only colours what it is put on.
                  !(entry.value.fontSize == null &&
                      entry.value.inherit &&
                      entry.value.height == null))
                '${entry.key} ${entry.value.fontSize}',
          ];
          expect(strays, isEmpty, reason: strays.join('\n'));
          for (final style in found.styles.values) {
            if (style.fontSize == null) continue;
            expect(style.fontFamily, SakinaTheme.fontFamily);
          }
        });

        test('a button has a height and no width of its own', () {
          for (final style in [
            theme.filledButtonTheme.style!,
            theme.elevatedButtonTheme.style!,
            theme.outlinedButtonTheme.style!,
            theme.textButtonTheme.style!,
          ]) {
            final least = style.minimumSize!.resolve(const {})!;
            expect(least.height, 48);
            expect(least.width.isFinite, isTrue);
          }
        });

        test('a field keeps its corner when it is wrong and in focus', () {
          final fields = theme.inputDecorationTheme;
          final corner = SakinaShape.of;
          expect(corner, isNotNull);
          OutlineInputBorder edge(InputBorder? b) => b! as OutlineInputBorder;
          final rest = edge(fields.enabledBorder);
          expect(rest.borderSide, BorderSide.none);
          for (final b in [
            fields.focusedBorder,
            fields.errorBorder,
            fields.focusedErrorBorder,
          ]) {
            expect(edge(b).borderRadius, rest.borderRadius);
            expect(edge(b).borderSide.width, 2);
          }
          expect(edge(fields.focusedBorder).borderSide.color, palette.accent);
          expect(edge(fields.errorBorder).borderSide.color, palette.loss);
        });
      });
    }
  }

  testWidgets('an icon button keeps the colour that shows on its own ground',
      (tester) async {
    Color? drawn(IconData icon) => IconTheme.of(
          tester.element(find.byIcon(icon)),
        ).color;

    for (final (theme, p) in [
      (SakinaTheme.night(), SakinaPalette.night),
      (SakinaTheme.day(), SakinaPalette.day),
    ]) {
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        home: Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(onPressed: () {}, icon: const Icon(Icons.search)),
            ],
          ),
          body: Column(
            children: [
              IconButton.filled(onPressed: () {}, icon: const Icon(Icons.send)),
              IconButton.filledTonal(
                  onPressed: () {}, icon: const Icon(Icons.add)),
              IconButton(onPressed: () {}, icon: const Icon(Icons.attach_file)),
            ],
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(drawn(Icons.send), p.onAccent);
      expect(drawn(Icons.add), p.ink);
      expect(drawn(Icons.search), p.ink);
      expect(drawn(Icons.attach_file), p.ink2);
    }
  });

  test('corners, the header and a finger differ by platform', () {
    final android = SakinaTheme.night(platform: TargetPlatform.android);
    final iphone = SakinaTheme.night(platform: TargetPlatform.iOS);
    double radius(ShapeBorder? shape) =>
        ((shape! as RoundedRectangleBorder).borderRadius as BorderRadius)
            .topLeft
            .x;

    expect(radius(android.dialogTheme.shape), 28);
    expect(radius(iphone.dialogTheme.shape), 14);
    expect(radius(android.bottomSheetTheme.shape), 28);
    expect(radius(iphone.bottomSheetTheme.shape), 22);
    expect(android.appBarTheme.toolbarHeight, 64);
    expect(iphone.appBarTheme.toolbarHeight, 56);
    expect(android.appBarTheme.centerTitle, isFalse);
    expect(iphone.appBarTheme.centerTitle, isTrue);
    expect(android.splashFactory, InkRipple.splashFactory);
    expect(iphone.splashFactory, NoSplash.splashFactory);
  });

  test('the names screens already use answer with the design colours', () {
    for (final p in [SakinaPalette.night, SakinaPalette.day]) {
      expect(p.bubbleMine, p.mine);
      expect(p.bubbleTheirs, p.theirs);
      expect(p.muted, p.ink2);
      expect(p.anor, p.lossInk);
      expect(p.line, p.pressed);
      expect(p.mediaGround, p.raised);
      expect(p.mediaChrome, p.onViewer);
      expect(p.glazes.map((g) => g.name), hasLength(6));
    }
  });
}
