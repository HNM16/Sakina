import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../account_models.dart';
import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../local_store.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../motion.dart';
import '../../../../when.dart';
import '../../../bubble.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../icons.dart';
import '../../../moving.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../person.dart';
import '../../section.dart';
import '../chat_words.dart';
import '../conversation_list.dart';
import '../first/alerts_question.dart';
import '../list/forward_sheet.dart';
import '../people/report_sheet.dart';
import '../write/composer.dart';
import 'conversation_foot.dart';
import 'delete_message.dart';
import 'link_text.dart';
import 'links.dart';
import 'message_facts.dart';
import 'message_menu.dart';
import 'message_row.dart';
import 'new_chat.dart';
import 'taken_back.dart';
import 'thread_states.dart';
import 'to_newest.dart';

/// One chat.
class ConversationPage extends StatefulWidget {
  const ConversationPage({
    super.key,
    required this.scope,
    required this.chatId,
    this.seq,
    this.searching = false,
    this.arrived,
  });

  final SectionScope scope;
  final String chatId;

  /// Opens at this message, with the found tone.
  final int? seq;

  /// Opens with the search field of this chat.
  final bool searching;

  /// A camera photo that Android gave back late.
  final PickedMedia? arrived;

  /// More unread messages than are read at once: the chat opens among the first
  /// of them and not at its end.
  static const int _manyUnread = LocalStore.pageSize - 20;

  /// The message a chat opens at that is opened with [seq]. Null: at its end.
  static int? startOf(ChatRepository repository, String chatId, {int? seq}) {
    if (seq != null) return seq;
    final chat = repository.chats.where((chat) => chat.id == chatId).firstOrNull;
    final far = chat != null &&
        chat.unread > 0 &&
        chat.lastSeq - chat.readUpToSeq > _manyUnread;
    return far ? chat.readUpToSeq + 1 : null;
  }

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage>
    with WidgetsBindingObserver
    implements RowHost {
  /// The chats that are open, and how often. The page of a chat can come before
  /// an older page of the same chat has gone.
  static final _open = <(ChatRepository, String), int>{};

  final _list = GlobalKey<ConversationListState>();
  final _away = ValueNotifier(false);

  @override
  SectionScope get scope => widget.scope;

  /// By the name the server has for it, which a chat that was begun without a
  /// connection is given later.
  String get _chatId => _repository.idNow(widget.chatId);
  ChatRepository get _repository => scope.repository;
  late final TakenBack _takenBack = TakenBack.of(_repository);

  /// The chat as it is, or as it was when this person was taken out of it.
  ChatSummary? _chat;
  bool _removed = false;

  /// Everything the repository holds of it, and what of that is drawn.
  List<Message> _all = const [];
  List<Message> _shown = const [];
  Set<String> _hidden = const {};

  @override
  void initState() {
    super.initState();
    final key = (_repository, widget.chatId);
    _open[key] = (_open[key] ?? 0) + 1;
    WidgetsBinding.instance.addObserver(this);

    unawaited(_repository.openChat(
      _chatId,
      at: ConversationPage.startOf(_repository, _chatId, seq: widget.seq),
    ));
    _repository.addListener(_onChange);
    _takenBack.addListener(_onChange);
    scope.voices.desk.addListener(_onVoice);
    _saying = _said();
    _take();
    if (widget.searching) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _search();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final over = RouteHere.of(context)?.secondaryAnimation;
    if (over == _over) return;
    _over?.removeStatusListener(_onCovered);
    _over = over?..addStatusListener(_onCovered);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _over?.removeStatusListener(_onCovered);
    _repository.removeListener(_onChange);
    _takenBack.removeListener(_onChange);
    scope.voices.desk.removeListener(_onVoice);
    _toneOver?.cancel();
    _away.dispose();
    final key = (_repository, widget.chatId);
    final left = _open[key]! - 1;
    if (left > 0) {
      _open[key] = left;
    } else {
      _open.remove(key);
      _repository.closeChat(_chatId);
    }
    scope.voices.chatLeft(_chatId);
    super.dispose();
  }

  // -------------------------------------------------------- what the store says

  void _onChange() => setState(_take);

  /// What is recorded in this chat now, and whether a recording waits to be sent:
  /// the field is taken by it, so no message is changed meanwhile.
  late ({bool now, bool waits}) _saying;

  ({bool now, bool waits}) _said() {
    final desk = scope.voices.desk;
    final live = desk.live ?? desk.closing;
    return (
      now: live != null && desk.sameChat(live.chatId, _chatId),
      waits: desk.barOf(_chatId) != null,
    );
  }

  void _onVoice() {
    final saying = _said();
    if (saying != _saying) setState(() => _saying = saying);
  }

  void _take() {
    final now = _repository.chats.where((chat) => chat.id == _chatId).firstOrNull;
    if (now != null) {
      if (_removed) unawaited(_repository.openChat(_chatId));
      _removed = false;
      if (_chat == null) _meet(now);
      _chat = now;
    } else if (_chat != null) {
      // What was said is still here to be read, and nothing can be done to it.
      // What waited here does not go any more, and says so.
      if (!_removed) {
        _all = [
          for (final message in _all)
            message.state == MessageState.pending
                ? message.copyWith(state: MessageState.failed)
                : message,
        ];
      }
      _removed = true;
      _replyTo = _editing = null;
      _hidden = _takenBack.isEmpty ? const <String>{} : _takenBack.hidden;
      _shown = [
        for (final message in _all)
          if (!message.deleted && !_hidden.contains(message.clientId)) message,
      ];
    }
    if (!_removed) _takeMessages();
  }

  void _takeMessages() {
    final all = _repository.messagesFor(_chatId);
    final hidden = _takenBack.isEmpty ? const <String>{} : _takenBack.hidden;
    if (!identical(all, _all) || hidden.isNotEmpty || _hidden.isNotEmpty) {
      final other = !identical(all, _all);
      _all = all;
      _hidden = hidden;
      _shown = hidden.isEmpty && !all.any((message) => message.deleted)
          ? all
          : [
              for (final message in all)
                if (!message.deleted && !hidden.contains(message.clientId)) message,
            ];
      if (_rows.length > 300) _rows.clear();
      if (other) {
        _follow(all);
        if (_wantsEnd && !_repository.hasNewerMessages(_chatId)) {
          _wantsEnd = false;
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _list.currentState?.toEnd());
        }
      }
    }
    if (!_placed) _place();
    _goOn();
    _lineOver = _firstUnread();
    // What is gone is neither answered nor changed any more.
    if (_isGone(_replyTo)) _replyTo = null;
    if (_isGone(_editing)) {
      _editing = null;
      _say('conversations.original_gone');
    }
  }

  bool _isGone(Message? message) => switch (message?.seq) {
        final seq? => _repository.wasDeleted(_chatId, seq),
        null => false,
      };

  /// The chat is known for the first time.
  void _meet(ChatSummary chat) {
    if (chat.unread > 0) _readUpTo = chat.readUpToSeq;
    _fresh = chat.isDirect && chat.lastSeq == 0;
    _wroteBefore = chat.answered || chat.lastSeq > 0 && !chat.stranger;
  }

  /// Nobody has written here yet, so the field has the cursor.
  bool _fresh = false;

  bool _shows(Message message) =>
      !message.deleted && !_hidden.contains(message.clientId);

  Message? _messageOf(String clientId) {
    for (final message in _shown.reversed) {
      if (message.clientId == clientId) return message;
    }
    return null;
  }

  // ------------------------------------------------------------- where it opens

  /// Where the list is taken.
  ConversationStart? _start;

  /// The message it opens at because everything from there on is new. What
  /// stands over its line is measured once there is a page to measure on.
  String? _startUnread;

  /// The place where the chat opens was found, or there is none but its end.
  bool _placed = false;

  /// How far it was read when it was opened, if there was more.
  int? _readUpTo;

  /// The message the line of the new messages stands over.
  String? _lineOver;

  bool get _loading => switch (_repository.historyState(_chatId)) {
        HistoryState.idle || HistoryState.loading => true,
        HistoryState.failed || HistoryState.ready => false,
      };

  /// Less of the chat is here than would fill its page: what came with the list
  /// of the chats, say.
  bool get _little {
    if (_all.isEmpty) return (_chat?.lastSeq ?? 1) > 0;
    final first = _all.first.seq;
    return _all.length < ThreadLoading.bubbles &&
        first != null &&
        first > 1 &&
        _repository.hasMoreHistory(_chatId);
  }

  /// The rest is on its way, and nothing was written here yet that somebody
  /// would look for.
  bool get _waitsForMore =>
      _loading && _little && !_all.any((message) => message.seq == null);

  void _place() {
    if (_waitsForMore) return;
    final seq = widget.seq;
    if (seq != null) {
      final message = _repository.messageAt(_chatId, seq);
      if (message == null && _loading) return;
      if (message != null && _shows(message)) {
        _start = ConversationStart.middle(message.clientId);
        _tone(message.clientId);
      } else {
        // It comes once the server can be reached, or it is gone.
        if (!_loading && message == null) _seeking = seq;
        _say(message != null || _repository.historyState(_chatId) == HistoryState.ready
            ? 'conversations.original_gone'
            : 'conversations.load_failed_title');
      }
    } else if (_readUpTo != null) {
      final first = _firstUnread();
      if (first == null && _loading) return;
      // Who has gone up meanwhile to read stays there.
      if (first != null && !_away.value) {
        _startUnread = first;
      }
    }
    _placed = true;
    _there = {for (final message in _all) message.clientId};
  }

  /// Whether there is a list to look at.
  bool get _ready =>
      _placed || widget.seq == null && _shown.isNotEmpty && !_waitsForMore;

  String? _firstUnread() {
    final readUpTo = _readUpTo;
    if (readUpTo == null) return null;
    int? first;
    for (var place = _shown.length - 1; place >= 0; place--) {
      final message = _shown[place];
      final seq = message.seq;
      if (seq == null) continue;
      if (seq <= readUpTo) break;
      if (message.senderId != _repository.selfId) first = place;
    }
    if (first == null) return null;
    // The first of those that are here is not the first of all.
    final whole = _all.first.seq;
    if (first == 0 &&
        whole != null &&
        whole > readUpTo + 1 &&
        _repository.hasMoreHistory(_chatId)) {
      return null;
    }
    return _shown[first].clientId;
  }

  // -------------------------------------------------------------- to a message

  /// The number of a message that is not here yet and is gone to when it is.
  int? _seeking;
  bool _wantsEnd = false;

  String? _toned;
  Timer? _toneOver;

  void _tone(String clientId) {
    _toned = clientId;
    _toneOver?.cancel();
    _toneOver = Timer(SakinaMotion.found, () => setState(() => _toned = null));
  }

  void _goOn() {
    final seq = _seeking;
    if (seq == null || !_placed) return;
    final message = _repository.messageAt(_chatId, seq);
    if (message == null) return;
    _seeking = null;
    if (!_shows(message)) return;
    _start = ConversationStart.middle(message.clientId);
    _tone(message.clientId);
  }

  @override
  void goTo(int seq) {
    scope.voices.touched();
    final message = _repository.messageAt(_chatId, seq);
    if (message == null) {
      unawaited(_seek(seq));
    } else if (!_shows(message)) {
      _say('conversations.original_gone');
    } else if (_list.currentState?.show(message.clientId) ?? false) {
      setState(() => _tone(message.clientId));
    }
  }

  Future<void> _seek(int seq) async {
    if (_removed) return;
    _seeking = seq;
    await _repository.openChat(_chatId, at: seq);
    if (!mounted || _seeking != seq) return;
    final failed = _repository.historyState(_chatId) == HistoryState.failed;
    // Kept when it failed: trying again leads there.
    if (!failed) _seeking = null;
    _say(failed ? 'conversations.load_failed_title' : 'conversations.original_gone');
  }

  void _toNewest() {
    scope.voices.touched();
    _seeking = null;
    if (!_repository.hasNewerMessages(_chatId)) {
      _list.currentState?.toEnd();
      return;
    }
    _wantsEnd = true;
    unawaited(_repository.goToNewest(_chatId));
  }

  void _again() => unawaited(_repository.retryHistory(_chatId));

  // ------------------------------------------------------------- what was read

  /// The page is on the screen when nothing lies over it: a page that came after
  /// it, or another app.
  Animation<double>? _over;
  int _seenUpTo = 0;

  bool get _looking {
    final app = WidgetsBinding.instance.lifecycleState;
    return (app == null || app == AppLifecycleState.resumed) &&
        (_over?.isDismissed ?? true);
  }

  void _onCovered(AnimationStatus status) => _markRead();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _markRead();

  /// The message at [place] is the lowest that is on the screen. What was
  /// deleted between it and the next is read with it.
  void _onSeen(int place) {
    int? next;
    for (var at = place + 1; at < _shown.length && next == null; at++) {
      next = _shown[at].seq;
    }
    int? last;
    for (final message in _all.reversed) {
      if ((last = message.seq) != null) break;
    }
    final upTo = next != null ? next - 1 : last;
    if (upTo == null || upTo <= _seenUpTo) return;
    _seenUpTo = upTo;
    _markRead();
  }

  void _markRead() {
    if (_removed || _seenUpTo == 0 || !_looking) return;
    _repository.markRead(_chatId, _seenUpTo);
  }

  // --------------------------------------------------- what happens to messages

  /// The messages that were here when the chat was opened.
  Set<String> _there = const {};

  /// Those that were seen waiting to go: the light crosses them when they have.
  final _waited = <String>{};
  final _onTheirWay = <String>{};
  final _ours = <String>{};
  int _newest = 0;

  void _follow(List<Message> all) {
    final self = _repository.selfId;
    Message? came;
    var newest = _newest;
    for (final message in all.reversed) {
      final seq = message.seq;
      if (message.senderId == self) {
        final id = message.clientId;
        switch (message.state) {
          case MessageState.pending:
            _waited.add(id);
            _onTheirWay.add(id);
          case MessageState.sent:
            if (_onTheirWay.remove(id)) _announce((l10n) => l10n.t('kit.tick.sent'));
          case MessageState.failed:
            if (_onTheirWay.remove(id)) {
              _announce((l10n) => l10n.t('kit.not_sent'));
              if (_looking) SakinaHaptics.failed(context);
            }
        }
      } else if (seq != null && seq > _newest && !message.deleted) {
        came ??= message;
      }
      if (seq != null && seq > newest) newest = seq;
    }
    final before = _newest;
    _newest = newest;
    if (before == 0 || !_placed || came == null) return;
    final arrived = came;
    _announce((l10n) => isService(arrived)
        ? _serviceWords(l10n, arrived)
        : spokenMessage(
            l10n,
            arrived,
            who: _nameOf(l10n, arrived.senderId),
            answers: null,
            tick: null,
            links: !_repository.isStranger(_chatId),
          ));
  }

  /// Said to somebody who hears the screen, once it has been drawn.
  void _announce(String Function(L10n l10n) words) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _looking) Spoken.say(context, words(L10n.of(context)));
      });

  bool _rises(Message message) =>
      message.senderId == _repository.selfId &&
      !_there.contains(message.clientId) &&
      (message.state == MessageState.pending || _ours.contains(message.clientId));

  // ------------------------------------------------------------------- the field

  Message? _replyTo;
  Message? _editing;

  /// Whether this person had written to the other before.
  bool _wroteBefore = true;

  void _onSent(String clientId) {
    scope.voices.touched();
    _ours.add(clientId);
    _seeking = null;
    if (_replyTo != null) setState(() => _replyTo = null);
    _list.currentState?.toEnd();
    final first = !_wroteBefore && (_chat?.isDirect ?? false);
    _wroteBefore = true;
    if (!first) return;
    unawaited(askAboutAlerts(
      context,
      scope,
      name: _titleOf(L10n.of(context), _chat!),
      free: () => _looking && !_removed && !_saying.now,
    ));
  }

  // ------------------------------------------------------------ what is done here

  /// Says [key] at the foot of the page, after the frame that is being built.
  void _say(String key) => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showSakinaSnack(context, L10n.of(context).t(key));
      });

  /// Does [what] and says why when it was not to be.
  Future<bool> _attempt(Future<void> Function() what) async {
    try {
      await what();
      return true;
    } catch (err) {
      if (mounted) showSakinaSnack(context, L10n.of(context).problem(err));
      return false;
    }
  }

  @override
  void openMenu(BuildContext pressed, RowFacts facts) {
    scope.voices.touched();
    final message = facts.message;
    unawaited(showMessageMenu(
      pressed,
      message: message,
      author: facts.who,
      mine: facts.mine,
      tick: facts.tick,
      acts: facts.acts,
      lifted: (_) => LiftedMessage(facts: facts, host: this),
      onAct: (act) => this.act(act, message),
    ));
  }

  @override
  void act(MessageAct act, Message message) {
    scope.voices.touched();
    // As it is by now: it may have been sent or deleted while its menu was open.
    final now = _messageOf(message.clientId);
    if (!mounted) return;
    if (now == null) return _say('conversations.original_gone');
    final seq = now.seq;
    switch (act) {
      case MessageAct.again:
        unawaited(_attempt(() => _repository.retrySend(_chatId, now.clientId)));
      case MessageAct.answer:
        setState(() {
          _editing = null;
          _replyTo = now;
        });
      case MessageAct.copy:
        unawaited(_attempt(() => Clipboard.setData(ClipboardData(text: wordsOf(now)))));
        showSakinaSnack(context, L10n.of(context).t('conversations.copied'));
      case MessageAct.forward:
        unawaited(forwardMessages(context, scope, [now]));
      case MessageAct.change:
        setState(() {
          _replyTo = null;
          _editing = now;
        });
      case MessageAct.report when seq != null:
        unawaited(showReport(
          context,
          scope,
          target: ReportTarget.message(chatId: _chatId, seq: seq),
          name: _nameOf(L10n.of(context), now.senderId),
        ));
      case MessageAct.report:
        break;
      case MessageAct.delete:
        unawaited(seq == null ? _takeBack(now) : _delete(now, seq));
    }
  }

  Future<void> _delete(Message message, int seq) async {
    final everyone = await askToDelete(
      context,
      mine: message.senderId == _repository.selfId,
      direct: _chat?.isDirect ?? false,
    );
    if (everyone == null || !mounted) return;
    await _attempt(() => _repository.deleteMessage(_chatId, seq, forEveryone: everyone));
  }

  /// A message that never left this phone goes at once, and comes back as it was
  /// when that was a mistake.
  Future<void> _takeBack(Message message) async {
    final l10n = L10n.of(context);
    final id = message.clientId;
    final failed = message.state == MessageState.failed;
    if (failed) {
      _takenBack.take(_chatId, id);
    } else if (!await _attempt(() => _repository.discard(_chatId, id))) {
      return;
    }
    if (!mounted) return;
    final repository = _repository;
    final takenBack = _takenBack;
    showSakinaSnack(
      context,
      l10n.t('conversations.message_deleted'),
      // The file of a photo that was waiting is deleted with it.
      action: failed || !message.isMedia ? l10n.t('kit.undo') : null,
      onAction: failed
          ? () => takenBack.giveBack(id)
          : () => unawaited(repository.sendPayload(
                message.chatId,
                message.payload,
                clientId: id,
              )),
    );
  }

  @override
  void openLinkOf(FoundLink link) {
    scope.voices.touched();
    unawaited(openLink(context, link, settings: scope.settings));
  }

  @override
  void openPerson(String userId) {
    scope.voices.touched();
    unawaited(scope.pages.person(
      context,
      scope,
      userId,
      roomId: _removed ? null : _chatId,
    ));
  }

  void _openAbout() {
    final chat = _chat;
    if (chat == null) return;
    scope.voices.touched();
    final other = _repository.otherIn(chat);
    unawaited(other == null
        ? scope.pages.room(context, scope, _chatId)
        : scope.pages.person(context, scope, other.id));
  }

  void _search() {
    scope.voices.touched();
    unawaited(scope.pages.search(context, scope, chatId: _chatId));
  }

  bool _busy = false;

  Future<void> _fromFoot(Future<void> Function() what) async {
    if (_busy) return;
    setState(() => _busy = true);
    await _attempt(what);
    if (mounted) setState(() => _busy = false);
  }

  // ------------------------------------------------------------------- who it is

  String _titleOf(L10n l10n, ChatSummary chat) => chatTitle(
        l10n,
        chat,
        selfId: _repository.selfId,
        nameOf: _repository.nameOf,
      );

  String _nameOf(L10n l10n, String userId) {
    final chat = _chat;
    if (userId == _repository.selfId) return l10n.t('conversations.you');
    if (chat != null && !chat.isGroup) return _titleOf(l10n, chat);
    return personName(
      l10n,
      known: _repository.nameOf(userId),
      user: memberOf(chat, userId),
    );
  }

  String _serviceWords(L10n l10n, Message message) => serviceLine(
        l10n,
        message,
        selfId: _repository.selfId,
        channel: _chat?.isChannel ?? false,
        nameFor: (id) => personName(
          l10n,
          known: _repository.nameOf(id),
          user: memberOf(_chat, id),
        ),
      );

  /// What is true under the name. When somebody was here last is not known, so
  /// it is not said.
  String? _subOf(L10n l10n, ChatSummary chat, String title) {
    final typing = _removed
        ? null
        : typingWords(
            l10n,
            chat,
            typing: _repository.typingIn(_chatId),
            nameOf: _repository.nameOf,
          );
    if (typing != null) return typing;
    if (chat.isGroup) {
      // Who was taken out is not one of them.
      return l10n.n('people.n.members', chat.memberCount - (_removed ? 1 : 0));
    }
    if (chat.isChannel) return l10n.n('people.n.subscribers', chat.memberCount);
    final username = _repository.otherIn(chat)?.username;
    if (username == null || username.isEmpty || title == '@$username') return null;
    return '@$username';
  }

  // --------------------------------------------------------------------- the rows

  final _rows = <String, MessageRow>{};
  late L10n _l10n;

  // What every row asks for, read once for all of them.
  bool _online = true;
  bool _stranger = false;
  bool _writes = false;
  String? _waits;

  Widget _row(BuildContext context, int index) {
    final message = _shown[index];
    final facts = _factsOf(index);
    final kept = _rows[message.clientId];
    if (kept != null && kept.facts == facts) return kept;
    return _rows[message.clientId] = MessageRow(
      key: ValueKey(message.clientId),
      facts: facts,
      host: this,
    );
  }

  /// The day that begins with the message at [index].
  String? _dayOver(int index) {
    final at = _shown[index].createdAt;
    return index > 0 && sameDay(_shown[index - 1].createdAt, at)
        ? null
        : dayLine(_l10n, at);
  }

  RowFacts _factsOf(int index) {
    final l10n = _l10n;
    final message = _shown[index];
    final before = index == 0 ? null : _shown[index - 1];
    final after = index + 1 < _shown.length ? _shown[index + 1] : null;
    final day = _dayOver(index);
    final line = message.clientId == _lineOver;

    if (isService(message)) {
      return RowFacts(
        message: message,
        service: _serviceWords(l10n, message),
        day: day,
        unreadLine: line,
        first: index == 0,
      );
    }

    final chat = _chat!;
    final kind = ChatKindOf.of(chat);
    final mine = message.senderId == _repository.selfId;
    final fromAbove = !line && runsOn(before, message);
    final goesOn =
        after != null && after.clientId != _lineOver && runsOn(message, after);
    final others = kind == ChatKindOf.group && !mine;
    final name = _nameOf(l10n, message.senderId);
    final acts = actsOf(
      message,
      selfId: _repository.selfId,
      kind: kind,
      canWrite: _writes,
      fieldFree: !_saying.now && !_saying.waits,
      stranger: _stranger,
      here: !_removed,
      now: DateTime.now(),
    );
    final last = index == _shown.length - 1;
    return RowFacts(
      message: message,
      day: day,
      unreadLine: line,
      first: index == 0,
      mine: mine,
      chain: chainOf(fromAbove: fromAbove, goesOn: goesOn),
      who: name,
      author: others && !fromAbove ? name : null,
      withFaces: others,
      face: others && !goesOn
          ? _repository.person(message.senderId) ??
              memberOf(chat, message.senderId) ??
              PublicUser(id: message.senderId, displayName: name)
          : null,
      faceName: others && !goesOn ? name : '',
      tick: mine
          ? tickOf(
              message,
              othersRead: chat.isChannel ? null : chat.othersReadUpToSeq,
              online: _online,
            )
          : null,
      quoted: _quotedBy(l10n, message),
      acts: acts,
      swipes: acts.contains(MessageAct.answer),
      rests: _saying.now,
      links: !_stranger,
      covered: _stranger && !mine,
      // At the end of the list it stands there by itself.
      waits: message.clientId == _waits && !last,
      refusal: switch (_repository.refusalOf(message.clientId)) {
        final why? when message.state == MessageState.failed => l10n.problem(why),
        _ => null,
      },
      found: message.clientId == _toned,
      lit: _waited.contains(message.clientId),
    );
  }

  /// Messages that are quoted and are not among those in memory.
  final _elsewhere = <int, Message?>{};
  final _asked = <int>{};

  Quoted? _quotedBy(L10n l10n, Message message) {
    final seq = message.replyToSeq;
    if (seq == null) return null;
    final original = _repository.messageAt(_chatId, seq) ?? _elsewhere[seq];
    if (original == null) {
      _lookFor(seq);
      // It keeps its place while it is looked for on this phone.
      return (
        author: _elsewhere.containsKey(seq) ? l10n.t('message_unavailable') : ' ',
        authorId: null,
        text: _elsewhere.containsKey(seq) ? '' : ' ',
        icon: null,
        seq: seq,
      );
    }
    if (original.deleted) {
      return (
        author: l10n.t('conversations.original_gone'),
        authorId: null,
        text: '',
        icon: null,
        seq: null,
      );
    }
    final said = messageLine(l10n, original);
    return (
      author: _nameOf(l10n, original.senderId),
      authorId: original.senderId == _repository.selfId || !(_chat?.isGroup ?? false)
          ? null
          : original.senderId,
      text: said.text,
      icon: said.icon,
      seq: seq,
    );
  }

  void _lookFor(int seq) {
    if (!_asked.add(seq)) return;
    unawaited(() async {
      Message? found;
      try {
        final here = await _repository.store.loadAround(_chatId, seq, each: 1);
        found = here.where((message) => message.seq == seq).firstOrNull;
      } catch (_) {
        // Not to be read now: it stands as one that is not here.
      }
      if (mounted) setState(() => _elsewhere[seq] = found);
    }());
  }

  /// The last of one's own that waits, while there is no way to the server.
  String? _lastWaiting() {
    if (_online) return null;
    for (final message in _shown.reversed) {
      if (message.seq != null) return null;
      if (message.state == MessageState.pending) return message.clientId;
    }
    return null;
  }

  // ---------------------------------------------------------------------- the page

  @override
  Widget build(BuildContext context) {
    final l10n = _l10n = L10n.of(context);
    final chat = _chat;
    _online = _repository.line == LineState.fine;
    _stranger = _repository.isStranger(_chatId);
    _writes = !_removed && chat != null && _repository.canWrite(chat);
    _waits = _lastWaiting();

    if (_startUnread case final id?) {
      _startUnread = null;
      final place = _shown.indexWhere((message) => message.clientId == id);
      if (place >= 0) {
        _start = ConversationStart.top(
          id,
          gap: MessageRow.overUnread(
            context,
            day: _dayOver(place),
            first: place == 0,
          ),
        );
      }
    }

    final title = chat == null ? '' : _titleOf(l10n, chat);
    final sub = chat == null ? null : _subOf(l10n, chat, title);
    final face = chat == null
        ? null
        : SakinaFace.chat(scope: scope, chat: chat, name: title, size: 40);
    final foot = _footNow(chat);
    final opens = chat != null && !_removed;
    return KeptPage(
      of: (
        l10n,
        title,
        sub,
        (face?.id, face?.photoKey, face?.room),
        opens,
        foot,
      ),
      make: () => SakinaPage.fixed(
        ground: SakinaGround.chat,
        title: SakinaTitle(
          title,
          sub: sub,
          face: face,
          onTap: opens ? _openAbout : null,
        ),
        actions: [
          if (opens)
            SakinaIconButton(
              icon: SakinaIcons.search,
              label: l10n.t('kit.search'),
              onPressed: _search,
            ),
        ],
        banner: ConnectionBanner(repository: _repository),
        body: Turning(_thread),
        foot: _foot(l10n, foot),
      ),
    );
  }

  _Foot _footNow(ChatSummary? chat) => (
        what: _removed
            ? _FootOf.removed
            : chat != null && chat.blocked
                ? _FootOf.blocked
                : chat != null && !chat.canPost
                    ? chat.isChannel
                        ? _FootOf.sound
                        : _FootOf.readOnly
                    : _FootOf.field,
        person: chat != null && chat.blocked ? _repository.otherIn(chat)?.id : null,
        muted: chat?.muted ?? false,
        busy: _busy,
        replyTo: _replyTo,
        editing: _editing,
        fresh: _fresh,
        arrived: widget.arrived,
      );

  Widget _foot(L10n l10n, _Foot now) => switch (now.what) {
        _FootOf.removed => FootNote(l10n.t('conversations.removed_foot')),
        _FootOf.readOnly => FootNote(l10n.t('kit.readonly')),
        _FootOf.blocked => FootButton(
            label: l10n.t('conversations.unblock'),
            busy: now.busy,
            onPressed: () => _fromFoot(() async {
              if (now.person case final person?) {
                await _repository.people.unblock(person);
              }
            }),
          ),
        _FootOf.sound => FootButton(
            label: l10n.t(now.muted ? 'conversations.unmute' : 'conversations.mute'),
            busy: now.busy,
            onPressed: () => _fromFoot(
              () => _repository.changeSettings(_chatId, muted: !now.muted),
            ),
          ),
        _FootOf.field => Composer(
            scope: scope,
            chatId: _chatId,
            replyTo: now.replyTo,
            editing: now.editing,
            onLeaveReply: () => setState(() => _replyTo = null),
            onLeaveEditing: () => setState(() => _editing = null),
            onSent: _onSent,
            focusFirst: now.fresh,
            arrived: now.arrived,
          ),
      };

  Widget _thread(BuildContext context) {
    final chat = _chat;
    final history = _repository.historyState(_chatId);
    final empty = chat != null && _shown.isEmpty;
    final untouched = empty && chat.lastSeq == 0;
    if (chat == null || !_ready && !untouched) {
      // From the first frame: what comes meanwhile takes its place when the page
      // has arrived.
      return const ThreadLoading();
    }
    final covered = MediaQuery.paddingOf(context);
    final noted = _waits != null && _shown.last.clientId == _waits;
    final side = threadSide(context);
    final right = threadSide(context) - bubbleSide(context) + _downSide;
    return Stack(
      fit: StackFit.expand,
      children: [
        // What lies over the list is said to the list. A message does not ask for
        // it, and is not built again while the keyboard comes up.
        MediaQuery(
          data: MediaQuery.of(context).copyWith(
            padding: EdgeInsets.zero,
            viewPadding: EdgeInsets.zero,
          ),
          child: ConversationList(
            key: _list,
            messages: _shown,
            itemBuilder: _row,
            header: _overOldest(chat, history, untouched: untouched),
            start: _start,
            more: !_removed && _repository.hasNewerMessages(_chatId),
            onOlder: _older,
            onNewer: () => unawaited(_repository.loadNewerMessages(_chatId)),
            onSeen: _onSeen,
            away: _away,
            rises: _rises,
            covered: EdgeInsets.only(top: covered.top, bottom: covered.bottom),
            note: noted
                ? Padding(
                    padding: EdgeInsets.symmetric(horizontal: side),
                    child: const Align(
                      alignment: Alignment.topRight,
                      child: WaitsForNetwork(),
                    ),
                  )
                : null,
            noteHeight: noted
                ? WaitsForNetwork.heightFor(
                    context,
                    MediaQuery.sizeOf(context).width - side * 2,
                  )
                : 0,
          ),
        ),
        Positioned(
          right: right,
          bottom: covered.bottom + _downOver,
          child: ToNewest(
            away: _away,
            unread: chat.unread,
            onPressed: _toNewest,
          ),
        ),
      ],
    );
  }

  static const double _downSide = 16;
  static const double _downOver = 4;

  void _older() {
    if (!_removed) unawaited(_repository.loadOlderMessages(_chatId));
  }

  /// What stands over the oldest message that is here.
  Widget? _overOldest(ChatSummary chat, HistoryState history, {required bool untouched}) {
    if (_removed) return null;
    if (untouched) {
      final other = _repository.otherIn(chat);
      if (other != null) return NewChat(scope: scope, person: other);
      return chat.role == 'owner' ? ThreadMade(channel: chat.isChannel) : null;
    }
    if (history == HistoryState.failed) {
      if (_little) return ThreadFailed(onAgain: _again);
      // Without a network the line under the header has said it already, and what
      // is missing comes by itself.
      return _online ? ThreadOlder(failed: true, onAgain: _again) : null;
    }
    if (_shown.isEmpty || !_repository.hasMoreHistory(_chatId)) return null;
    return history == HistoryState.ready && _repository.historyLoading(_chatId)
        ? ThreadOlder(failed: false, onAgain: _again)
        : null;
  }
}

/// What stands at the foot of a chat.
enum _FootOf { field, blocked, sound, readOnly, removed }

typedef _Foot = ({
  _FootOf what,
  String? person,
  bool muted,
  bool busy,
  Message? replyTo,
  Message? editing,
  bool fresh,
  PickedMedia? arrived,
});
