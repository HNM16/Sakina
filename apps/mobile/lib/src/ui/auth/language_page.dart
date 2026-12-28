// The first page of a new phone: the mark, and the three languages, each named
// in itself. A press goes on.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../layout.dart';
import '../../theme.dart';
import '../button.dart';
import '../notice.dart';

class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key, required this.onPick});

  final ValueChanged<String> onPick;

  static const double _mark = 232;
  static const double _turnedMark = 56;
  static const double _row = 60;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final l10n = L10n.of(context);
    final size = MediaQuery.sizeOf(context);
    // A turned phone: all three languages stay above the edge.
    final turned = size.width > size.height && size.height <= SakinaLayout.shortHeight;
    final side = SakinaPageSides.of(context);
    final mark = turned ? _turnedMark : math.min(_mark, size.height * .34);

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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: turned ? SakinaSpace.x4 : SakinaSpace.x8,
                      children: [
                        // The drawing starts a tenth of the way into its box.
                        Transform.translate(
                          offset: Offset(-mark / 10, 0),
                          child: ExcludeSemantics(child: ChorkhonaMark(size: mark)),
                        ),
                        Semantics(
                          header: true,
                          namesRoute: true,
                          child: Text(
                            l10n.t('arrival.app_name'),
                            style: SakinaType.large.copyWith(color: palette.ink),
                          ),
                        ),
                      ],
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
                              height: turned ? _turnedMark : _row,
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
