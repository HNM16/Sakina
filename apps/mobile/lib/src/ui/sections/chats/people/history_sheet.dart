import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../theme.dart';
import '../../../row.dart';
import '../../../sheet.dart';
import 'people_parts.dart';

/// Asks what people added to a group from now on are shown: true for all of its
/// messages, false for the new ones, null when the sheet was closed.
Future<bool?> askWhatNewMembersSee(BuildContext context, {required bool now}) {
  final l10n = L10n.of(context);
  return showSakinaSheet<bool>(
    context,
    title: l10n.t('people.room.rule.history'),
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (all, name) in const [(false, 'new'), (true, 'all')])
          SakinaRadioRow<bool>(
            title: l10n.t('people.room.history.${name}_long'),
            sub: l10n.t('people.room.history.${name}_sub'),
            value: all,
            group: now,
            onChanged: (chosen) => Navigator.of(sheet).pop(chosen),
          ),
        PeopleNote(
          l10n.t('people.room.history.foot'),
          style: SakinaType.sub.copyWith(color: SakinaPalette.of(sheet).ink2),
          top: SakinaSpace.x8,
          bottom: 0,
        ),
      ],
    ),
  );
}
