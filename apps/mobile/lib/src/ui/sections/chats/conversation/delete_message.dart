import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../dialog.dart';

/// Asks whether a message that the server has is to go, and from whose phones.
/// True: from everybody's. False: from this person's own. Null: it stays.
Future<bool?> askToDelete(
  BuildContext context, {
  required bool mine,

  /// In a chat of two the words name both and not all.
  required bool direct,
}) =>
    showSakinaDialog<bool>(
      context,
      builder: (context) {
        final l10n = L10n.of(context);
        return SakinaDialog(
          title: l10n.t('conversations.delete_q'),
          content: Text(
            l10n.t(
              mine
                  ? 'conversations.delete_mine_body'
                  : 'conversations.delete_theirs_body',
            ),
            style: SakinaType.body.copyWith(color: SakinaPalette.of(context).ink),
          ),
          actions: [
            if (mine)
              SakinaButton(
                label: l10n.t(
                  direct ? 'conversations.delete_both' : 'conversations.delete_all',
                ),
                kind: SakinaButtonKind.danger,
                onPressed: () => Navigator.pop(context, true),
              ),
            SakinaButton(
              label: l10n.t(
                mine ? 'conversations.delete_only_me' : 'conversations.delete',
              ),
              kind: mine ? SakinaButtonKind.plain : SakinaButtonKind.danger,
              onPressed: () => Navigator.pop(context, false),
            ),
            SakinaButton(
              label: l10n.t('kit.cancel'),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        );
      },
    );
