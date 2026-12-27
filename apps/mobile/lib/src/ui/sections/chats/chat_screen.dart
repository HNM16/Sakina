// MOTION: ENTRANCE — the one bubble the user just sent lifts out of the
// composer. Exactly one, never every arriving message.
// MOTION: НАФАС — my bubble until the server has it, and the strip that
// breathes while an older page loads.
// MOTION: ТОБ — the light crosses my bubble once, when the server has it.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../api_exception.dart';
import '../../../chat_repository.dart';
import '../../../l10n.dart';
import '../../../l10n_problems.dart';
import '../../../layout.dart';
import '../../../media_service.dart';
import '../../../models.dart';
import '../../../motion.dart';
import '../../../socket_client.dart';
import '../../../theme.dart';
import '../../person.dart';
import 'chat_avatar.dart';
import 'chat_info_screen.dart';
import 'chat_words.dart';
import 'connection_notice.dart';
import 'conversation_list.dart';
import '../../indicators.dart';
import 'media_bubble.dart';
import 'message_actions.dart';
import '../../motion_primitives.dart';
import 'chat_sheets.dart';
import '../../skeletons.dart';
import 'swipe_to_reply.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.repository,
    required this.chatId,
    required this.media,
  });

  final ChatRepository repository;
  final String chatId;
  final MediaService media;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _list = GlobalKey<ConversationListState>();
  final _field = GlobalKey();
  final _uuid = const Uuid();

  /// The message being replied to, from a swipe or the long-press menu.
  Message? _replyingTo;

  /// The client id of the message this screen just sent.
  ///
  /// A2 animates exactly one bubble — the one the user caused. Animating every
  /// newly-arrived message would mean the list jumps around whenever the other
  /// person is talking, which is motion nobody asked for.
  String? _justSent;

  /// My messages that were seen still waiting while this screen was open. The
  /// light crosses these, and no others, when the server has them.
  final _seenPending = <String>{};

  /// The newest number this screen has said was read.
  int _readUpTo = 0;

  @override
  void initState() {
    super.initState();
    // Tells the repository which chat is on screen, so it only keeps this
    // chat's history in memory and loads it if this is the first open.
    unawaited(widget.repository.openChat(widget.chatId));
  }

  /// The oldest message on the phone is near.
  ///
  /// Cheap to call on every scroll frame: the repository returns immediately
  /// when a page is already in flight or the server has said there is no more.
  void _loadOlder() {
    final repository = widget.repository;
    if (repository.historyLoading(widget.chatId) ||
        !repository.hasMoreHistory(widget.chatId)) {
      return;
    }
    unawaited(repository.loadOlderMessages(widget.chatId));
  }

  @override
  void dispose() {
    widget.repository.closeChat(widget.chatId);
    _controller.dispose();
    super.dispose();
  }

  /// Says "read" whenever the newest message on this screen changes: history
  /// arrives after the first frame, and messages arrive while it is open.
  void _markRead(List<Message> messages) {
    // The list is kept in seq order, so the highest seq is the last one that
    // has been acked. Folding over every message to rediscover that was O(n)
    // work on a hot path.
    for (var i = messages.length - 1; i >= 0; i -= 1) {
      final seq = messages[i].seq;
      if (seq == null) continue;
      if (seq <= _readUpTo) return;
      _readUpTo = seq;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.repository.markRead(widget.chatId, seq);
      });
      return;
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;

    // The lightest tick available. This fires fifty times an evening, and
    // anything heavier becomes fatigue rather than confirmation.
    SakinaHaptics.sent(context);

    await _write(text, (clientId, replyTo) => widget.repository.sendPayload(
          widget.chatId,
          {
            'type': 'text',
            'text': text,
            if (replyTo != null) 'reply_to_seq': replyTo,
          },
          clientId: clientId,
        ));
  }

  /// Takes [words] and the answer out of the field and gives them to [send]. The
  /// message is on this phone when that returns; when it could not be put there,
  /// everything is back in the field and the reason is said.
  Future<void> _write(
    String words,
    Future<void> Function(String clientId, int? replyTo) send,
  ) async {
    // Generated here and marked before the send, so the bubble is animating the
    // first time it is ever built.
    final clientId = _uuid.v4();
    final answering = _replyingTo;
    _controller.clear();
    setState(() {
      _replyingTo = null;
      _justSent = clientId;
    });
    _list.currentState?.toEnd();

    try {
      await send(clientId, answering?.seq);
    } catch (err) {
      if (!mounted) return;
      SakinaHaptics.failed(context);
      setState(() => _replyingTo ??= answering);
      final since = _controller.text;
      _controller.text = [words, since].where((part) => part.isNotEmpty).join('\n');
      final l10n = L10n.of(context);
      _say(err is ApiException ? l10n.problem(err) : l10n.t('app.not_kept'));
    }

    // Cleared once it has played. Without this the marker sticks, and scrolling
    // the message off screen and back re-creates the widget — which would run
    // the entrance again, weeks later, for no reason.
    Future<void>.delayed(SakinaMotion.travel, () {
      if (mounted && _justSent == clientId) setState(() => _justSent = null);
    });
  }

  /// Says it over the conversation, above the field: what is written there stays
  /// in sight and the way to send it within reach.
  void _say(String sentence) {
    final messenger = ScaffoldMessenger.of(context);
    // After the frame that puts words back in the field and makes it higher.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted) return;
        final field = _field.currentContext?.size?.height ?? 0;
        final around = SakinaSpace.x12;
        final room = (context.size?.height ?? 0) -
            MediaQuery.viewInsetsOf(context).bottom -
            field;
        messenger.showSnackBar(SnackBar(
          content: Text(sentence),
          // With no room over the field it lies where it does everywhere.
          margin: room < _leastRoom
              ? null
              : EdgeInsets.fromLTRB(around, around, around, field + around),
        ));
      })
      ..ensureVisualUpdate();
  }

  /// The conversation and the header have at least this much above the field when
  /// something is said between them.
  static const double _leastRoom = 280;

  void _startReply(Message message) {
    setState(() => _replyingTo = message);
  }

  /// What to call somebody in this chat.
  String _nameFor(L10n l10n, ChatSummary? chat, String userId) => personName(
        l10n,
        known: widget.repository.nameOf(userId),
        user: memberOf(chat, userId),
      );

  String _titleOf(L10n l10n, ChatSummary chat) => chatTitle(
        l10n,
        chat,
        selfId: widget.repository.selfId,
        nameOf: widget.repository.nameOf,
      );

  /// Who wrote a message, for its bubble, a quote or a reply preview. A
  /// channel speaks as itself.
  String _authorOf(Message message, L10n l10n, ChatSummary? chat) {
    if (message.senderId == widget.repository.selfId) return l10n.t('conversations.you');
    if (chat != null && chat.isChannel) return _titleOf(l10n, chat);
    return _nameFor(l10n, chat, message.senderId);
  }

  /// Whether [index] opens a run of messages by one person: the name stands
  /// above that one, and above none of those that follow within five minutes.
  bool _startsRun(List<Message> messages, int index) {
    if (index == 0) return true;
    final before = messages[index - 1];
    final message = messages[index];
    return before.type == 'system' ||
        before.senderId != message.senderId ||
        message.createdAt.difference(before.createdAt) >
            const Duration(minutes: 5);
  }

  /// Messages by seq, so resolving a quote is a lookup.
  ///
  /// Built once per build rather than scanned per bubble. The scan version was
  /// O(n²) across the list — on a chat with a few hundred messages that is
  /// hundreds of thousands of comparisons every frame the list rebuilds, which
  /// is exactly the kind of thing docs/PERFORMANCE.md exists to keep out.
  Map<int, Message> _indexBySeq(List<Message> messages) {
    final index = <int, Message>{};
    for (final message in messages) {
      final seq = message.seq;
      if (seq != null) index[seq] = message;
    }
    return index;
  }

  /// Chooses something and sends it. It is a message from the moment it was
  /// chosen, and goes out like any other.
  Future<void> _attach() async {
    final choice = await showAttachSheet(context);
    if (choice == null || !mounted) return;

    await _attempt(() async {
      final picked = switch (choice) {
        AttachChoice.camera => await widget.media.pickImage(fromCamera: true),
        AttachChoice.photo => await widget.media.pickImage(fromCamera: false),
        AttachChoice.video => await widget.media.pickVideo(fromCamera: false),
        AttachChoice.file => await widget.media.pickFile(),
      };
      if (picked == null || !mounted) return;

      // Only above the threshold. Asking about every 200KB photo trains the
      // dialog away inside a week, which is how confirmation dialogs die.
      if (picked.isLarge) {
        final proceed =
            await confirmLargeUpload(context, bytes: picked.size);
        if (!proceed || !mounted) return;
      }

      final caption = _controller.text.trim();
      await _write(caption, (clientId, replyTo) => widget.repository.sendAttachment(
            widget.chatId,
            picked,
            caption: caption,
            replyToSeq: replyTo,
            clientId: clientId,
          ));
    });
  }

  /// Does something that may fail, and says so when it does.
  Future<void> _attempt(Future<void> Function() action) async {
    try {
      await action();
    } catch (err) {
      if (mounted) _say(L10n.of(context).problem(err));
    }
  }

  Future<void> _retryHistory() =>
      _attempt(() => widget.repository.retryHistory(widget.chatId));

  /// One row of the conversation.
  Widget _item(
    BuildContext context,
    L10n l10n,
    ChatSummary? chat,
    List<Message> messages,
    int index,
    Map<int, Message> bySeq,
  ) {
    final repository = widget.repository;
    final message = messages[index];
    final isMine = message.senderId == repository.selfId;
    // A stable key lets Flutter reuse elements when the list grows, instead of
    // rebuilding every bubble because the indices shifted.
    final key = ValueKey(message.clientId);

    // A service line is about the chat: nothing to answer, copy or hold.
    if (message.type == 'system') {
      return KeyedSubtree(
        key: key,
        child: ChatBubble(
          message: message,
          isMine: isMine,
          media: widget.media,
          serviceText: serviceLine(
            l10n,
            message,
            selfId: repository.selfId,
            channel: chat?.isChannel ?? false,
            nameFor: (id) => _nameFor(l10n, chat, id),
          ),
        ),
      );
    }

    final replyTo = message.replyToSeq;
    final quoted = replyTo == null ? null : bySeq[replyTo];
    final gone = quoted?.deleted ?? false;
    final failed = isMine && message.state == MessageState.failed;
    final seq = message.seq;
    final group = chat != null && !chat.isDirect && !chat.isChannel;

    // Both gestures are off where they would lead to a composer the reader
    // does not have, and for a message the server has not numbered yet.
    final canReply = (chat?.canPost ?? true) && seq != null;

    void retry() => unawaited(
        _attempt(() => repository.retrySend(widget.chatId, message.clientId)));
    void discard() => unawaited(
        _attempt(() => repository.discard(widget.chatId, message.clientId)));

    // Two ticks only for what the others are known to have read.
    final read = isMine &&
        seq != null &&
        chat != null &&
        !chat.isChannel &&
        chat.othersReadUpToSeq >= seq;

    final bubble = ChatBubble(
      message: message,
      isMine: isMine,
      media: widget.media,
      author: _authorOf(message, l10n, chat),
      showAuthor: group && !isMine && _startsRun(messages, index),
      read: read,
      passed: isMine &&
          message.state == MessageState.sent &&
          _seenPending.contains(message.clientId),
      quotedAuthor: quoted == null
          ? null
          : gone
              ? l10n.t('conversations.original_gone')
              : _authorOf(quoted, l10n, chat),
      quotedPreview:
          quoted == null || gone ? null : quoted.previewText(l10n.t),
      // A reply pointing at something not in the loaded window still renders —
      // it says the target is unavailable rather than dropping the reply.
      quoteMissing: replyTo != null && quoted == null,
    );

    return KeyedSubtree(
      key: key,
      child: EntranceFade(
        // A2: only the bubble this screen just created. It rises further than a
        // row and grows slightly, so it reads as lifting out of the composer
        // rather than sliding in from off-screen.
        enters: message.clientId == _justSent,
        offset: 0.45,
        scaleFrom: 0.94,
        duration: SakinaMotion.travel,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // One thing to a screen reader, its gestures included.
            MergeSemantics(
              child: SwipeToReply(
                enabled: canReply,
                onReply: () => _startReply(message),
                child: LongPressActions(
                  message: message,
                  title: isMine
                      ? l10n.t('conversations.your_message')
                      : _authorOf(message, l10n, chat),
                  state: isMine
                      ? l10n.t(message.state == MessageState.pending &&
                              repository.connection != SocketStatus.connected
                          ? 'conversations.waits_network'
                          : sentWords(message, read: read))
                      : null,
                  onReply: canReply ? () => _startReply(message) : null,
                  onRetry: failed ? retry : null,
                  // A file that is still here can be taken back.
                  onDelete: failed || (isMine && message.here != null)
                      ? discard
                      : null,
                  child: bubble,
                ),
              ),
            ),
            if (failed)
              _NotSentLine(
                reason: switch (repository.refusalOf(message.clientId)) {
                  final why? => l10n.problem(why),
                  null => null,
                },
                onRetry: retry,
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final selfId = widget.repository.selfId;

    return AnimatedBuilder(
      animation: widget.repository,
      builder: (context, _) {
        final matching =
            widget.repository.chats.where((c) => c.id == widget.chatId).toList();
        final chat = matching.isEmpty ? null : matching.first;
        final all = widget.repository.messagesFor(widget.chatId);
        // A deleted message keeps its number, and nothing is drawn for it.
        final messages = all.any((m) => m.deleted)
            ? all.where((m) => !m.deleted).toList()
            : all;
        for (final message in all) {
          if (message.senderId == selfId &&
              message.state == MessageState.pending) {
            _seenPending.add(message.clientId);
          }
        }
        final typing = widget.repository.isTyping(widget.chatId);
        final title = chat == null ? '' : _titleOf(l10n, chat);
        _markRead(all);
        final history = widget.repository.historyState(widget.chatId);
        final failedHistory = history == HistoryState.failed;
        // Only while paging backwards. On the very first load the cached
        // conversation is already on screen, and a spinner above it would say
        // "nothing here yet" about content the reader can see.
        final loadingOlder =
            widget.repository.historyLoading(widget.chatId) && messages.isNotEmpty;
        // Only built when something in this chat actually quotes something.
        final bySeq = messages.any((m) => m.replyToSeq != null)
            ? _indexBySeq(all)
            : const <int, Message>{};

        return Scaffold(
          backgroundColor: palette.chat,
          appBar: AppBar(
            // The way back is a button in the corner as well as a gesture,
            // because a gesture nobody has discovered yet is not a way back.
            //
            // Explicit rather than the AppBar's automatic one, whose tooltip
            // comes from Flutter's own words, and Flutter ships no Tajik (see
            // the delegates in l10n.dart).
            leading: IconButton(
              icon: const BackButtonIcon(),
              tooltip: l10n.t('kit.back'),
              onPressed: () => Navigator.maybePop(context),
            ),
            titleSpacing: 0,
            bottom: ConnectionBand.of(context, widget.repository),
            title: Row(
              children: [
                if (chat != null)
                  ChatAvatar(chat: chat, title: title, size: 34),
                SizedBox(width: layout.gap * 0.8),
                Expanded(
                  child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (typing)
                  // A5: movement is the whole information content — text reads
                  // as a status bar, dots read as a person.
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          l10n.t('typing'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: palette.ink2),
                        ),
                      ),
                      SizedBox(width: layout.gap * 0.4),
                      const TypingDots(),
                    ],
                  )
                else if (chat != null && !chat.isDirect)
                  Text(
                    l10n.n(
                      chat.isChannel
                          ? 'people.n.subscribers'
                          : 'people.n.members',
                      chat.memberCount,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: palette.ink2),
                  ),
              ],
                  ),
                ),
              ],
            ),
            actions: [
              // A direct chat has no membership to manage; offering the screen
              // and then showing two names would be a dead end.
              if (chat != null && !chat.isDirect)
                IconButton(
                  icon: const Icon(Icons.info_outline),
                  tooltip: l10n.t(chat.isChannel ? 'subscribers' : 'members'),
                  onPressed: () => Navigator.of(context).push(
                    SakinaPageRoute<void>(
                      builder: (_) => ChatInfoScreen(
                        repository: widget.repository,
                        chatId: widget.chatId,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              if (widget.repository.mustUpdate) const UpdateNotice(),
              Expanded(
                child: CustomMultiChildLayout(
                  delegate: _FieldUnderList(),
                  children: [
                    LayoutId(
                      id: _Part.list,
                      child: _Still(
                        child: messages.isEmpty
                            ? failedHistory
                                ? Center(
                                    child: SingleChildScrollView(
                                      child: _LoadFailed(onRetry: _retryHistory),
                                    ),
                                  )
                                : history == HistoryState.loading ||
                                        widget.repository.loading
                                    ? const MessageListSkeleton()
                                    : const SizedBox.expand()
                            : ConversationList(
                                key: _list,
                                messages: messages,
                                onOlder: _loadOlder,
                                header: failedHistory
                                    ? _LoadFailed(onRetry: _retryHistory)
                                    : loadingOlder
                                        ? const _OlderHistoryLoading()
                                        : null,
                                itemBuilder: (context, index) => _item(
                                    context, l10n, chat, messages, index, bySeq),
                              ),
                      ),
                    ),
                    LayoutId(
                      id: _Part.field,
                      child: KeyedSubtree(
                        key: _field,
                        child: _foot(context, l10n, layout, chat),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// What stands under the conversation: the field, or why there is none.
  Widget _foot(
    BuildContext context,
    L10n l10n,
    SakinaLayout layout,
    ChatSummary? chat,
  ) {
    final palette = SakinaPalette.of(context);

    // A channel subscriber gets no composer at all, rather than one that rejects
    // them. Who may write is for the server to say: see insertMessage.
    if (chat != null && !chat.canPost) {
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: layout.gutter,
            vertical: layout.gap,
          ),
          child: Text(
            l10n.t('read_only_channel'),
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: palette.ink2),
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // A7: what the swipe armed, and the way out of it. Arming a reply
            // by accident is the likeliest failure of the gesture, so
            // dismissing has to be one tap.
            if (_replyingTo != null)
              ReplyPreview(
                author: _authorOf(_replyingTo!, l10n, chat),
                preview: _replyingTo!.previewText(l10n.t),
                onCancel: () => setState(() => _replyingTo = null),
              ),
            // As high as what is written, up to the room there is; then the
            // words scroll inside it.
            Flexible(
              child: Row(
                children: [
                  IconButton(
                    onPressed: _attach,
                    tooltip: l10n.t('kit.attach'),
                    constraints: const BoxConstraints(
                      minWidth: SakinaLayout.tapTarget,
                      minHeight: SakinaLayout.tapTarget,
                    ),
                    icon: const Icon(Icons.attach_file),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      // Long messages are normal; a single line that scrolls
                      // sideways is not.
                      minLines: 1,
                      maxLines: 4,
                      onChanged: (_) =>
                          widget.repository.notifyTyping(widget.chatId),
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                        fillColor: palette.fieldBar,
                        hintText: l10n.t('message_hint'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _send,
                    tooltip: l10n.t('kit.send'),
                    constraints: const BoxConstraints(
                      minWidth: SakinaLayout.tapTarget,
                      minHeight: SakinaLayout.tapTarget,
                    ),
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _Part { list, field }

/// The field at the bottom, as high as it needs, and the conversation in the
/// rest. However much is being written, something of the conversation stays in
/// view.
class _FieldUnderList extends MultiChildLayoutDelegate {
  static const double _least = 64;

  @override
  void performLayout(Size size) {
    final most = math.max(size.height - _least, size.height * .6);
    final field = layoutChild(
      _Part.field,
      BoxConstraints(minWidth: size.width, maxWidth: size.width, maxHeight: most),
    );
    final left = size.height - field.height;
    layoutChild(_Part.list, BoxConstraints.tight(Size(size.width, left)));
    positionChild(_Part.list, Offset.zero);
    positionChild(_Part.field, Offset(0, left));
  }

  @override
  bool shouldRelayout(_FieldUnderList old) => false;
}

/// Tells [child] nothing of the keyboard: it changes how much of it is seen, and
/// nothing in it.
class _Still extends StatelessWidget {
  const _Still({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    EdgeInsets sides(EdgeInsets all) => EdgeInsets.only(left: all.left, right: all.right);
    return MediaQuery(
      data: media.copyWith(
        padding: sides(media.padding),
        viewPadding: sides(media.viewPadding),
        viewInsets: EdgeInsets.zero,
      ),
      child: child,
    );
  }
}

/// Hoisted: `DateFormat` parses its pattern on construction, and building one
/// per bubble per rebuild was measurable work for a string that never changes.
final _timeFormat = DateFormat.Hm();

/// The strip at the top of the list while an older page is being fetched.
///
/// НАФАС, not a spinner: the vocabulary in docs/MOTION.md says the object in
/// doubt expresses its own state, and what is in doubt here is whether there is
/// more conversation above this line.
class _OlderHistoryLoading extends StatelessWidget {
  const _OlderHistoryLoading();

  @override
  Widget build(BuildContext context) {
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: layout.gap),
      child: Center(
        child: Breathing(
          waiting: true,
          child: Text(
            L10n.of(context).t('loading'),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: palette.ink2),
          ),
        ),
      ),
    );
  }
}

/// The history of this chat did not come. Says so, with the way to ask again.
class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: layout.gutter,
        vertical: layout.gap,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            l10n.t('conversations.load_failed_title'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: SakinaSpace.x8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onRetry,
              child: Text(l10n.t('kit.retry')),
            ),
          ),
        ],
      ),
    );
  }
}

/// Under a message of mine that did not go: what happened, and the way to send
/// it again.
class _NotSentLine extends StatelessWidget {
  const _NotSentLine({required this.reason, required this.onRetry});

  /// What the server said, when it said it in this run.
  final String? reason;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: layout.gutter),
      child: Align(
        alignment: Alignment.centerRight,
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onRetry,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: SakinaLayout.tapTarget,
                minHeight: SakinaLayout.tapTarget,
              ),
              child: Align(
                alignment: Alignment.centerRight,
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  [reason, L10n.of(context).t('app.not_sent_again')].nonNulls.join('\n'),
                  textAlign: TextAlign.right,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: palette.lossInk),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The key of the words for how far a message of mine has come.
String sentWords(Message message, {required bool read}) => switch (message.state) {
      MessageState.pending => 'kit.tick.sending',
      MessageState.sent => read ? 'kit.tick.read' : 'kit.tick.sent',
      MessageState.failed => 'kit.not_sent',
    };

/// One message, or one service line.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.isMine,
    required this.media,
    this.quotedAuthor,
    this.quotedPreview,
    this.quoteMissing = false,
    this.author,
    this.showAuthor = false,
    this.read = false,
    this.passed = false,
    this.serviceText,
  });

  final Message message;
  final bool isMine;
  final MediaService? media;
  final String? quotedAuthor;
  final String? quotedPreview;
  final bool quoteMissing;

  /// Who wrote it. A screen reader says it with every message.
  final String? author;

  /// Draws [author] above the words.
  final bool showAuthor;

  /// The others have read it.
  final bool read;

  /// The server has it now and did not while this screen was open: the light
  /// crosses the bubble once.
  final bool passed;

  /// The sentence of a service line.
  final String? serviceText;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final layout = SakinaLayout.of(context);
    final l10n = L10n.of(context);
    final who = author ?? l10n.t(isMine ? 'conversations.you' : 'someone');

    // A service message is about the chat, not from a person. Centred, quiet,
    // and never in a bubble — it is not somebody talking.
    if (message.type == 'system') {
      return Padding(
        padding: EdgeInsets.symmetric(
            horizontal: layout.gutter, vertical: layout.gap / 2),
        child: SizedBox(
          width: double.infinity,
          child: Text(
            serviceText ??
                serviceLine(
                  l10n,
                  message,
                  selfId: isMine ? message.senderId : '',
                  channel: false,
                  nameFor: (_) => l10n.t('someone'),
                ),
            textAlign: TextAlign.center,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: palette.ink2),
          ),
        ),
      );
    }

    final shape = SakinaShape.of(context);
    final words = isMine ? palette.mineInk : palette.ink;
    final round = Radius.circular(shape.bubble);
    final tail = Radius.circular(shape.tail);
    final caption = message.caption;

    final surface = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      constraints: BoxConstraints(
        // The fraction goes up on a narrow screen — see the note on
        // SakinaLayout.bubbleMaxWidth. Measured against the pane, not the
        // window, so a tablet's two-pane layout does not get phone-sized
        // bubbles in a 600-unit column.
        maxWidth: layout.bubbleMaxWidth(layout.detailPaneWidth - layout.gutter * 2),
      ),
      decoration: BoxDecoration(
        // Named roles rather than Material containers: reading bubble colours
        // off the generated scheme means a seed change quietly restyles the
        // conversation.
        color: isMine ? palette.mine : palette.theirs,
        borderRadius: BorderRadius.only(
          topLeft: round,
          topRight: round,
          bottomLeft: isMine ? round : tail,
          bottomRight: isMine ? tail : round,
        ),
      ),
      child: Column(
        // `end` plus a full-width child is what stretched every bubble to the
        // maximum. `start` with `min` lets the Column be as wide as its widest
        // child and no wider.
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showAuthor)
            ExcludeSemantics(
              child: Text(
                who,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SakinaType.label.copyWith(color: palette.theirsInk2),
              ),
            ),
          if (quotedAuthor != null)
            ExcludeSemantics(
              child: QuotedMessage(
                author: quotedAuthor!,
                preview: quotedPreview ?? '',
                mine: isMine,
              ),
            )
          else if (quoteMissing)
            ExcludeSemantics(
              child: QuotedMessage(
                author: l10n.t('message_unavailable'),
                preview: '',
                mine: isMine,
              ),
            ),
          if (message.isMedia) ...[
            if (media != null)
              MediaAttachment(message: message, media: media!, mine: isMine),
            if (caption != null && caption.isNotEmpty) ...[
              SizedBox(height: layout.gap / 2),
              ExcludeSemantics(
                  child: _textWithMeta(context, caption, words)),
            ] else ...[
              const SizedBox(height: 2),
              ExcludeSemantics(child: _meta(context)),
            ],
          ] else
            ExcludeSemantics(
                child: _textWithMeta(context, _body(l10n), words)),
        ],
      ),
    );

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: layout.gutter, vertical: 3),
        // One thing to a screen reader: who, what, the words, the time and
        // whether it went.
        child: MergeSemantics(
          child: Semantics(
            label: _spoken(l10n, who),
            // The two primitives that belong on a message, in the order their
            // meanings compose: it breathes while in doubt, and light crosses
            // it at the moment the doubt ends.
            child: LightPass(
              passed: passed,
              enabled: isMine,
              borderRadius: shape.bubble,
              child: Breathing(
                // Only mine — somebody else's message is not in doubt from
                // where the reader is standing.
                waiting: isMine && message.state == MessageState.pending,
                child: surface,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The words of a message that is not an attachment.
  String _body(L10n l10n) => switch (message.type) {
        'text' => message.text,
        'voice' => l10n.t('kit.voice'),
        _ => l10n.t('attachment'),
      };

  String _spoken(L10n l10n, String who) {
    final what = !message.isMedia
        ? who
        : switch (message.mediaKind) {
            'image' => l10n.t('app.photo_from', {'name': who}),
            'video' => l10n.t('app.video_from', {'name': who}),
            _ => l10n.t('app.file_from', {
                'name': who,
                'file': message.mediaName ?? l10n.t('kit.file'),
              }),
          };
    final quote = quotedAuthor ??
        (quoteMissing ? l10n.t('message_unavailable') : null);
    final words = message.isMedia ? message.caption ?? '' : _body(l10n);
    return [
      what,
      if (quote != null)
        '${l10n.t('app.reply_to', {'name': quote})}. ${quotedPreview ?? ''}',
      words,
      _timeFormat.format(message.createdAt),
      if (isMine) l10n.t(sentWords(message, read: read)),
    ].where((part) => part.isNotEmpty).join('\n');
  }

  /// The time, and for your own messages the delivery tick.
  ///
  /// Tabular figures because these sit in a ragged column down the edge of the
  /// conversation: proportional digits make 11:11 visibly narrower than 10:00
  /// and the column looks broken.
  Widget _meta(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final quiet = isMine ? palette.mineInk2 : palette.theirsInk2;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _timeFormat.format(message.createdAt),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: quiet,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
        if (isMine) ...[
          const SizedBox(width: 4),
          // The delivery state the whole protocol exists to make trustworthy: a
          // clock until the server assigns a seq, and two ticks only once the
          // others have read that far.
          Icon(
            switch (message.state) {
              MessageState.pending => Icons.schedule,
              MessageState.sent => read ? Icons.done_all : Icons.done,
              MessageState.failed => Icons.error_outline,
            },
            size: 14,
            color: quiet,
          ),
        ],
      ],
    );
  }

  /// Text with the timestamp set into its last line.
  ///
  /// A separate meta row under the text forces the bubble to the width of
  /// whichever is wider, so a two-word message got a bubble sized for a clock
  /// and a tick. As a trailing [WidgetSpan] the meta joins the text's own line
  /// breaking: it sits after the final word when there is room, and wraps to
  /// its own line when there is not, which is what Telegram does and what the
  /// eye expects.
  Widget _textWithMeta(BuildContext context, String text, Color words) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text),
          WidgetSpan(
            alignment: PlaceholderAlignment.bottom,
            // The line this stands in grows whatever is set into it, so the
            // time and the tick do not grow by themselves as well.
            child: MediaQuery.withNoTextScaling(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 8),
                child: Builder(builder: _meta),
              ),
            ),
          ),
        ],
      ),
      style: TextStyle(color: words),
    );
  }
}
