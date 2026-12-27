import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../l10n.dart';
import '../../../layout.dart';
import '../../../models.dart';
import '../../../motion.dart';
import '../../../theme.dart';
import '../../sheet.dart';

/// What a long press on a message can offer.
///
/// Only what works for the message pressed is shown: words can be copied where
/// there are words, a message that did not go can be sent again or deleted.
/// Forward and reactions are D2 and D5 in `docs/BACKLOG.md` and will slot in
/// beside these — the menu is built as a list so another entry costs nothing.
enum MessageAction { retry, reply, copy, delete }

/// The menu of a message: whose it is, what it says, when it was written and
/// whether it went, and under that what can be done with it. The message is
/// said again because the conversation goes on behind the sheet, and the one
/// that was pressed may not be in view any more.
///
/// With nothing to offer, nothing opens.
Future<MessageAction?> showMessageActions(
  BuildContext context, {
  required Message message,
  required String title,
  required String facts,
  required List<MessageAction> actions,
}) {
  if (actions.isEmpty) return Future.value();
  SakinaHaptics.pressed(context);

  return showSakinaSheet<MessageAction>(
    context,
    builder: (sheetContext) {
      final l10n = L10n.of(sheetContext);
      final layout = SakinaLayout.of(sheetContext);
      final palette = SakinaPalette.of(sheetContext);
      final text = Theme.of(sheetContext).textTheme;

      final icon = !message.isMedia
          ? null
          : switch (message.mediaKind) {
              'image' => Icons.image_outlined,
              'video' => Icons.play_circle_outline,
              _ => Icons.insert_drive_file_outlined,
            };

      Widget row(MessageAction action) {
        final (sign, words) = switch (action) {
          MessageAction.retry => (Icons.refresh, l10n.t('kit.retry')),
          MessageAction.reply => (Icons.reply, l10n.t('kit.reply')),
          MessageAction.copy => (
              Icons.copy_outlined,
              l10n.t('conversations.copy')
            ),
          MessageAction.delete => (
              Icons.delete_outline,
              l10n.t('conversations.delete')
            ),
        };
        final loss = action == MessageAction.delete ? palette.lossInk : null;
        return ListTile(
          leading: Icon(sign, color: loss),
          title: Text(words, style: TextStyle(color: loss)),
          minTileHeight: SakinaLayout.tapTarget,
          onTap: () => Navigator.of(sheetContext).pop(action),
        );
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(layout.gutter, 0, layout.gutter, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: text.titleMedium),
                ),
                const SizedBox(height: SakinaSpace.x8),
                Row(
                  children: [
                    if (icon != null) ...[
                      Icon(icon, size: 20, color: palette.ink2),
                      const SizedBox(width: SakinaSpace.x8),
                    ],
                    Expanded(
                      child: Text(
                        message.previewText(l10n.t),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodyMedium,
                      ),
                    ),
                  ],
                ),
                Text(facts, style: text.bodySmall?.copyWith(color: palette.ink2)),
              ],
            ),
          ),
          for (final action in actions) row(action),
          SizedBox(height: layout.gap),
        ],
      );
    },
  );
}

final _time = DateFormat.Hm();
final _date = DateFormat('dd.MM.yyyy');

/// When a message was written: the day and the time.
String writtenAt(L10n l10n, DateTime at, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime.utc(today.year, today.month, today.day)
      .difference(DateTime.utc(at.year, at.month, at.day))
      .inDays;
  final day = switch (days) {
    0 => l10n.t('kit.today'),
    1 => _capital(l10n.t('kit.yesterday')),
    _ => _date.format(at),
  };
  return '$day, ${_time.format(at)}';
}

String _capital(String word) => word[0].toUpperCase() + word.substring(1);

/// Opens the menu of a message with a long press, and does what is chosen.
class LongPressActions extends StatelessWidget {
  const LongPressActions({
    super.key,
    required this.message,
    required this.title,
    required this.state,
    required this.child,
    required this.onReply,
    this.onRetry,
    this.onDelete,
  });

  final Message message;

  /// Whose message it is.
  final String title;

  /// Whether it went. Null for a message of somebody else.
  final String? state;
  final Widget child;

  /// Null where nothing can be answered.
  final VoidCallback? onReply;

  /// Set for a message of mine that did not go.
  final VoidCallback? onRetry;
  final VoidCallback? onDelete;

  /// The words there are to copy. A photo may have none.
  String? get _words => message.type == 'text' ? message.text : message.caption;

  List<MessageAction> get _actions => [
        if (onRetry != null) MessageAction.retry,
        if (onReply != null) MessageAction.reply,
        if (_words?.isNotEmpty ?? false) MessageAction.copy,
        if (onDelete != null) MessageAction.delete,
      ];

  Future<void> _open(BuildContext context) async {
    final l10n = L10n.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final action = await showMessageActions(
      context,
      message: message,
      title: title,
      facts: [writtenAt(l10n, message.createdAt), state].nonNulls.join('. '),
      actions: _actions,
    );
    switch (action) {
      case MessageAction.reply:
        onReply?.call();
      case MessageAction.retry:
        onRetry?.call();
      case MessageAction.delete:
        onDelete?.call();
      case MessageAction.copy:
        await Clipboard.setData(ClipboardData(text: _words ?? ''));
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.t('conversations.copied'))),
        );
      case null:
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onLongPress: _actions.isEmpty ? null : () => unawaited(_open(context)),
        behavior: HitTestBehavior.opaque,
        child: child,
      );
}
