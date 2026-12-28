// Leaving a group or a channel: asked first, and said only once the server has
// let them go.
import 'package:flutter/material.dart';

import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../dialog.dart';
import '../../../notice.dart';
import '../../section.dart';

/// Asks before a group or a channel is left, and leaves it. True when it was
/// left.
Future<bool> askToLeave(
  BuildContext context,
  SectionScope scope,
  ChatSummary chat,
) async {
  final l10n = L10n.of(context);
  final navigator = Navigator.of(context);
  final channel = chat.kind == 'channel';
  final name = chat.title ?? '';
  // A channel with an @name can be found again by it.
  final handle = channel ? chat.username : null;

  final sure = await showSakinaDialog<bool>(
    context,
    builder: (dialog) => SakinaDialog(
      title: l10n.t(
        channel ? 'people.leave.channel_title' : 'people.leave.group_title',
        {'name': name},
      ),
      content: Text(
        !channel
            ? l10n.t('people.leave.group_body')
            : handle == null
                ? l10n.t('people.leave.closed_body')
                : l10n.t('app.leave_channel_named', {'name': handle}),
        style: SakinaType.body.copyWith(color: SakinaPalette.of(dialog).ink),
      ),
      actions: [
        SakinaButton(
          label: l10n.t(channel ? 'people.room.unsubscribe' : 'people.leave.do'),
          kind: SakinaButtonKind.danger,
          onPressed: () => Navigator.of(dialog).pop(true),
        ),
        SakinaButton(
          label: l10n.t('kit.cancel'),
          onPressed: () => Navigator.of(dialog).pop(false),
        ),
      ],
    ),
  );
  if (sure != true) return false;

  final people = scope.repository.people;
  try {
    await people.leave(chat.id);
  } on ApiException catch (err) {
    if (navigator.mounted) showSakinaSnack(navigator.context, l10n.problem(err));
    return false;
  }
  if (!navigator.mounted) return true;
  showSakinaSnack(
    navigator.context,
    l10n.t(
      channel ? 'people.leave.unsubscribed' : 'people.leave.left',
      {'name': name},
    ),
    // A channel with an @name can be come back to at once.
    action: handle == null ? null : l10n.t('kit.undo'),
    onAction: handle == null
        ? null
        : () => people.joinChannel(handle).then(
              (_) {},
              onError: (Object err) {
                if (navigator.mounted) {
                  showSakinaSnack(navigator.context, l10n.problem(err));
                }
              },
            ),
  );
  return true;
}
