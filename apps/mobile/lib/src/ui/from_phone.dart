// Photos and files the phone has: asking for one, and saying why none came.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api_exception.dart';
import '../l10n.dart';
import '../l10n_problems.dart';
import '../media_service.dart';
import '../phone.dart';
import 'button.dart';
import 'dialog.dart';
import 'icons.dart';
import 'menu.dart';
import 'notice.dart';

/// Asks where a photo comes from, in a menu over [pressed], and gives it to
/// [onChosen]: null when the one there is is to go, which is offered only with
/// [mayRemove]. [page] is the page an answer is shown on.
Future<void> offerPhoto(
  BuildContext pressed, {
  required BuildContext page,
  required MediaService media,
  required String title,
  required ValueChanged<PickedMedia?> onChosen,
  bool mayRemove = false,
  VoidCallback? onUnreadable,
}) {
  final l10n = L10n.of(pressed);
  void take({required bool fromCamera}) => unawaited(takeFromPhone(
        page,
        () => media.pickImage(fromCamera: fromCamera),
        onChosen,
        onUnreadable: onUnreadable,
      ));

  return showSakinaMenu(
    pressed,
    title: title,
    items: [
      SakinaMenuItem(
        icon: SakinaIcons.photos,
        label: l10n.t('from_gallery'),
        onTap: () => take(fromCamera: false),
      ),
      SakinaMenuItem(
        icon: SakinaIcons.camera,
        label: l10n.t('conversations.camera'),
        onTap: () => take(fromCamera: true),
      ),
      if (mayRemove)
        SakinaMenuItem(
          icon: SakinaIcons.delete,
          label: l10n.t('you.edit.remove'),
          danger: true,
          onTap: () => onChosen(null),
        ),
    ],
  );
}

/// Hands what [ask] gets from the phone to [onPicked]. When the phone does not
/// let us, or what it has cannot be read, that is said on [page];
/// [onUnreadable] is for a page that has a place of its own for the second.
Future<void> takeFromPhone(
  BuildContext page,
  Future<PickedMedia?> Function() ask,
  ValueChanged<PickedMedia> onPicked, {
  VoidCallback? onUnreadable,
}) async {
  try {
    final picked = await ask();
    if (picked != null && page.mounted) onPicked(picked);
  } catch (err) {
    debugPrint('nothing was picked '
        '(${err is PlatformException ? err.code : err.runtimeType})');
    if (!page.mounted) return;
    if (err is PlatformException &&
        (err.code.contains('denied') || err.code.contains('restricted'))) {
      return showNoAccess(page, camera: err.code.startsWith('camera'));
    }
    if (onUnreadable != null) return onUnreadable();
    final l10n = L10n.of(page);
    showSakinaSnack(
        page, err is ApiException ? l10n.problem(err) : l10n.t('app.not_picked'));
  }
}

/// Says what was refused and offers the phone's settings.
Future<void> showNoAccess(BuildContext context, {required bool camera}) {
  final l10n = L10n.of(context);
  return showSakinaDialog<void>(
    context,
    builder: (context) => SakinaDialog(
      title: l10n.t(camera ? 'people.scan.denied_title' : 'app.no_photos_title'),
      content: Text(l10n.t(camera ? 'app.no_camera_body' : 'app.no_photos_body')),
      actions: [
        SakinaButton(
          label: l10n.t('conversations.open_settings'),
          kind: SakinaButtonKind.filled,
          onPressed: () {
            Navigator.of(context).pop();
            unawaited(Phone.openSettings());
          },
        ),
        SakinaButton(
          label: l10n.t('kit.cancel'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}
