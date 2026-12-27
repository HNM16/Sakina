// The sentences the chat screens build from data: what a chat is called and
// what a service line says. What a person is called is in ui/person.dart.
import '../../../l10n.dart';
import '../../../models.dart';
import '../../person.dart';

/// The last name known for a person, or null when there never was one.
typedef NameOf = String? Function(String userId);

/// The member of [chat] with this id, when the chat list carries them.
PublicUser? memberOf(ChatSummary? chat, String userId) {
  for (final member in chat?.members ?? const <PublicUser>[]) {
    if (member.id == userId) return member;
  }
  return null;
}

/// What a chat is called: its title, the other person in a direct chat, or the
/// saved messages.
String chatTitle(
  L10n l10n,
  ChatSummary chat, {
  required String selfId,
  required NameOf nameOf,
}) {
  final title = chat.title;
  if (title != null && title.trim().isNotEmpty) return title;
  final others = chat.members.where((m) => m.id != selfId).toList();
  if (others.isEmpty) return l10n.t('kit.saved');
  return others
      .map((m) => personName(l10n, known: nameOf(m.id), user: m))
      .join(', ');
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
      return l10n.t(
          'conversations.sys_added', {'by': nameFor(by), 'who': nameFor(first)});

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
