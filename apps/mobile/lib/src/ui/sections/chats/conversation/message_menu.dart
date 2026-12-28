import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../bubble.dart';
import '../../../icons.dart';
import '../../../menu.dart';
import '../chat_words.dart';
import 'message_facts.dart';

/// What can be done with a message that was pressed.
///
/// On Android a sheet says whose it is and shows two lines of it. On an iPhone
/// the message itself is [lifted] over the page. Both say when it was sent and
/// how far it has got.
Future<void> showMessageMenu(
  BuildContext pressed, {
  required Message message,
  required String author,
  required bool mine,
  required TickState? tick,
  required List<MessageAct> acts,
  required WidgetBuilder lifted,
  required ValueChanged<MessageAct> onAct,
}) {
  final l10n = L10n.of(pressed);
  return showSakinaMenu(
    pressed,
    title: mine ? l10n.t('conversations.your_message') : author,
    head: _Said(message: message),
    facts: _Facts(message: message, tick: tick),
    lifted: lifted,
    items: [
      for (final act in acts)
        SakinaMenuItem(
          icon: _icon(act),
          label: l10n.t(_word(act)),
          danger: act == MessageAct.delete,
          onTap: () => onAct(act),
        ),
    ],
  );
}

IconData _icon(MessageAct act) => switch (act) {
      MessageAct.again => SakinaIcons.again,
      MessageAct.answer => SakinaIcons.reply,
      MessageAct.copy => SakinaIcons.copy,
      MessageAct.forward => SakinaIcons.forward,
      MessageAct.change => SakinaIcons.edit,
      MessageAct.report => SakinaIcons.flag,
      MessageAct.delete => SakinaIcons.delete,
    };

String _word(MessageAct act) => switch (act) {
      MessageAct.again => 'kit.retry',
      MessageAct.answer => 'kit.reply',
      MessageAct.copy => 'conversations.copy',
      MessageAct.forward => 'conversations.forward',
      MessageAct.change => 'conversations.edit',
      MessageAct.report => 'people.report.do',
      MessageAct.delete => 'conversations.delete',
    };

/// Two lines of what the message says.
class _Said extends StatelessWidget {
  const _Said({required this.message});

  final Message message;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final line = messageLine(L10n.of(context), message);
    final words = Text(
      line.text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: SakinaType.body.copyWith(color: palette.ink),
    );
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: SakinaLayout.of(context).gutter),
      child: line.icon == null
          ? words
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: SakinaSpace.x8,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Icon(line.icon, size: 20, color: palette.ink),
                ),
                Expanded(child: words),
              ],
            ),
    );
  }
}

/// «Сегодня, 08:44. Прочитано».
class _Facts extends StatelessWidget {
  const _Facts({required this.message, required this.tick});

  final Message message;
  final TickState? tick;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final when = dayAndClock(l10n, message.createdAt);
    final tick = this.tick;
    final apple = isApple(context);
    return Padding(
      padding: apple
          ? const EdgeInsets.fromLTRB(14, 8, 14, 6)
          : EdgeInsets.fromLTRB(
              SakinaLayout.of(context).gutter,
              0,
              SakinaLayout.of(context).gutter,
              SakinaSpace.x8,
            ),
      child: Text(
        tick == null ? when : '$when. ${tickWord(l10n, tick)}',
        style: SakinaType.sub.copyWith(color: SakinaPalette.of(context).ink2),
      ),
    );
  }
}
