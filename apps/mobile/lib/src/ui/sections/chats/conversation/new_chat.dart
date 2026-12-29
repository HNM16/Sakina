import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../face.dart';
import '../../../person.dart';
import '../../section.dart';

/// What stands over the field of a chat in which nobody has written: who it is,
/// and where the two know each other from.
class NewChat extends StatelessWidget {
  const NewChat({super.key, required this.scope, required this.person});

  final SectionScope scope;
  final PublicUser person;

  static const double _face = 96;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final quiet = SakinaType.body.copyWith(color: palette.ink2);
    final username = person.username;
    final rooms = [
      for (final room in scope.repository.people.sharedGroups(person.id))
        chatTitle(
          l10n,
          room,
          selfId: scope.repository.selfId,
          nameOf: scope.repository.nameOf,
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: SakinaSpace.x4,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SakinaFace.person(
              scope: scope,
              user: person,
              name: scope.repository.nameOf(person.id) ?? person.displayName,
              size: _face,
            ),
          ),
          Semantics(
            header: true,
            child: Text(
              l10n.t('conversations.new_title'),
              textAlign: TextAlign.center,
              style: SakinaType.title.copyWith(color: palette.ink),
            ),
          ),
          if (username != null && username.isNotEmpty)
            Text('@$username', textAlign: TextAlign.center, style: quiet),
          if (rooms.length == 1)
            Text(
              l10n.t('conversations.new_common', {'room': rooms.single}),
              textAlign: TextAlign.center,
              style: quiet,
            )
          else if (rooms.length > 1)
            Text(
              '${l10n.t('people.person.shared')}: ${rooms.join(', ')}',
              textAlign: TextAlign.center,
              style: quiet,
            ),
        ],
      ),
    );
  }
}
