// What can be attached: a photo or a video of the phone, a new photo, a file.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../media_service.dart';
import '../../../from_phone.dart';
import '../../../icons.dart';
import '../../../menu.dart';
import '../../section.dart';

/// Opens the menu at [button] and hands what was chosen to [onPicked]. [page] is
/// the page the composer is on, where an answer is shown.
Future<void> showAttach(
  BuildContext button, {
  required BuildContext page,
  required SectionScope scope,
  required String chatId,
  required ValueChanged<PickedMedia> onPicked,
}) {
  final l10n = L10n.of(button);

  Future<void> pick(Future<PickedMedia?> Function() ask) =>
      takeFromPhone(page, ask, onPicked);

  return showSakinaMenu(
    button,
    title: l10n.t('kit.attach'),
    items: [
      SakinaMenuItem(
        icon: SakinaIcons.photos,
        label: l10n.t('conversations.photo_or_video'),
        onTap: () => unawaited(pick(() => scope.media.pickPhotoOrVideo(chatId: chatId))),
      ),
      SakinaMenuItem(
        icon: SakinaIcons.camera,
        label: l10n.t('conversations.camera'),
        onTap: () =>
            unawaited(pick(() => scope.media.pickImage(fromCamera: true, chatId: chatId))),
      ),
      SakinaMenuItem(
        icon: SakinaIcons.file,
        label: l10n.t('kit.file'),
        onTap: () => unawaited(pick(scope.media.pickFile)),
      ),
    ],
  );
}
