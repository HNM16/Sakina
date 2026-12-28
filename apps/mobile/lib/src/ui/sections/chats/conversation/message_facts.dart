// What is true of a message in its chat: whether it runs on from the one before,
// what can be done with it, how far it has got, and how it is said aloud. Nothing
// here is drawn.
import '../../../../l10n.dart';
import '../../../../models.dart';
import '../../../../when.dart';
import '../../../bubble.dart';
import '../chat_words.dart';
import 'links.dart';

/// Messages of one writer stand together while no more than this lies between
/// two of them.
const runBreak = Duration(minutes: 5);

/// How long the words of a message can be changed. The server takes a change for
/// an hour more, so that one made at the last minute still arrives.
const changedWithin = Duration(hours: 48);

/// A line of the service, not somebody's words.
bool isService(Message message) => message.type == 'system';

bool sameDay(DateTime a, DateTime b) {
  final x = a.toLocal(), y = b.toLocal();
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

/// Whether [message] runs on from [before], which stands right above it.
bool runsOn(Message? before, Message message) =>
    before != null &&
    !isService(before) &&
    !isService(message) &&
    before.senderId == message.senderId &&
    sameDay(before.createdAt, message.createdAt) &&
    message.createdAt.difference(before.createdAt).abs() <= runBreak;

BubbleChain chainOf({required bool fromAbove, required bool goesOn}) => switch ((fromAbove, goesOn)) {
      (false, false) => BubbleChain.only,
      (false, true) => BubbleChain.first,
      (true, true) => BubbleChain.middle,
      (true, false) => BubbleChain.last,
    };

/// How far a message of one's own has got. [othersRead] is null where nobody
/// tells: in a channel.
TickState tickOf(Message message, {required int? othersRead, required bool online}) {
  switch (message.state) {
    case MessageState.failed:
      return TickState.failed;
    case MessageState.pending:
      return online ? TickState.sending : TickState.waiting;
    case MessageState.sent:
      final seq = message.seq;
      return seq != null && othersRead != null && seq <= othersRead
          ? TickState.read
          : TickState.sent;
  }
}

/// What can be done with a message, in the order of its menu.
enum MessageAct { again, answer, copy, forward, change, report, delete }

/// The words that can be copied and changed. Empty for a voice, and for a photo
/// nobody wrote anything to.
String wordsOf(Message message) => switch (message.type) {
      'text' => message.text,
      'media' => message.caption ?? '',
      _ => '',
    };

/// Everything that works on [message] now, and nothing else: what does not is
/// not offered and not explained.
///
/// [fieldFree] is false while a recording is in the field: then no message is
/// changed there. [here] is false once this person is no longer in the group: then only what
/// needs nobody else is left.
List<MessageAct> actsOf(
  Message message, {
  required String selfId,
  required ChatKindOf kind,
  required bool canWrite,
  bool fieldFree = true,
  required bool stranger,
  required bool here,
  required DateTime now,
}) {
  if (message.deleted || isService(message)) return const [];
  final mine = message.senderId == selfId;
  final words = wordsOf(message).trim().isNotEmpty;
  final known = message.seq != null;
  final channel = kind == ChatKindOf.channel;
  return [
    if (message.state == MessageState.failed && canWrite && here) MessageAct.again,
    if (known && here && canWrite && !channel) MessageAct.answer,
    if (words) MessageAct.copy,
    // What is not of words is given on by the server, to its members only.
    if (known && (here || message.type == 'text')) MessageAct.forward,
    if (mine &&
        here &&
        canWrite &&
        fieldFree &&
        words &&
        // What has not left yet is nobody else's to have read.
        (!known || now.difference(message.createdAt) < changedWithin))
      MessageAct.change,
    if (!mine && known && here && (kind != ChatKindOf.direct || stranger)) MessageAct.report,
    if (!channel && (here || !known)) MessageAct.delete,
  ];
}

/// The sort of a chat, as the rows of a menu ask for it.
enum ChatKindOf {
  direct,
  group,
  channel;

  static ChatKindOf of(ChatSummary chat) => chat.isChannel
      ? channel
      : chat.isGroup
          ? group
          : direct;
}

/// A message in one breath, the way it is said to somebody who hears the screen:
/// who and when, what it answers, what it is, and how it stands.
String spokenMessage(
  L10n l10n,
  Message message, {
  required String who,
  required String? answers,
  required TickState? tick,
  required bool links,
}) {
  final what = _spokenWhat(l10n, message, links: links);
  return [
    '$who, ${clock(l10n, message.createdAt)}: '
        '${answers == null ? '' : '${l10n.t('conversations.said_reply', {'who': answers})}, '}$what',
    if (message.editedAt != null) l10n.t('kit.edited'),
    if (tick != null) _small(tickWord(l10n, tick)),
  ].join(', ');
}

String tickWord(L10n l10n, TickState tick) => l10n.t(switch (tick) {
      TickState.waiting => 'conversations.waits_network',
      TickState.sending => 'kit.tick.sending',
      TickState.sent => 'kit.tick.sent',
      TickState.read => 'kit.tick.read',
      TickState.failed => 'kit.not_sent',
    });

String _spokenWhat(L10n l10n, Message message, {required bool links}) {
  if (message.isMedia) {
    final caption = (message.caption ?? '').trim();
    final length = message.durationMs;
    final name = message.mediaName;
    final what = switch (message.mediaKind) {
      'image' => l10n.t('kit.photo'),
      'video' => length == null
          ? l10n.t('kit.video')
          : '${l10n.t('kit.video')}, ${lengthWords(length)}',
      _ => name == null ? l10n.t('kit.file') : '${l10n.t('kit.file')}, $name',
    };
    return caption.isEmpty ? what : '$what. ${_spokenWords(l10n, caption, links: links)}';
  }
  if (!message.isVoice && message.type == 'text') {
    return _spokenWords(l10n, message.text, links: links);
  }
  return messageLine(l10n, message).text;
}

/// An address is said by the name of its site: letter by letter it would take
/// longer than the message.
String _spokenWords(L10n l10n, String text, {required bool links}) {
  final found = links ? findLinks(text) : const <FoundLink>[];
  if (found.isEmpty) return text;
  final said = StringBuffer();
  var at = 0;
  for (final link in found) {
    said
      ..write(text.substring(at, link.start))
      ..write('${l10n.t('app.link_spoken')} ${link.host}');
    at = link.end;
  }
  said.write(text.substring(at));
  return said.toString();
}

String _small(String words) =>
    words.isEmpty ? words : words[0].toLowerCase() + words.substring(1);
