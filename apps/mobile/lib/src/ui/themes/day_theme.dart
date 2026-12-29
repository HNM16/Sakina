import 'package:flutter/material.dart';

import '../../theme.dart';
import 'theme_option.dart';

/// The values of this theme, as `docs/design/app/kit/tokens.css` has them.
/// `tools/design-check.mjs` compares the two.
const dayPalette = SakinaPalette(
  ground: Color(0xFFFBFBFB),
  bar: Color(0xFFF0F0F0),
  raised: Color(0xFFE9E9E9),
  pressed: Color(0xFFD7D7D7),
  chat: Color(0xFFE5E5E5),
  paper: Color(0xFFFFFFFF),
  menu: Color(0xFFFFFFFF),
  menuPressed: Color(0xFFF0F0F0),
  ink: Color(0xFF151515),
  ink2: Color(0xFF4D4D4D),
  inkOff: Color(0xFF767676),
  mountain: Color(0xFF6B6B6B),
  accent: Color(0xFF151517),
  onAccent: Color(0xFFFFFFFF),
  accentPressed: Color(0xFF3A3A3E),
  accentInk: Color(0xFF151517),
  saffron: Color(0xFFB07A1E),
  loss: Color(0xFFB23B36),
  lossInk: Color(0xFFA02F2B),
  mine: Color(0xFF1B1B1E),
  mineInk: Color(0xFFFFFFFF),
  mineInk2: Color(0xFFBDBDC3),
  mineIn: Color(0xFF37373B),
  mineTrack: Color(0xFF85858C),
  theirs: Color(0xFFFFFFFF),
  theirsInk2: Color(0xFF4D4D4D),
  theirsIn: Color(0xFFF0F0F0),
  theirsTrack: Color(0xFF7C7C7C),
  field: Color(0xFFE9E9E9),
  fieldBar: Color(0xFFFFFFFF),
  badgeQuiet: Color(0xFFD2D2D2),
  onBadgeQuiet: Color(0xFF3D3D3D),
  switchOff: Color(0xFF7C7C7C),
  snack: Color(0xFF242424),
  onSnack: Color(0xFFF0F0F0),
  snackAction: Color(0xFFF2F2F3),
  btn: Color(0xFFD7D7D7),
  btnPressed: Color(0xFFE2E2E2),
  scrim: Color(0x70000000),
  viewer: Color(0xFF000000),
  onViewer: Color(0xFFFFFFFF),
  chip: Color(0xFF141414),
  onChip: Color(0xFFF0F0F0),
  // The viewer colour at 20%.
  pageDim: Color(0x33000000),
  glazes: [
    SakinaGlaze('cobalt', Color(0xFF2151A1), Color(0xFFEDF6FF)),
    SakinaGlaze('firuza', Color(0xFF1B687C), Color(0xFFE7F9FF)),
    SakinaGlaze('ochre', Color(0xFFDEA63D), Color(0xFF251800)),
    SakinaGlaze('pomegranate', Color(0xFF942F41), Color(0xFFFFF0F1)),
    SakinaGlaze('pistachio', Color(0xFFCADE9C), Color(0xFF171E04)),
    SakinaGlaze('clay', Color(0xFFBF7A5F), Color(0xFF2C1309)),
  ],
  shadowMenu: [
    BoxShadow(color: Color(0x33000000), offset: Offset(0, 6), blurRadius: 20),
  ],
  shadowSheet: [
    BoxShadow(color: Color(0x26000000), offset: Offset(0, -4), blurRadius: 24),
  ],
);

/// Рӯз — day.
///
/// A complete second design rather than an inversion of the first.
class DayTheme extends SakinaThemeOption {
  const DayTheme();

  @override
  String get id => 'day';

  @override
  String get labelKey => 'you.theme.day';

  @override
  Brightness get brightness => Brightness.light;

  @override
  ThemeData build({TargetPlatform? platform}) => SakinaTheme.build(
        brightness: Brightness.light,
        palette: dayPalette,
        platform: platform,
      );
}
