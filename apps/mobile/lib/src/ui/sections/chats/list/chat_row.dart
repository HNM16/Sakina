// A chat in the list and in the archive: what its row says, and how it is drawn.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../photo_store.dart';
import '../../../../text_size.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../bubble.dart' show TickState;
import '../../../face.dart';
import '../../../icons.dart';
import '../../../indicators.dart';
import '../../../person.dart';
import '../../../row.dart';
import '../chat_words.dart';

/// Everything a row shows, so that a row is built again only when one of these
/// changes.
@immutable
class ChatRowData {
  const ChatRowData({
    required this.id,
    required this.name,
    String? faceName,
    required this.faceId,
    required this.photoKey,
    required this.room,
    required this.time,
    required this.who,
    required this.icon,
    required this.kindWord,
    required this.text,
    required this.draft,
    required this.failed,
    required this.typing,
    required this.tick,
    required this.muted,
    required this.pinned,
    required this.unread,
    required this.canLeave,
    required this.channel,
    this.picked,
    this.hit,
  }) : faceName = faceName ?? name;

  /// [archived]: the row stands in the archive, where nothing is pinned.
  factory ChatRowData.of(
    L10n l10n,
    ChatRepository repository,
    ChatSummary chat, {
    bool archived = false,
    bool? picked,
  }) {
    final selfId = repository.selfId;
    final name = chatTitle(l10n, chat, selfId: selfId, nameOf: repository.nameOf);
    final other = chat.isDirect
        ? chat.members.where((member) => member.id != selfId).firstOrNull
        : null;
    final draft = repository.draftOf(chat.id);
    final message = chat.lastMessage;
    var line = chatLine(
      l10n,
      chat,
      selfId: selfId,
      nameOf: repository.nameOf,
      draft: draft,
    );

    final typing = line.failed || line.isDraft
        ? null
        : typingWords(
            l10n,
            chat,
            typing: repository.typingIn(chat.id),
            nameOf: repository.nameOf,
          );
    // The message stays what the row is measured by: while somebody types, their
    // words lie in its place and the row keeps its height.
    if (!line.isDraft &&
        (message == null ? chat.lastSeq > 0 : message.deleted)) {
      line = ChatLine(text: l10n.t('conversations.message_deleted'));
    }

    // A tick is about the last message, so there is none where the line is
    // about something else.
    final said = typing == null &&
        !line.isDraft &&
        message != null &&
        !message.deleted &&
        message.type != 'system' &&
        message.senderId == selfId &&
        !(chat.isDirect && other == null);
    final tick = !said || line.failed
        ? null
        : message.state == MessageState.pending
            ? TickState.waiting
            : (message.seq ?? 0) > 0 && message.seq! <= chat.othersReadUpToSeq
                ? TickState.read
                : TickState.sent;

    final at = message?.createdAt ?? draft?.at;
    final kindWord = line.icon == null || message == null || message.isVoice
        ? null
        : switch (message.mediaKind) {
            'image' => l10n.t('kit.photo'),
            'video' => l10n.t('kit.video'),
            _ => l10n.t('kit.file'),
          };

    return ChatRowData(
      id: chat.id,
      name: name,
      faceId: other?.id ?? chat.id,
      photoKey: chat.isDirect ? other?.avatarKey : chat.avatarKey,
      room: !chat.isDirect,
      time: at == null ? '' : listTime(l10n, at),
      who: line.who,
      icon: line.icon,
      kindWord: kindWord == line.text ? null : kindWord,
      text: line.text,
      draft: line.isDraft,
      failed: line.failed,
      typing: typing,
      tick: tick,
      muted: chat.muted,
      pinned: chat.pinned && !archived,
      unread: chat.unread,
      canLeave: !chat.isDirect && chat.role != 'owner',
      channel: chat.isChannel,
      picked: picked,
    );
  }

  final String id;
  final String name;

  /// Whose letter stands in the face: the name, unless the row calls somebody
  /// something else, as it says «Вы» of oneself.
  final String faceName;
  final String faceId;
  final String? photoKey;
  final bool room;
  final String time;
  final String? who;
  final IconData? icon;

  /// What [icon] means, when the words beside it do not say it.
  final String? kindWord;
  final String text;
  final bool draft;
  final bool failed;

  /// That somebody is typing, said in the place of the last message.
  final String? typing;
  final TickState? tick;
  final bool muted;
  final bool pinned;
  final int unread;

  /// A group or a channel that is not this person's own.
  final bool canLeave;
  final bool channel;

  /// Null: chats are not being chosen.
  final bool? picked;

  /// The part of [text] that was looked for, in a result of a search.
  final TextRange? hit;

  /// The row as one sentence: the name, what waits, the last message, its time
  /// and what the signs say.
  String sentence(L10n l10n) {
    final said = typing ??
        [if (who != null) '$who:', if (kindWord != null) '$kindWord,', text]
            .join(' ');
    return [
      name,
      if (unread > 0) l10n.t('kit.unread', {'n': unread}),
      if (failed) l10n.t('kit.not_sent'),
      if (said.isNotEmpty) said,
      switch (tick) {
        null => null,
        TickState.waiting || TickState.sending => l10n.t('kit.tick.sending'),
        TickState.sent => l10n.t('kit.tick.sent'),
        TickState.read => l10n.t('kit.tick.read'),
        TickState.failed => l10n.t('kit.not_sent'),
      },
      if (time.isNotEmpty) time,
      if (muted) l10n.t('kit.muted'),
      if (pinned) l10n.t('kit.pinned'),
    ].nonNulls.join(', ');
  }

  List<Object?> get _parts => [
        id,
        name,
        faceName,
        faceId,
        photoKey,
        room,
        time,
        who,
        icon,
        kindWord,
        text,
        draft,
        failed,
        typing,
        tick,
        muted,
        pinned,
        unread,
        canLeave,
        channel,
        picked,
        hit,
      ];

  @override
  bool operator ==(Object other) {
    if (other is! ChatRowData) return false;
    final mine = _parts;
    final theirs = other._parts;
    for (var i = 0; i < mine.length; i++) {
      if (mine[i] != theirs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_parts);
}

/// The row of one chat, 72 high, that can be pressed and held.
class ListChatRow extends StatelessWidget {
  const ListChatRow({
    super.key,
    required this.data,
    required this.photos,
    this.onTap,
    this.onHold,
    this.actions,
  });

  final ChatRowData data;
  final PhotoStore photos;
  final VoidCallback? onTap;

  /// Told the place of the row, which a menu lifts.
  final void Function(BuildContext pressed)? onHold;

  /// What a finger does with a swipe or a menu, for a screen reader.
  final Map<CustomSemanticsAction, VoidCallback>? actions;

  static const double least = 72;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    return SakinaPress(
      onTap: onTap,
      onLongPress: onHold == null ? null : () => onHold!(context),
      tone: apple ? palette.raised : palette.pressed,
      held: apple ? null : SakinaShape.of(context).held,
      label: data.sentence(L10n.of(context)),
      button: data.picked == null,
      checked: data.picked,
      actions: actions,
      child: ChatRowBody(data: data, photos: photos),
    );
  }
}

/// What a row draws.
class ChatRowBody extends StatelessWidget {
  const ChatRowBody({super.key, required this.data, required this.photos});

  final ChatRowData data;
  final PhotoStore photos;

  static const double faceSide = 52;
  static const double _sign = 16;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final layout = SakinaLayout.of(context);
    final large = SakinaTextSize.isLarge(context);

    // The sign of a muted chat stands in the middle of the first line.
    final line = MediaQuery.textScalerOf(context).scale(22);
    final title = Row(
      spacing: SakinaSpace.x4,
      crossAxisAlignment:
          large ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            data.name,
            maxLines: large ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            // The sign of a muted chat stands right after the words.
            textWidthBasis: TextWidthBasis.longestLine,
            style: SakinaType.row.copyWith(color: palette.ink),
          ),
        ),
        if (data.muted)
          Padding(
            padding: EdgeInsets.only(top: large ? (line - _sign) / 2 : 0),
            child: Icon(SakinaIcons.mute, size: _sign, color: palette.mountain),
          ),
      ],
    );

    final trailing = <Widget>[
      if (data.pinned)
        Icon(SakinaIcons.pinned, size: _sign, color: palette.saffron),
      if (data.unread > 0) UnreadBadge(count: data.unread, quiet: data.muted),
    ];
    final trail = trailing.isEmpty
        ? null
        : Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: trailing);

    final body = SakinaType.body.copyWith(
      color: data.unread > 0 ? palette.ink : palette.ink2,
    );
    final sign = data.failed
        ? Icon(SakinaIcons.failed, size: _sign, color: palette.loss)
        : data.icon == null
            ? null
            : Icon(data.icon, size: _sign, color: palette.ink2);
    // The sign stands by the first line.
    final signTop = math.max(0.0, MediaQuery.textScalerOf(context).scale(11) - 8);

    final time = data.time.isEmpty ? null : _Time(data: data);

    final Widget text;
    if (large) {
      text = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          title,
          _LargePreview(
            data: data,
            style: body,
            sign: sign,
            signTop: signTop,
            time: time,
            trail: trail,
          ),
        ],
      );
    } else {
      text = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: SakinaSpace.x8,
            children: [
              Expanded(child: title),
              if (time != null) time,
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 22),
            child: Row(
              spacing: SakinaSpace.x8,
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: SakinaSpace.x4,
                    children: [
                      if (sign != null && data.typing == null)
                        Padding(
                          padding: EdgeInsets.only(top: signTop),
                          child: sign,
                        ),
                      Expanded(
                        child: data.typing != null
                            // The name gives way, never the word.
                            ? SakinaLine(data.typing!, style: body)
                            : Text.rich(
                                _spans(context, data),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: body,
                              ),
                      ),
                    ],
                  ),
                ),
                if (trail != null) trail,
              ],
            ),
          ),
        ],
      );
    }

    final face = switch (data.picked) {
      true => _Picked(room: data.room),
      _ => SakinaFace(
          photos: photos,
          id: data.faceId,
          name: data.faceName,
          photoKey: data.photoKey,
          size: faceSide,
          room: data.room,
        ),
    };

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: ListChatRow.least),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: layout.gutter, vertical: 10),
        child: Row(
          spacing: SakinaSpace.x12,
          children: [
            ExcludeSemantics(child: face),
            Expanded(child: text),
          ],
        ),
      ),
    );
  }
}

/// Whose words, when [who], and the words from [from] to [to], with what was
/// looked for in its own strength.
TextSpan _spans(
  BuildContext context,
  ChatRowData data, {
  bool who = true,
  int from = 0,
  int? to,
}) {
  final palette = SakinaPalette.of(context);
  final end = to ?? data.text.length;
  final hit = data.hit;
  final first = hit == null ? end : hit.start.clamp(from, end);
  final last = hit == null ? end : hit.end.clamp(from, end);
  return TextSpan(children: [
    if (who && data.who != null)
      TextSpan(
        text: '${data.who}: ',
        style: TextStyle(color: data.draft ? palette.lossInk : palette.ink),
      ),
    if (first > from) TextSpan(text: data.text.substring(from, first)),
    if (last > first)
      TextSpan(
        text: data.text.substring(first, last),
        style: TextStyle(color: palette.ink, fontWeight: FontWeight.w600),
      ),
    if (end > last) TextSpan(text: data.text.substring(last, end)),
  ]);
}

/// The time of the last message, with the tick of one's own before it.
class _Time extends StatelessWidget {
  const _Time({required this.data});

  final ChatRowData data;

  static const double _tick = 16;
  static const double _apart = 3;

  /// The room it takes in one line.
  static double widthOf(BuildContext context, ChatRowData data) {
    if (data.time.isEmpty) return 0;
    final words = _measure(context, data.time, SakinaType.num);
    return words + (data.tick == null ? 0 : _tick + _apart);
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final words = Text(
      data.time,
      maxLines: 1,
      softWrap: false,
      style: SakinaType.num.copyWith(color: palette.ink2),
    );
    final tick = data.tick;
    if (tick == null) return words;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _apart,
      children: [
        // In the middle of the figures. The time is what stands on the line of
        // the name, so the sign has no line to say.
        WithoutLine(
          child: Icon(
            switch (tick) {
              TickState.read => SakinaIcons.readTicks,
              TickState.sent => SakinaIcons.sent,
              _ => SakinaIcons.waiting,
            },
            size: _tick,
            color: palette.ink2,
          ),
        ),
        words,
      ],
    );
  }
}

double _measure(BuildContext context, String words, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: words,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// The second line where letters are large: time, pin and number stand at its
/// end. When not two words of the message would be seen beside them, the message
/// takes a second line, and they stand at the end of that.
class _LargePreview extends StatelessWidget {
  const _LargePreview({
    required this.data,
    required this.style,
    required this.sign,
    required this.signTop,
    required this.time,
    required this.trail,
  });

  final ChatRowData data;
  final TextStyle style;
  final Widget? sign;
  final double signTop;
  final Widget? time;
  final Widget? trail;

  static const double _signRoom = 20;

  @override
  Widget build(BuildContext context) {
    var meta = _Time.widthOf(context, data);
    if (data.pinned) meta += 16;
    if (data.unread > 0) {
      final count = data.unread > 999 ? '999+' : '${data.unread}';
      meta += math.max(
        math.max(20.0, MediaQuery.textScalerOf(context).scale(16)),
        _measure(context, count, SakinaType.num) + 12,
      );
      if (data.pinned) meta += 6;
    }
    if (time != null && trail != null) meta += SakinaSpace.x8;

    final end = time == null && trail == null
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            spacing: SakinaSpace.x8,
            children: [if (time != null) time!, if (trail != null) trail!],
          );

    final message = LayoutBuilder(
      builder: (context, room) {
        final words = room.maxWidth - (sign == null ? 0 : _signRoom);
        final beside = words - (end == null ? 0 : meta + SakinaSpace.x8);
        // Where the second line begins in the message; null when one line does.
        final cut = _split(context, words: words, beside: beside);

        Widget line(InlineSpan span, {bool dots = true}) => Text.rich(
              span,
              maxLines: 1,
              softWrap: false,
              overflow: dots ? TextOverflow.ellipsis : TextOverflow.clip,
              style: style,
            );
        final last = Row(
          spacing: SakinaSpace.x8,
          children: [
            Expanded(
              child: line(
                _spans(context, data, who: cut == null, from: cut ?? 0),
              ),
            ),
            if (end != null) end,
          ],
        );
        final both = cut == null
            ? last
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  line(_spans(context, data, to: cut), dots: false),
                  last,
                ],
              );
        if (sign == null) return both;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: SakinaSpace.x4,
          children: [
            Padding(padding: EdgeInsets.only(top: signTop), child: sign),
            Expanded(child: both),
          ],
        );
      },
    );

    final typing = data.typing;
    if (typing == null) return message;
    return Stack(
      children: [
        // It holds the height of the row.
        Visibility(
          visible: false,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: message,
        ),
        // The time of the last message gives its room to the words.
        Positioned.fill(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: SakinaSpace.x8,
            children: [
              Expanded(child: SakinaLine(typing, style: style)),
              if (trail != null) trail!,
            ],
          ),
        ),
      ],
    );
  }

  int? _split(
    BuildContext context, {
    required double words,
    required double beside,
  }) {
    final prefix = data.who == null ? '' : '${data.who}: ';
    final whole = '$prefix${data.text}';
    if (_measure(context, whole, style) <= beside) return null;

    final two = RegExp(r'^\s*\S+(\s+\S+)?').firstMatch(data.text)?.group(0);
    final dots = MediaQuery.textScalerOf(context).scale(16);
    if (two == null || _measure(context, '$prefix$two', style) + dots <= beside) {
      return null;
    }

    final painter = TextPainter(
      text: TextSpan(
        text: whole,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(0, words));
    final at = painter.getLineBoundary(const TextPosition(offset: 0)).end;
    painter.dispose();
    // A first word too long for what follows the name goes down whole; a
    // message that fits one line leaves the second to the time and the number.
    return (at - prefix.length).clamp(0, data.text.length);
  }
}

/// The mark of a chat that is chosen, in the place of its picture.
class _Picked extends StatelessWidget {
  const _Picked({required this.room});

  final bool room;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    const side = ChatRowBody.faceSide;
    return SizedBox.square(
      dimension: side,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.accent,
          borderRadius: BorderRadius.circular(
            room ? SakinaShape.room(side) : side / 2,
          ),
        ),
        child: Icon(SakinaIcons.sent, size: 24, color: palette.onAccent),
      ),
    );
  }
}
