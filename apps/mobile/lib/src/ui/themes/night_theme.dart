import 'package:flutter/material.dart';

import '../../theme.dart';
import 'theme_option.dart';

/// The values of this theme, as `docs/design/app/kit/tokens.css` has them.
/// `tools/design-check.mjs` compares the two.
const nightPalette = SakinaPalette(
  ground: Color(0xFF0C0C0C),
  bar: Color(0xFF141414),
  raised: Color(0xFF1D1D1D),
  pressed: Color(0xFF292929),
  chat: Color(0xFF0C0C0C),
  paper: Color(0xFF141414),
  menu: Color(0xFF292929),
  menuPressed: Color(0xFF383838),
  ink: Color(0xFFECECEC),
  ink2: Color(0xFF959595),
  inkOff: Color(0xFF818181),
  mountain: Color(0xFF959595),
  accent: Color(0xFFF2F2F3),
  onAccent: Color(0xFF0C0C0D),
  accentPressed: Color(0xFFCFCFD2),
  accentInk: Color(0xFFF2F2F3),
  saffron: Color(0xFFE3AC55),
  loss: Color(0xFFD25A54),
  lossInk: Color(0xFFEC8A83),
  mine: Color(0xFFDCDCDF),
  mineInk: Color(0xFF0C0C0D),
  mineInk2: Color(0xFF4A4A4F),
  mineIn: Color(0xFFC4C4C9),
  mineTrack: Color(0xFF77777D),
  theirs: Color(0xFF1D1D1D),
  theirsInk2: Color(0xFF9F9F9F),
  theirsIn: Color(0xFF292929),
  theirsTrack: Color(0xFF707070),
  field: Color(0xFF1D1D1D),
  fieldBar: Color(0xFF1D1D1D),
  badgeQuiet: Color(0xFF343434),
  onBadgeQuiet: Color(0xFFD0D0D0),
  switchOff: Color(0xFF707070),
  snack: Color(0xFF292929),
  onSnack: Color(0xFFECECEC),
  snackAction: Color(0xFFF2F2F3),
  btn: Color(0xFF292929),
  btnPressed: Color(0xFF343434),
  scrim: Color(0xAD000000),
  viewer: Color(0xFF000000),
  onViewer: Color(0xFFFFFFFF),
  chip: Color(0xFF141414),
  onChip: Color(0xFFF0F0F0),
  // The viewer colour at 70%.
  pageDim: Color(0xB3000000),
  glazes: [
    SakinaGlaze('cobalt', Color(0xFF2151A1), Color(0xFFEDF6FF)),
    SakinaGlaze('firuza', Color(0xFF1B687C), Color(0xFFE7F9FF)),
    SakinaGlaze('ochre', Color(0xFFDBA84A), Color(0xFF251800)),
    SakinaGlaze('pomegranate', Color(0xFF942F41), Color(0xFFFFF0F1)),
    SakinaGlaze('pistachio', Color(0xFFC4D29B), Color(0xFF181D04)),
    SakinaGlaze('clay', Color(0xFFBF7A5F), Color(0xFF2C1309)),
  ],
  shadowMenu: [
    BoxShadow(color: Color(0x8C000000), offset: Offset(0, 6), blurRadius: 20),
  ],
  shadowSheet: [
    BoxShadow(color: Color(0x73000000), offset: Offset(0, -4), blurRadius: 24),
  ],
);

/// Шаб — night.
///
/// The default: cheaper on an OLED battery and the ground the design was drawn
/// on first.
class NightTheme extends SakinaThemeOption {
  const NightTheme();

  @override
  String get id => 'night';

  @override
  String get labelKey => 'you.theme.night';

  @override
  Brightness get brightness => Brightness.dark;

  @override
  ThemeData build({TargetPlatform? platform}) => SakinaTheme.build(
        brightness: Brightness.dark,
        palette: nightPalette,
        platform: platform,
      );
}
