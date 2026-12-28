// The sentences the chat screens build from data: what a service line says, what
// a message is in one line, who is typing. What a person or a chat is called is
// in ui/person.dart.
import 'package:flutter/widgets.dart';

import '../../../l10n.dart';
import '../../../models.dart';
import '../../../when.dart';
import '../../icons.dart';
import '../../person.dart';

/// The member of [chat] with this id, when the chat list carries them.
PublicUser? memberOf(ChatSummary? chat, String userId) {
  for (final member in chat?.members ?? const <PublicUser>[]) {
    if (member.id == userId) return member;
  }
  return null;
}

/// A service message in the reader's language, built from its event and the
/// ids it carries. Sentences are built round names; no name is declined.
String serviceLine(
  L10n l10n,
  Message message, {
  required String selfId,
  required bool channel,
  required String Function(String userId) nameFor,
}) {
  final meta = message.payload['meta'] as Map?;
  String? field(String key) {
    final value = meta?[key];
    return value is String && value.isNotEmpty ? value : null;
  }

  final by = message.senderId;
  switch (message.payload['event']) {
    case 'chat_created':
      if (channel) return l10n.t('people.made.channel');
      // "{by} creates the group" cannot be said with "you" in it.
      if (by == selfId) return l10n.t('people.made.group');
      return l10n.t('app.sys_group_created', {'by': nameFor(by)});

    case 'member_added':
      final first = field('first');
      final count = int.tryParse(field('count') ?? '') ?? 1;
      if (first == null) break;
      if (first == selfId && by != selfId) {
        return l10n.t('conversations.sys_added_me', {'by': nameFor(by)});
      }
      if (count > 1) {
        return l10n.t('conversations.sys_added_many', {'n': count});
      }
      if (by == selfId) {
        return l10n.t('conversations.sys_i_added', {'who': nameFor(first)});
      }
      return l10n.t('conversations.sys_added',
          {'by': nameFor(by), 'who': nameFor(first)});

    case 'member_removed':
      final who = field('user_id');
      if (who == null) break;
      if (who == by) {
        return by == selfId
            ? l10n.t('conversations.sys_left_me')
            : l10n.t('conversations.sys_left', {'who': nameFor(who)});
      }
      if (who == selfId) {
        return l10n.t('conversations.sys_removed_me', {'by': nameFor(by)});
      }
      return l10n.t('conversations.sys_removed', {'who': nameFor(who)});

    case 'title_changed':
      final title = field('title');
      if (title == null) break;
      return l10n.t(
        channel ? 'app.sys_channel_renamed' : 'conversations.sys_renamed',
        {'title': title},
      );
  }
  return l10n.t('app.sys_other');
}

/// What a message is in one line: in the list of chats, in the results of a
/// search, in a quote.
///
/// Something that is not text is named by what was written with it, and by what
/// it is when nothing was; [icon] then says what it is in both. A message of
/// the service has its sentence in [service].
({IconData? icon, String text}) messageLine(
  L10n l10n,
  Message message, {
  String Function(Message message)? service,
}) {
  if (message.type == 'system') {
    return (
      icon: null,
      text: service?.call(message) ?? l10n.t('app.sys_other'),
    );
  }
  if (message.isVoice) {
    final length = message.durationMs;
    final words = l10n.t('kit.voice');
    return (
      icon: SakinaIcons.mic,
      text: length == null ? words : '$words, ${lengthWords(length)}',
    );
  }
  if (!message.isMedia) return (icon: null, text: _oneLine(message.text));
  final caption = _oneLine(message.caption ?? '');
  return switch (message.mediaKind) {
    'image' => (
        icon: SakinaIcons.photo,
        text: caption.isEmpty ? l10n.t('kit.photo') : caption,
      ),
    'video' => (
        icon: SakinaIcons.video,
        text: caption.isEmpty ? l10n.t('kit.video') : caption,
      ),
    _ => (
        icon: SakinaIcons.file,
        text:
            caption.isEmpty ? message.mediaName ?? l10n.t('kit.file') : caption,
      ),
  };
}

final _breaks = RegExp(r'\s+');

String _oneLine(String text) => text.trim().replaceAll(_breaks, ' ');

/// The second line of a chat in the list.
@immutable
class ChatLine {
  const ChatLine({
    this.who,
    this.icon,
    required this.text,
    this.isDraft = false,
    this.failed = false,
  });

  /// Whose words they are, or that they are a draft; set before [text] in its
  /// own strength.
  final String? who;
  final IconData? icon;
  final String text;

  /// It was typed here and not sent.
  final bool isDraft;

  /// The last message of this person did not go. Its sign comes in place of
  /// [icon].
  final bool failed;

  /// The whole line, for a screen reader.
  String get words => who == null ? text : '$who: $text';
}

/// What the list says of a chat under its name.
///
/// A message of one's own that did not go comes first, then a draft, then the
/// last message. In a group its author is named, and one's own begins with
/// «Вы»; in a chat of two and in a channel there is nobody to tell apart.
ChatLine chatLine(
  L10n l10n,
  ChatSummary chat, {
  required String selfId,
  required NameOf nameOf,
  Draft? draft,
}) {
  final message = chat.lastMessage;
  final mine = message?.senderId == selfId;
  final failed = mine && message?.state == MessageState.failed;
  if (draft?.voiceMs case final length? when !failed) {
    return ChatLine(
      who: l10n.t('conversations.draft'),
      icon: SakinaIcons.mic,
      text: '${l10n.t('kit.voice')}, ${lengthWords(length)}',
      isDraft: true,
    );
  }
  final typed = _oneLine(draft?.text ?? '');
  if (!failed && typed.isNotEmpty) {
    return ChatLine(
      who: l10n.t('conversations.draft'),
      text: typed,
      isDraft: true,
    );
  }
  if (message == null || message.deleted) return const ChatLine(text: '');

  String name(String id) => personName(
        l10n,
        known: nameOf(id),
        user: memberOf(chat, id),
      );
  final system = message.type == 'system';
  final line = messageLine(
    l10n,
    message,
    service: (message) => serviceLine(
      l10n,
      message,
      selfId: selfId,
      channel: chat.kind == 'channel',
      nameFor: name,
    ),
  );
  return ChatLine(
    who: chat.kind != 'group' || system
        ? null
        : mine
            ? l10n.t('conversations.you')
            : firstNameOf(name(message.senderId)),
    icon: line.icon,
    text: line.text,
    failed: failed,
  );
}

/// The first word of a name, which is what a person is called in one line.
String firstNameOf(String name) {
  final words = name.trim().split(RegExp(r'[\s,]+'));
  return words.isEmpty ? name : words.first;
}

/// Who is typing in [chat], or null when nobody is.
///
/// In a chat of two the word alone; in a group the name of one of them before
/// it. The word is tied to the name by a no-break space, so that `SakinaLine`
/// makes the name shorter and never the word.
String? typingWords(
  L10n l10n,
  ChatSummary chat, {
  required List<String> typing,
  required NameOf nameOf,
}) {
  if (typing.isEmpty) return null;
  final word = l10n.t('typing');
  if (chat.kind == 'direct') return word;
  final who = typing.first;
  final name = personName(l10n, known: nameOf(who), user: memberOf(chat, who));
  return '${firstNameOf(name)}\u00a0$word';
}
