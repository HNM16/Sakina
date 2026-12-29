// The first page of a new phone: the mark with the name, and the three languages, each named
// in itself. A press goes on.
import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../layout.dart';
import '../../theme.dart';
import '../button.dart';
import '../notice.dart';
import '../opening.dart';

class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key, required this.onPick});

  final ValueChanged<String> onPick;

  static const double _row = 60;
  static const double _turnedRow = 56;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final size = MediaQuery.sizeOf(context);
    // A turned phone: all three languages stay above the edge.
    final turned = size.width > size.height && size.height <= SakinaLayout.shortHeight;
    final side = SakinaPageSides.of(context);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      side,
                      turned ? SakinaSpace.x12 : SakinaSpace.x24,
                      side,
                      turned ? SakinaSpace.x4 : SakinaSpace.x24,
                    ),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _Named(small: turned),
                    ),
                  ),
                  Semantics(
                    container: true,
                    explicitChildNodes: true,
                    label: l10n.t('arrival.language.list'),
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: turned ? SakinaSpace.x8 : SakinaSpace.x16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final locale in L10n.supportedLocales)
                            _Language(
                              locale: locale,
                              side: side,
                              height: turned ? _turnedRow : _row,
                              onTap: () => onPick(locale.languageCode),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The mark and the name beside it, the one never without the other. They are a
/// drawing and not reading text: they do not grow with the letters, and on a
/// narrow phone they get smaller together.
class _Named extends StatelessWidget {
  const _Named({required this.small});

  final bool small;

  static const double _mark = 65;
  static const double _smallMark = 40;

  /// Of the mark: the letters, and the room before them.
  static const double _letters = .96;
  static const double _gap = .33;

  @override
  Widget build(BuildContext context) {
    final mark = small ? _smallMark : _mark;
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: mark * _gap,
        children: [
          OpeningSeat(child: ExcludeSemantics(child: SakinaMark(size: mark))),
          Semantics(
            header: true,
            namesRoute: true,
            child: Text(
              L10n.of(context).t('arrival.app_name'),
              maxLines: 1,
              softWrap: false,
              textScaler: TextScaler.noScaling,
              style: SakinaType.large.copyWith(
                fontSize: mark * _letters,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: SakinaPalette.of(context).ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One language, named in itself, and read aloud in itself.
class _Language extends StatelessWidget {
  const _Language({
    required this.locale,
    required this.side,
    required this.height,
    required this.onTap,
  });

  final Locale locale;
  final double side;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final code = locale.languageCode;
    return SakinaPress(
      onTap: onTap,
      tone: palette.pressed,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: side, vertical: SakinaSpace.x8),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            heightFactor: 1,
            child: Text.rich(
              TextSpan(
                text: L10n.languageNames[code] ?? code,
                locale: locale,
              ),
              style: SakinaType.title.copyWith(color: palette.ink),
            ),
          ),
        ),
      ),
    );
  }
}
