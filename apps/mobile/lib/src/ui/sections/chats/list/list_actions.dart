// What can be done with a chat from the list, the archive and their menus. A
// swipe, a menu and a choice of several all go through here, so that they do
// the same thing.
import 'package:flutter/material.dart';

import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../models.dart';
import '../../../icons.dart';
import '../../../menu.dart';
import '../../../notice.dart';
import '../../section.dart';
import '../people/leave_dialog.dart';

/// The row a chat was pressed in may be gone when the server answers, so what
/// is said and asked afterwards stands on the navigator of the app.
class ListActions {
  ListActions.of(BuildContext context, this.scope)
      : _over = Navigator.of(context, rootNavigator: true).context,
        _l10n = L10n.of(context);

  final SectionScope scope;
  final BuildContext _over;
  final L10n _l10n;

  ChatSummary? _chat(String id) =>
      scope.repository.chats.where((chat) => chat.id == id).firstOrNull;

  void _say(String text, {VoidCallback? undo}) {
    if (!_over.mounted) return;
    showSakinaSnack(
      _over,
      text,
      action: undo == null ? null : _l10n.t('kit.undo'),
      onAction: undo,
    );
  }

  /// Changes one setting of each chat, one after another. The chats it was
  /// changed for; when one is refused it is said, and the rest are left.
  Future<List<String>> _change(
    Iterable<String> ids, {
    bool? muted,
    bool? pinned,
    bool? archived,
  }) async {
    final done = <String>[];
    try {
      for (final id in [...ids]) {
        await scope.repository.changeSettings(
          id,
          muted: muted,
          pinned: pinned,
          archived: archived,
        );
        done.add(id);
      }
    } on ApiException catch (err) {
      _say(_l10n.problem(err));
    }
    return done;
  }

  Future<void> putAside(Iterable<String> ids) =>
      _moved(ids, archived: true, words: 'conversations.archived');

  Future<void> bringBack(Iterable<String> ids) =>
      _moved(ids, archived: false, words: 'conversations.unarchived');

  Future<void> _moved(
    Iterable<String> ids, {
    required bool archived,
    required String words,
  }) async {
    final asked = [...ids];
    final done = await _change(asked, archived: archived);
    if (done.length != asked.length || done.isEmpty) return;
    _say(_l10n.t(words), undo: () => _change(done, archived: !archived));
  }

  Future<void> pin(String id, bool pinned) => _change([id], pinned: pinned);

  Future<void> mute(Iterable<String> ids, bool muted) =>
      _change(ids, muted: muted);

  void markRead(Iterable<String> ids) {
    for (final id in ids) {
      final chat = _chat(id);
      if (chat != null && chat.unread > 0) {
        scope.repository.markRead(id, chat.lastSeq);
      }
    }
  }

  Future<void> leave(String id) async {
    final chat = _chat(id);
    if (chat != null && _over.mounted) await askToLeave(_over, scope, chat);
  }

  /// What can be done with one chat, in the order of its menu. [onPickMore]
  /// is null where chats cannot be chosen.
  List<SakinaMenuItem> itemsFor({
    required String id,
    required bool archived,
    required bool pinned,
    required bool muted,
    required bool unread,
    required bool canLeave,
    required bool channel,
    VoidCallback? onPickMore,
  }) {
    SakinaMenuItem item(
      IconData icon,
      String words,
      VoidCallback act, {
      bool danger = false,
    }) =>
        SakinaMenuItem(
          icon: icon,
          label: _l10n.t(words),
          onTap: act,
          danger: danger,
        );

    return [
      // The archive has no top to be pinned to.
      if (!archived)
        item(
          pinned ? SakinaIcons.unpin : SakinaIcons.pin,
          pinned ? 'conversations.unpin' : 'conversations.pin',
          () => pin(id, !pinned),
        ),
      item(
        muted ? SakinaIcons.unmute : SakinaIcons.mute,
        muted ? 'conversations.unmute' : 'conversations.mute',
        () => mute([id], !muted),
      ),
      if (unread)
        item(SakinaIcons.read, 'conversations.mark_read', () => markRead([id])),
      item(
        archived ? SakinaIcons.unarchive : SakinaIcons.archive,
        archived ? 'conversations.from_archive' : 'conversations.to_archive',
        () => archived ? bringBack([id]) : putAside([id]),
      ),
      if (onPickMore != null)
        item(SakinaIcons.pick, 'conversations.pick_more', onPickMore),
      if (canLeave)
        item(
          SakinaIcons.leave,
          channel ? 'conversations.leave_channel' : 'conversations.leave_group',
          () => leave(id),
          danger: true,
        ),
    ];
  }
}
