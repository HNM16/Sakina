// MOTION: ТОБ — the light crosses a message of one's own once, when the server
// has it, and only one that was seen waiting here.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../bubble.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../motion_primitives.dart';
import '../../section.dart';
import '../media/media_content.dart';
import '../swipe_to_reply.dart';
import '../voice/voice_bubble.dart';
import 'link_text.dart';
import 'links.dart';
import 'message_facts.dart';

/// The message an answer is to, as it is quoted.
typedef Quoted = ({
  String author,
  String? authorId,
  String text,
  IconData? icon,

  /// Where a press goes. Null: it is gone.
  int? seq,
});

/// All that is drawn of one message. Two that are equal are drawn alike, so a
/// row whose facts have not changed is not built again.
@immutable
class RowFacts {
  const RowFacts({
    required this.message,
    this.service,
    this.day,
    this.unreadLine = false,
    this.first = false,
    this.mine = false,
    this.chain = BubbleChain.only,
    this.author,
    this.withFaces = false,
    this.face,
    this.faceName = '',
    this.tick,
    this.quoted,
    this.acts = const [],
    this.swipes = false,
    this.rests = false,
    this.links = true,
    this.covered = false,
    this.waits = false,
    this.refusal,
    this.found = false,
    this.lit = false,
    this.who = '',
  });

  final Message message;

  /// The sentence of the service. The rest is not read then.
  final String? service;

  /// The first of a day: its name.
  final String? day;

  /// The first that was unread when the chat was opened.
  final bool unreadLine;

  /// Nothing stands above it.
  final bool first;

  final bool mine;
  final BubbleChain chain;

  /// The name over it, in a group and over the first of a run.
  final String? author;

  /// Others' messages stand beside a column of faces, and [face] is in it at the
  /// last of a run.
  final bool withFaces;
  final PublicUser? face;
  final String faceName;

  final TickState? tick;
  final Quoted? quoted;
  final List<MessageAct> acts;
  final bool swipes;

  /// Something is being recorded in this chat: until that is over a message is
  /// only looked at.
  final bool rests;
  final bool links;

  /// From somebody one has never answered: a picture waits to be asked for.
  final bool covered;

  /// Says under it when it will go.
  final bool waits;

  /// Why the server did not take it, when it said so.
  final String? refusal;
  final bool found;

  /// It was seen on its way here, so the light crosses it when it has arrived.
  final bool lit;

  /// Whose it is, for a screen reader and over the menu.
  final String who;

  /// The same message without anything that can be pressed, as it is lifted over
  /// the page.
  RowFacts get still => RowFacts(
        message: message,
        mine: mine,
        chain: chain,
        author: author,
        tick: tick,
        quoted: switch (quoted) {
          final quoted? => (
              author: quoted.author,
              authorId: quoted.authorId,
              text: quoted.text,
              icon: quoted.icon,
              seq: null,
            ),
          null => null,
        },
        links: links,
        covered: covered,
        who: who,
      );

  @override
  bool operator ==(Object other) =>
      other is RowFacts &&
      identical(other.message, message) &&
      other.service == service &&
      other.day == day &&
      other.unreadLine == unreadLine &&
      other.first == first &&
      other.mine == mine &&
      other.chain == chain &&
      other.author == author &&
      other.withFaces == withFaces &&
      other.face?.id == face?.id &&
      other.face?.avatarKey == face?.avatarKey &&
      other.faceName == faceName &&
      other.tick == tick &&
      other.quoted == quoted &&
      listEquals(other.acts, acts) &&
      other.swipes == swipes &&
      other.rests == rests &&
      other.links == links &&
      other.covered == covered &&
      other.waits == waits &&
      other.refusal == refusal &&
      other.found == found &&
      other.lit == lit &&
      other.who == who;

  @override
  int get hashCode => Object.hash(message.clientId, who, chain, tick, found);
}

/// What a row asks of its page.
abstract class RowHost {
  SectionScope get scope;

  /// [pressed] is a context inside the message.
  void openMenu(BuildContext pressed, RowFacts facts);
  void act(MessageAct act, Message message);
  void openPerson(String userId);
  void openLinkOf(FoundLink link);
  void goTo(int seq);
}

/// How far the messages stand from the sides of the page.
double threadSide(BuildContext context) =>
    math.max(
      0,
      (MediaQuery.sizeOf(context).width - SakinaLayout.readableColumnWidth) / 2,
    ) +
    bubbleSide(context);

/// One message of a chat, with the lines that belong over it and under it.
class MessageRow extends StatelessWidget {
  const MessageRow({super.key, required this.facts, required this.host});

  final RowFacts facts;
  final RowHost host;

  /// The face at the last of a run, and what is between it and the message.
  static const double faceSize = 32;
  static const double faceApart = 8;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final side = threadSide(context);
    final service = facts.service;
    final lined = facts.day != null || facts.unreadLine;

    Widget what;
    if (service != null) {
      what = _ServiceLine(service);
    } else {
      what = SwipeToReply(
        enabled: facts.swipes && !facts.rests,
        onReply: () => host.act(MessageAct.answer, facts.message),
        child: _MessageWithFace(facts: facts, host: host),
      );
      if (facts.found) what = _FoundTone(child: what);
    }

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (facts.day case final day?)
            Padding(
              padding: EdgeInsets.only(
                top: facts.first ? 0 : _overDay,
                bottom: _underLine,
              ),
              child: Text(
                day,
                textAlign: TextAlign.center,
                style: SakinaType.num.copyWith(color: palette.ink2),
              ),
            ),
          if (facts.unreadLine)
            Padding(
              padding: const EdgeInsets.only(top: _overUnread, bottom: _underLine),
              child: Semantics(
                header: true,
                child: Text(
                  l10n.t('kit.new_messages'),
                  textAlign: TextAlign.center,
                  style: SakinaType.label.copyWith(color: palette.accentInk),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.only(
              top: lined || facts.first
                  ? 0
                  : service != null
                      ? 10
                      : bubbleGap(facts.chain),
            ),
            child: what,
          ),
          if (facts.tick == TickState.failed && service == null)
            _NotSent(
              reason: facts.refusal,
              onAgain: facts.acts.contains(MessageAct.again)
                  ? () => host.act(MessageAct.again, facts.message)
                  : null,
            ),
          if (facts.waits) const WaitsForNetwork(),
        ],
      ),
    );
  }

  static const double _overDay = 16;
  static const double _overUnread = 20;
  static const double _underLine = 8;

  /// How far under the upper edge of its row the line of the new messages
  /// stands: a day that begins there is over it.
  static double overUnread(BuildContext context, {String? day, bool first = false}) {
    if (day == null) return _overUnread;
    final painter = TextPainter(
      text: TextSpan(text: day, style: SakinaType.num),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(0, MediaQuery.sizeOf(context).width - threadSide(context) * 2));
    final height = painter.height;
    painter.dispose();
    return (first ? 0 : _overDay) + height + _underLine + _overUnread;
  }
}

/// What somebody did in the group, in the middle of the column.
class _ServiceLine extends StatelessWidget {
  const _ServiceLine(this.sentence);

  final String sentence;

  static const double _widest = 280;

  @override
  Widget build(BuildContext context) => Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _widest),
          child: Text(
            sentence,
            textAlign: TextAlign.center,
            style: SakinaType.sub.copyWith(color: SakinaPalette.of(context).ink2),
          ),
        ),
      );
}

/// Under the last of one's own that waits, while there is no network.
class WaitsForNetwork extends StatelessWidget {
  const WaitsForNetwork({super.key});

  static const EdgeInsets _around = EdgeInsets.fromLTRB(4, 2, 4, 0);

  static TextSpan _text(BuildContext context) => TextSpan(
        text: L10n.of(context).t('conversations.waits_network'),
        style: SakinaType.sub.copyWith(color: SakinaPalette.of(context).ink2),
      );

  /// How high it is in a column [width] wide.
  static double heightFor(BuildContext context, double width) {
    final painter = TextPainter(
      text: _text(context),
      textAlign: TextAlign.end,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: math.max(0, width - _around.horizontal));
    final height = painter.height + _around.vertical;
    painter.dispose();
    return height.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: _around,
        child: Text.rich(_text(context), textAlign: TextAlign.end),
      );
}

/// Under a message the server does not have, and nothing brings there by itself.
class _NotSent extends StatelessWidget {
  const _NotSent({required this.reason, required this.onAgain});

  final String? reason;

  /// Null: where one may not write any more, trying again leads nowhere.
  final VoidCallback? onAgain;

  static const double _least = SakinaLayout.tapTarget;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final again = onAgain;
    final words = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: again == null
                  ? l10n.t('kit.not_sent')
                  : '${l10n.t('kit.not_sent')}. ',
              style: TextStyle(color: palette.lossInk),
            ),
            if (again != null)
              TextSpan(
                text: l10n.t('kit.retry'),
                style: TextStyle(color: palette.ink, fontWeight: FontWeight.w600),
              ),
          ],
        ),
        textAlign: TextAlign.end,
        style: SakinaType.sub,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: again == null ? 0 : _least),
          child: again == null
              ? words
              : SakinaPress(
                  onTap: again,
                  label: l10n.t('app.not_sent_again'),
                  corner: SakinaShape.of(context).control,
                  tone: palette.pressed,
                  child: Align(widthFactor: 1, heightFactor: 1, child: words),
                ),
        ),
        if (reason case final reason?)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
            child: Text(
              reason,
              textAlign: TextAlign.end,
              style: SakinaType.sub.copyWith(color: palette.ink2),
            ),
          ),
      ],
    );
  }
}

/// Gives the message the tone it has under a finger, so that who was taken to it
/// sees which it is.
class _FoundTone extends StatelessWidget {
  const _FoundTone({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = SakinaPalette.of(context);
    return Theme(
      data: theme.copyWith(
        extensions: [
          for (final extension in theme.extensions.values)
            if (extension is! SakinaPalette) extension,
          palette.copyWith(mine: palette.mineIn, theirs: palette.theirsIn),
        ],
      ),
      child: child,
    );
  }
}

class _MessageWithFace extends StatelessWidget {
  const _MessageWithFace({required this.facts, required this.host});

  final RowFacts facts;
  final RowHost host;

  @override
  Widget build(BuildContext context) {
    final bubble = _Message(facts: facts, host: host);
    if (!facts.withFaces) return bubble;
    final face = facts.face;
    const column = MessageRow.faceSize + MessageRow.faceApart;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Padding(padding: const EdgeInsets.only(left: column), child: bubble),
        // The whole column beside the message is pressed, not the 32 of the
        // face. A screen reader finds the people of a group on its page.
        if (face != null)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: column,
            child: ExcludeSemantics(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => host.openPerson(face.id),
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: SakinaFace.person(
                    scope: host.scope,
                    user: face,
                    name: facts.faceName,
                    size: MessageRow.faceSize,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A message as it lies over the page while its menu is open.
class LiftedMessage extends StatelessWidget {
  LiftedMessage({super.key, required RowFacts facts, required this.host})
      : _facts = facts.still;

  final RowFacts _facts;
  final RowHost host;

  @override
  Widget build(BuildContext context) => _Message(facts: _facts, host: host);
}

/// The message itself, in the bubble its sort has.
class _Message extends StatelessWidget {
  const _Message({required this.facts, required this.host});

  final RowFacts facts;
  final RowHost host;

  Message get _message => facts.message;

  Map<CustomSemanticsAction, VoidCallback> _actions(L10n l10n) {
    const words = {
      MessageAct.answer: 'kit.reply',
      MessageAct.copy: 'conversations.copy',
      MessageAct.forward: 'conversations.forward',
      MessageAct.change: 'conversations.edit',
      MessageAct.report: 'people.report.do',
      MessageAct.delete: 'conversations.delete',
    };
    final quoted = facts.quoted;
    final goes = quoted?.seq;
    return {
      if (!facts.rests)
        for (final act in facts.acts)
        if (words[act] case final word?)
          CustomSemanticsAction(label: l10n.t(word)): () => host.act(act, _message),
      if (goes != null)
        CustomSemanticsAction(
          label: l10n.t('conversations.said_reply', {'who': quoted!.author}),
        ): () => host.goTo(goes),
      if (facts.links)
        for (final link in findLinks(wordsOf(_message)))
          CustomSemanticsAction(label: '${l10n.t('app.link_open')} ${link.host}'):
              () => host.openLinkOf(link),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final mine = facts.mine;
    final acts = facts.acts.isNotEmpty && !facts.rests;
    final quoted = facts.quoted;
    final author = facts.author;

    final said = spokenMessage(
      l10n,
      _message,
      who: facts.who,
      answers: quoted?.author,
      tick: facts.tick,
      links: facts.links,
    );

    void menu() => host.openMenu(context, facts);
    final onMenu = acts ? menu : null;

    final stamp = _QuietStamp(
      time: clock(l10n, _message.createdAt),
      tick: facts.tick,
      edited: _message.editedAt != null,
      mine: mine,
    );
    final quote = quoted == null
        ? null
        : SakinaQuote(
            author: quoted.author,
            text: quoted.text,
            icon: quoted.icon,
            mine: mine,
            authorColor: quoted.authorId == null || mine
                ? null
                : authorColor(context, quoted.authorId!),
            onTap: quoted.seq == null ? null : () => host.goTo(quoted.seq!),
          );

    LinkedWords words(String text) => LinkedWords(
          text: text,
          links: facts.links,
          stamp: stamp,
          onLink: host.openLinkOf,
        );

    final voice = _message.isVoice;
    final media = !voice && _message.isMedia;
    final picture = media && MediaContent.isPicture(_message);
    final sound = voice || media && !picture;
    final caption = _message.caption?.trim() ?? '';

    Widget inside = voice
        ? VoiceBubble(scope: host.scope, message: _message, mine: mine, stamp: stamp)
        : media
            ? MediaContent(
                scope: host.scope,
                message: _message,
                mine: mine,
                covered: facts.covered,
                chain: facts.chain,
                stamp: stamp,
                // Its words are in the sentence, and its links among the actions.
                caption: caption.isEmpty ? null : ExcludeSemantics(child: words(caption)),
              )
            : words(_message.text);
    if (quote != null || author != null) {
      inside = SakinaBubbleBody(
        author: author,
        authorColor: author == null ? null : authorColor(context, _message.senderId),
        quote: quote,
        child: inside,
      );
    }
    if (author != null) {
      inside = _Named(
        author: author,
        at: picture
            ? const Offset(8, 3)
            : sound
                ? const Offset(6, 1)
                : Offset.zero,
        onTap: () => host.openPerson(_message.senderId),
        child: inside,
      );
    }
    // Said for all of it. What plays a voice, opens a photo or fetches a file is
    // still found inside.
    final whole = !voice && !media;
    final bubble = SakinaBubble(
      mine: mine,
      chain: facts.chain,
      picture: picture,
      sound: sound,
      label: whole ? said : null,
      onTap: onMenu,
      onLongPress: onMenu,
      actions: _actions(l10n),
      child: whole ? inside : Semantics(label: said, child: inside),
    );
    if (!facts.lit) return bubble;
    return UnconstrainedBox(
      alignment: Alignment.centerRight,
      child: LightPass(
        passed: _message.state == MessageState.sent,
        borderRadius: SakinaShape.of(context).bubble,
        child: bubble,
      ),
    );
  }
}

/// The time and the ticks, which are in the sentence that is said of the whole
/// message.
class _QuietStamp extends SakinaStamp {
  const _QuietStamp({
    required super.time,
    super.tick,
    super.edited,
    super.mine,
  });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: super.build(context));
}

/// Lets the name over a message be pressed: it opens the person.
class _Named extends StatelessWidget {
  const _Named({
    required this.author,
    required this.at,
    required this.onTap,
    required this.child,
  });

  final String author;

  /// Where the name stands in [child]. From its corner on all of it is pressed.
  final Offset at;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          child,
          Positioned(
            left: 0,
            top: 0,
            child: ExcludeSemantics(
              child: SakinaApart(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: at.dx, vertical: at.dy),
                    // As wide as the name and no wider: beside it is the message.
                    child: Visibility.maintain(
                      visible: false,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth:
                              math.max(0, bubbleWidth(context) - SakinaSpace.x12 * 2),
                        ),
                        child: Text(
                          author,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SakinaType.label,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}
