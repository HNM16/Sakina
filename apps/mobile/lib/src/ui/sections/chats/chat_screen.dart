// MOTION: ENTRANCE — the one bubble the user just sent lifts out of the
// composer. Exactly one, never every arriving message.
// MOTION: НАФАС — my bubble until the server has it, and the strip that
// breathes while an older page loads.
// MOTION: ТОБ — the light crosses my bubble once, when the server has it.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../chat_repository.dart';
import '../../../l10n.dart';
import '../../../l10n_problems.dart';
import '../../../layout.dart';
import '../../../media_service.dart';
import '../../../models.dart';
import '../../../motion.dart';
import '../../../theme.dart';
import '../../person.dart';
import 'chat_avatar.dart';
import 'chat_info_screen.dart';
import 'chat_words.dart';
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
  final _scrollController = ScrollController();
  final _uuid = const Uuid();

  /// Set while an attachment is on its way up. The composer is disabled for the
  /// duration: two uploads racing from one chat is a rare need and a common
  /// source of half-sent messages.
  bool _uploading = false;
  String? _uploadError;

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

  /// How many messages were on screen at the last build, so an arrival can be
  /// told apart from a rebuild.
  int _lastCount = 0;

  /// True while a scroll-back page is being folded in. Growth from the *top*
  /// must not be mistaken for a new message arriving at the bottom.
  bool _loadingOlder = false;

  /// Whether the newest message should stay in view.
  ///
  /// True until the reader scrolls away from the bottom themselves, and true
  /// again when they come back. Deliberately *not* derived from the current
  /// offset on every frame: the socket's catch-up inserts older messages
  /// **above** the viewport, which moves the bottom away without the reader
  /// touching anything. Reading that as "they have scrolled up" is what left a
  /// 64-message chat opening at message 11.
  bool _pinnedToEnd = true;

  @override
  void initState() {
    super.initState();
    // Tells the repository which chat is on screen, so it only keeps this
    // chat's history in memory and loads it if this is the first open.
    unawaited(widget.repository.openChat(widget.chatId));
    _scrollController.addListener(_onScroll);
  }

  /// Near the top means the reader is asking for older messages.
  ///
  /// Cheap to call on every scroll frame: the repository returns immediately
  /// when a page is already in flight or the server has said there is no more.
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;

    // Only a drag the reader made re-decides this. Programmatic jumps and
    // content arriving above them do not.
    if (position.userScrollDirection != ScrollDirection.idle) {
      _pinnedToEnd = position.maxScrollExtent - position.pixels < 160;
    }

    if (position.pixels <= 160) unawaited(_loadOlder());
  }

  Future<void> _loadOlder() async {
    final repository = widget.repository;
    if (_loadingOlder ||
        repository.historyLoading(widget.chatId) ||
        !repository.hasMoreHistory(widget.chatId) ||
        !_scrollController.hasClients) {
      return;
    }

    _loadingOlder = true;
    final extentBefore = _scrollController.position.maxScrollExtent;
    final offsetBefore = _scrollController.position.pixels;

    try {
      await repository.loadOlderMessages(widget.chatId);
    } finally {
      _keepPlaceAfterOlderPage(extentBefore, offsetBefore);
    }
  }

  /// Puts the reader back where they were after a page lands above them.
  ///
  /// Separate from [_loadOlder] only so that method's `finally` contains a
  /// call and not a `return` — control flow in a finally clause swallows
  /// whatever the try was throwing.
  void _keepPlaceAfterOlderPage(double extentBefore, double offsetBefore) {
    if (!mounted) {
      _loadingOlder = false;
      return;
    }
    // The conversation grew *above* them, so holding the same pixel offset
    // would throw them backwards through the history they just asked for.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        final grew = _scrollController.position.maxScrollExtent - extentBefore;
        if (grew > 0) _scrollController.jumpTo(offsetBefore + grew);
      }
      _loadingOlder = false;
    });
  }

  /// Keeps the newest message in view.
  ///
  /// A chat opens at the bottom, because the last thing said is the thing you
  /// came to read — and history arrives after the first paint, so this has to
  /// run when the list grows rather than once on init. It only follows a
  /// reader who was already at the bottom: yanking someone back down while
  /// they are reading upwards is the single rudest thing a message list can
  /// do.
  void _stickToEnd(int count) {
    if (count <= _lastCount) {
      _lastCount = count;
      return;
    }
    _lastCount = count;
    if (_loadingOlder || !_pinnedToEnd) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    widget.repository.closeChat(widget.chatId);
    _controller.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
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

    final replyTo = _replyingTo?.seq;
    _controller.clear();
    setState(() => _replyingTo = null);

    // The lightest tick available. This fires fifty times an evening, and
    // anything heavier becomes fatigue rather than confirmation.
    SakinaHaptics.sent(context);

    // Generated here and marked before the send, so the bubble is animating the
    // first time it is ever built.
    final clientId = _uuid.v4();
    setState(() => _justSent = clientId);

    await widget.repository.sendPayload(
      widget.chatId,
      {
        'type': 'text',
        'text': text,
        if (replyTo != null) 'reply_to_seq': replyTo,
      },
      clientId: clientId,
    );

    // Cleared once it has played. Without this the marker sticks, and scrolling
    // the message off screen and back re-creates the widget — which would run
    // the entrance again, weeks later, for no reason.
    Future<void>.delayed(SakinaMotion.travel, () {
      if (mounted && _justSent == clientId) setState(() => _justSent = null);
    });

    await _scrollToEnd();
  }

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

  /// Guardrail G2: motion needs a path that removes it rather than one that
  /// shortens it. [SakinaMotion.duration] returns Duration.zero under
  /// reduce-motion, and animateTo with a zero duration jumps rather than eases.
  Future<void> _scrollToEnd() async {
    if (!_scrollController.hasClients) return;
    if (!mounted) return;
    await _scrollController.animateTo(
      _scrollController.position.maxScrollExtent + 120,
      duration: SakinaMotion.duration(context, SakinaMotion.travel),
      curve: SakinaMotion.curve(context),
    );
  }

  Future<void> _attach() async {
    final choice = await showAttachSheet(context);
    if (choice == null || !mounted) return;

    final l10n = L10n.of(context);
    setState(() => _uploadError = null);

    Message? answering;
    var queued = false;
    try {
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

      // The answered message goes with the attachment, and the bar with it.
      answering = _replyingTo;
      final caption = _controller.text.trim();
      setState(() {
        _uploading = true;
        _replyingTo = null;
      });
      final payload = await widget.media.upload(
        chatId: widget.chatId,
        media: picked,
        caption: caption,
      );
      final seq = answering?.seq;
      if (seq != null) payload['reply_to_seq'] = seq;
      // The screen may be gone by now; what was chosen is sent all the same.
      if (mounted) _controller.clear();
      await widget.repository.sendPayload(widget.chatId, payload);
      queued = true;
      if (mounted) await _scrollToEnd();
    } catch (err) {
      if (!mounted) return;
      SakinaHaptics.failed(context);
      setState(() => _uploadError = l10n.problem(err));
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          if (!queued) _replyingTo ??= answering;
        });
      }
    }
  }

  /// Does something that may fail, and says so when it does.
  Future<void> _attempt(Future<void> Function() action) async {
    try {
      await action();
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L10n.of(context).problem(err))),
      );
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

    final bubble = ChatBubble(
      message: message,
      isMine: isMine,
      media: widget.media,
      author: _authorOf(message, l10n, chat),
      showAuthor: group && !isMine && _startsRun(messages, index),
      // Two ticks only for what the others are known to have read.
      read: isMine &&
          seq != null &&
          chat != null &&
          !chat.isChannel &&
          chat.othersReadUpToSeq >= seq,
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
      child: _MaybeSendEntrance(
        // A2: only the bubble this screen just created.
        animate: message.clientId == _justSent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // One thing to a screen reader, its gestures included.
            MergeSemantics(
              child: SwipeToReply(
                enabled: canReply,
                onReply: () => _startReply(message),
                // Innermost, so the menu lifts the bubble itself rather than
                // the gesture wrapper with its reply arrow baked in.
                child: LongPressActions(
                  canReply: canReply,
                  onReply: () => _startReply(message),
                  copyText:
                      message.type == 'text' ? message.text : message.caption,
                  onRetry: failed ? retry : null,
                  onDelete: failed ? discard : null,
                  child: bubble,
                ),
              ),
            ),
            if (failed) _NotSentLine(onRetry: retry),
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
        // Scheduled from build rather than a callback because the list grows
        // for three different reasons — cache read, history page, socket
        // frame — and this is the one place all three are visible.
        _stickToEnd(messages.length);
        final history = widget.repository.historyState(widget.chatId);
        final failedHistory = history == HistoryState.failed;
        // Only while paging backwards. On the very first load the cached
        // conversation is already on screen, and a spinner above it would say
        // "nothing here yet" about content the reader can see.
        final loadingOlder =
            widget.repository.historyLoading(widget.chatId) && messages.isNotEmpty;
        // A row above the messages: the older page loading, or not come.
        final header = messages.isNotEmpty && (failedHistory || loadingOlder);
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
              Expanded(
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
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemCount: messages.length + (header ? 1 : 0),
                        // Keeping offscreen bubbles alive costs memory on a
                        // device that has little of it, and buys nothing — they
                        // are cheap to rebuild from a list already in memory.
                        addAutomaticKeepAlives: false,
                        addRepaintBoundaries: true,
                        itemBuilder: (context, rawIndex) {
                          if (header && rawIndex == 0) {
                            return failedHistory
                                ? _LoadFailed(onRetry: _retryHistory)
                                : const _OlderHistoryLoading();
                          }
                          final index = header ? rawIndex - 1 : rawIndex;
                          return _item(
                              context, l10n, chat, messages, index, bySeq);
                        },
                      ),
              ),
              // A channel subscriber gets no composer at all, rather than one
              // that rejects them. The server is still the enforcement — see
              // insertMessage — so this being wrong costs a confusing error,
              // not a leak.
              if (chat != null && !chat.canPost)
                SafeArea(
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
                )
              else
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // A7: what the swipe armed, and the way out of it.
                        // Arming a reply by accident is the likeliest failure
                        // of the gesture, so dismissing has to be one tap.
                        if (_replyingTo != null)
                          ReplyPreview(
                            author: _authorOf(_replyingTo!, l10n, chat),
                            preview: _replyingTo!.previewText(l10n.t),
                            onCancel: () => setState(() => _replyingTo = null),
                          ),
                        if (_uploadError != null)
                          Padding(
                            padding: EdgeInsets.only(bottom: layout.gap / 2),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline,
                                    size: 16, color: palette.lossInk),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    _uploadError!,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: palette.lossInk),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: _uploading ? null : _attach,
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
                                enabled: !_uploading,
                                textInputAction: TextInputAction.send,
                                // Long messages are normal; a single line that
                                // scrolls sideways is not.
                                minLines: 1,
                                maxLines: 4,
                                onChanged: (_) =>
                                    widget.repository.notifyTyping(widget.chatId),
                                onSubmitted: (_) => _send(),
                                decoration: InputDecoration(
                                  fillColor: palette.fieldBar,
                                  hintText: _uploading
                                      ? l10n.t('uploading')
                                      : l10n.t('message_hint'),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              onPressed: _uploading ? null : _send,
                              tooltip: l10n.t('kit.send'),
                              constraints: const BoxConstraints(
                                minWidth: SakinaLayout.tapTarget,
                                minHeight: SakinaLayout.tapTarget,
                              ),
                              icon: const Icon(Icons.send),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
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
  const _NotSentLine({required this.onRetry});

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
                  L10n.of(context).t('app.not_sent_again'),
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

/// Runs the A2 entrance for exactly one bubble.
///
/// Whether it is wrapped is decided when the row first appears and then kept:
/// swapping the wrapper later would rebuild the subtree, and lose a gesture in
/// progress or the light on its way across the bubble.
class _MaybeSendEntrance extends StatefulWidget {
  const _MaybeSendEntrance({required this.animate, required this.child});

  final bool animate;
  final Widget child;

  @override
  State<_MaybeSendEntrance> createState() => _MaybeSendEntranceState();
}

class _MaybeSendEntranceState extends State<_MaybeSendEntrance> {
  late final bool _enters = widget.animate;

  @override
  Widget build(BuildContext context) {
    if (!_enters) return widget.child;
    return EntranceFade(
      // Rises further and grows slightly, so it reads as lifting out of the
      // composer rather than sliding in from off-screen.
      offset: 0.45,
      scaleFrom: 0.94,
      duration: SakinaMotion.travel,
      child: widget.child,
    );
  }
}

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
      if (isMine)
        l10n.t(switch (message.state) {
          MessageState.pending => 'kit.tick.sending',
          MessageState.sent => read ? 'kit.tick.read' : 'kit.tick.sent',
          MessageState.failed => 'kit.not_sent',
        }),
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
