// The menu of a chat: on an iPhone out of its row, which is lifted, and on
// Android as a sheet.
import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../models.dart';
import '../../../menu.dart';
import '../../section.dart';
import 'chat_row.dart';
import 'list_actions.dart';

/// Shows what can be done with [chat]. [context] is that of the row that was
/// pressed. [onPickMore] starts choosing several chats, where that can be done.
Future<void> showChatMenu(
  BuildContext context,
  SectionScope scope,
  ChatSummary chat, {
  VoidCallback? onPickMore,
}) {
  final data = ChatRowData.of(
    L10n.of(context),
    scope.repository,
    chat,
    archived: chat.archived,
  );
  return showSakinaMenu(
    context,
    title: data.name,
    items: ListActions.of(context, scope).itemsFor(
      id: chat.id,
      archived: chat.archived,
      pinned: chat.pinned,
      muted: chat.muted,
      unread: chat.unread > 0,
      canLeave: data.canLeave,
      channel: chat.isChannel,
      onPickMore: chat.archived ? null : onPickMore,
    ),
    lifted: (context) => ChatRowBody(data: data, photos: scope.photos),
  );
}
