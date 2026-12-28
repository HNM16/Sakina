import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../page.dart';
import '../../../row.dart';
import '../../section.dart';

/// Three languages, each written in itself. The app changes at once and this
/// page stays where it is.
class LanguagePage extends StatelessWidget {
  const LanguagePage({super.key, required this.scope});

  final SectionScope scope;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return SakinaPage(
      title: SakinaTitle(l10n.t('you.language')),
      slivers: [
        SliverList.list(
          children: [
            for (final MapEntry(key: code, value: name)
                in L10n.languageNames.entries)
              // So that a screen reader says each name in its own voice.
              Semantics(
                container: true,
                localeForSubtree: Locale(code),
                child: SakinaRadioRow<String>(
                  title: name,
                  value: code,
                  group: l10n.language,
                  onChanged: (chosen) =>
                      unawaited(scope.onLanguageChanged(chosen)),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
