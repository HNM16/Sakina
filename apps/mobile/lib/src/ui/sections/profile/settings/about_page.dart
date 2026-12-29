// What Sakina is, and the questions somebody might ask before writing anything
// in it.
import 'package:flutter/material.dart';

import '../../../../app_version.dart';
import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../theme.dart';
import '../../../page.dart';
import '../../section.dart';
import 'parts.dart';

/// What Sakina is.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.scope});

  final SectionScope scope;

  static const _mark = 64.0;

  static const _questions = [
    ('you.about.who', 'you.about.who_a'),
    ('you.about.where', 'you.about.where_a'),
    ('you.about.read', 'you.about.read_a'),
    ('you.about.rules', 'you.about.rules_a'),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final side = SakinaLayout.of(context).gutter;
    return SakinaPage(
      title: SakinaTitle(l10n.t('you.about')),
      slivers: [
        SliverList.list(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(side, SakinaSpace.x8, side, SakinaSpace.x8),
              child: Row(
                spacing: SakinaSpace.x16,
                children: [
                  const ExcludeSemantics(child: SakinaMark(size: _mark)),
                  Expanded(
                    child: MergeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.t('you.about.name'),
                            style: SakinaType.large.copyWith(color: palette.ink),
                          ),
                          Text(
                            l10n.t('you.about.version', {'v': appVersion}),
                            style: SakinaType.sub.copyWith(color: palette.ink2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Note(l10n.t('you.about.meaning'), quiet: false),
            for (final (question, answer) in _questions) ...[
              Padding(
                padding: EdgeInsets.fromLTRB(side, SakinaSpace.x24, side, 0),
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.t(question),
                    style: SakinaType.row.copyWith(color: palette.ink),
                  ),
                ),
              ),
              Note(l10n.t(answer), quiet: false, top: SakinaSpace.x4),
            ],
            const PageEnd(),
          ],
        ),
      ],
    );
  }
}
