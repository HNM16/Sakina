import 'package:flutter/material.dart';

import '../../../models.dart';
import '../../person.dart';

/// The circle that identifies a chat, in the list and in the header of the
/// conversation.
///
/// A group and a channel get a glyph rather than an initial. That is
/// information, not decoration — a channel you cannot reply in looks exactly
/// like a group until you try to type, and the icon is the only thing that
/// says so before you open it.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    super.key,
    required this.chat,
    required this.title,
    required this.size,
  });

  final ChatSummary chat;

  /// What the chat is called where this circle stands, see [chatTitle].
  final String title;
  final double size;

  @override
  Widget build(BuildContext context) => PersonCircle(
        name: title,
        size: size,
        glyph: chat.isDirect
            ? null
            : chat.isChannel
                ? Icons.campaign_outlined
                : Icons.group_outlined,
      );
}
