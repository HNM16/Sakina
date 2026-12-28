import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../theme.dart';
import 'step_page.dart';

/// Shown over the whole app when the server no longer speaks this version's
/// language.
///
/// The build does not know where a new version is, so there is no button, and
/// the sentence that says so stands in its place.
class UpdateScreen extends StatelessWidget {
  const UpdateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: StepPage(
        back: false,
        note: l10n.t('arrival.update.nolink'),
        children: [
          StepTitle(l10n.t('arrival.update.title')),
          const SizedBox(height: SakinaSpace.x8),
          StepText(l10n.t('arrival.update.body')),
        ],
      ),
    );
  }
}
