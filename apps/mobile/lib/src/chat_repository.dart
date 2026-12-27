import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:uuid/uuid.dart';

import 'api_client.dart';
import 'local_store.dart';
import 'media_service.dart';
import 'models.dart';
import 'socket_client.dart';

/// Whether the history of a chat has come from the server in this run.
enum HistoryState { idle, loading, failed, ready }

/// Sits between the socket and the UI, and owns the one rule that makes this
/// app work on a bad network: **nothing reaches a widget except through
/// [LocalStore]**. Frames arrive, get written to SQLite, and only then does the
/// UI get told to re-read. A dropped connection therefore changes nothing about
/// what is on screen.
///
/// Frames are applied one after another, in the order they came. The outbox is
/// in the database too: what a person wrote waits there and goes out from there,
/// one message at a time, so the order they wrote in is the order everybody
/// reads.
class ChatRepository extends ChangeNotifier {
  /// [known] is the list when it was read from the phone already.
  /// [onMyself] hears of this person's own name and photo as the server has them,
  /// and [onEmail] of the address they sign in with.
  /// [media] takes attachments to storage.
  ChatRepository({
    required this.api,
    required this.store,
    required this.socket,
    required this.selfId,
    List<ChatSummary> known = const [],
    this.onMyself,
    this.onEmail,
    this.media,
  })  : _chats = known,
        _loading = known.isEmpty {
    for (final chat in known) {
      for (final person in chat.members) {
        _people[person.id] = person;
      }
    }
    _frameSub = socket.frames.listen(_onFrame);
    _stateSub = socket.connectionState.listen(_onConnectionState);
  }

  final ApiClient api;
  final LocalStore store;
  final SocketClient socket;
  final String selfId;
  final void Function(PublicUser me)? onMyself;
  final void Function(String email)? onEmail;
  final MediaService? media;

  static const _uuid = Uuid();

  late final StreamSubscription<Map<String, dynamic>> _frameSub;
  late final StreamSubscription<SocketStatus> _stateSub;

  // ------------------------------------------------------------ the connection

  SocketStatus _connection = SocketStatus.disconnected;
  SocketStatus get connection => _connection;

  /// The server no longer speaks this version's language: the app has to be
  /// updated, and does not try again by itself.
  bool get mustUpdate => _connection == SocketStatus.mustUpdate;

  bool get _connected => socket.current == SocketStatus.connected;

  void _onConnectionState(SocketStatus state) {
    _connection = state;
    if (state == SocketStatus.disconnected || state == SocketStatus.mustUpdate) {
      _answerAll(const _Lost());
      if (_loading) {
        _loading = false;
        _firstLoadFailed = true;
      }
    }
    if (!_disposed) notifyListeners();
  }

  // ------------------------------------------------------------------ the list

  List<ChatSummary> _chats;
  List<ChatSummary> get chats => _chats;

  /// True until the first list is known: read from the phone, or brought by the
  /// first sync.
  ///
  /// Distinguishes "we do not know yet" from "there is nothing", which are the
  /// same picture and completely different sentences. Without it somebody with
  /// fifty chats reads "no chats yet, start one" on a new phone, for as long as
  /// the first sync takes.
  bool _loading;
  bool get loading => _loading;

  /// There is no list on the phone and the first sync did not come.
  bool _firstLoadFailed = false;
  bool get firstLoadFailed => _firstLoadFailed;

  void _listIsKnown() {
    _loading = false;
    _firstLoadFailed = false;
  }

  /// Load whatever the device already knows, before any network call. The chat
  /// list must be on screen at launch even with the radio off.
  Future<void> bootstrap() async {
    try {
      for (final person in await store.loadPeople()) {
        _people.putIfAbsent(person.id, () => person);
      }
      // Nothing to read again when it came with the constructor.
      if (_chats.isEmpty) {
        final chats = await store.loadChats();
        if (_disposed) return;
        _chats = chats;
        if (chats.isNotEmpty) _listIsKnown();
      }
    } catch (err) {
      _note('the list could not be read from the phone', err);
    }
    if (!_disposed) notifyListeners();
    try {
      await media?.letGoOfOthers(await store.filesWaiting());
    } catch (err) {
      _note('the files that wait were not looked through', err);
    }
  }

  /// Keeps a chat as an HTTP answer gives it: a new one, or one whose settings
  /// were just changed.
  Future<void> adopt(ChatSummary chat) => _takeSummaries([chat]);

  Future<void> _takeSummaries(List<ChatSummary> chats) async {
    if (_disposed) return;
    await _afterSummaries(chats, await store.upsertChats(chats, selfId: selfId));
  }

  Future<void> _afterSummaries(List<ChatSummary> chats, Map<String, int> readFurther) async {
    if (_disposed) return;
    await _learn([for (final chat in chats) ...chat.members]);
    for (final chat in chats) {
      final last = chat.lastMessage;
      if (last != null) _fold(chat.id, [last], onlyKnown: true);
    }
    // Read here while there was no connection to say so.
    for (final MapEntry(key: chatId, value: upToSeq) in readFurther.entries) {
      _sayRead(chatId, upToSeq);
    }
    final list = await store.loadChats();
    if (_disposed) return;
    _chats = list;
    _scheduleNotify();
  }

  // ---------------------------------------------------------------- the people

  final Map<String, PublicUser> _people = {};

  /// The last name known for a person, also after they left; their @name when
  /// they have given none. Null for somebody never seen.
  String? nameOf(String userId) {
    final person = _people[userId];
    if (person == null) return null;
    if (person.displayName.isNotEmpty) return person.displayName;
    final username = person.username;
    return username == null || username.isEmpty ? null : '@$username';
  }

  PublicUser? person(String userId) => _people[userId];

  /// Remembers people met outside the chat list, in a page of members say.
  Future<void> learnPeople(Iterable<PublicUser> people) async {
    if (await _learn(people)) _scheduleNotify();
  }

  Future<bool> _learn(Iterable<PublicUser> people) async {
    final news = <String, PublicUser>{};
    for (final person in people) {
      final known = _people[person.id];
      if (known == null ||
          known.displayName != person.displayName ||
          known.username != person.username ||
          known.avatarKey != person.avatarKey) {
        news[person.id] = person;
      }
    }
    if (news.isEmpty || _disposed) return false;
    _people.addAll(news);
    await store.putPeople(news.values);
    return true;
  }

  Future<void> _onPerson(PublicUser person) async {
    _people[person.id] = person;
    await store.putPerson(person);
    _listDirty = true;
    _scheduleNotify();
    // The frame has no `about` in it: for our own id it only says that
    // something changed.
    if (person.id == selfId) unawaited(_readMyself());
  }

  Future<void> _readMyself() async {
    try {
      final res = await api.call('GET', '/v1/me');
      if (_disposed) return;
      final me = PublicUser.fromJson(Map<String, dynamic>.from(res['user'] as Map));
      if (await _learn([me])) _scheduleNotify();
      if (_disposed) return;
      onMyself?.call(me);
      for (final identity in (res['identities'] as List?) ?? const []) {
        if (identity case {'kind': 'email', 'value': final String email}) {
          onEmail?.call(email);
          break;
        }
      }
    } catch (err) {
      _note('own profile not read', err);
    }
  }

  // ----------------------------------------------------------- what is on screen

  final Map<String, _Room> _rooms = {};
  _Room _room(String chatId) => _rooms[chatId] ??= _Room();

  /// The conversation that is in memory: oldest first, unsent last. A deleted
  /// message is in it and draws nothing; a quote of it says that it was deleted.
  /// The list is a copy that does not change; a later call gives the next one.
  List<Message> messagesFor(String chatId) => _rooms[chatId]?.view ?? const [];

  /// The message with this number if it is in memory.
  Message? messageAt(String chatId, int seq) => _rooms[chatId]?.at(seq);

  /// Whether the message a quote points at is known to have been deleted.
  bool wasDeleted(String chatId, int seq) => messageAt(chatId, seq)?.deleted ?? false;

  /// Which chat is on screen. Lets the repository avoid loading history for
  /// chats nobody is looking at.
  String? _activeChatId;

  HistoryState historyState(String chatId) => _rooms[chatId]?.history ?? HistoryState.idle;
  bool historyLoading(String chatId) {
    final room = _rooms[chatId];
    return room != null && (room.fetching || room.asking);
  }

  /// False once the server has said there is nothing older. Until it was asked
  /// this is true, which is optimistic on purpose — the alternative is hiding
  /// the scroll-back affordance from someone who does have history.
  bool hasMoreHistory(String chatId) => _rooms[chatId]?.hasMore ?? true;

  /// Called when a chat screen opens.
  ///
  /// Local first, network second, and the order is the whole design: the
  /// cached conversation paints on the first frame with the radio off, and the
  /// server's copy merges in behind it. A messenger that shows a spinner where
  /// the conversation was is a messenger that feels broken on a bad connection,
  /// which in this market is most connections.
  Future<void> openChat(String chatId) async {
    _activeChatId = chatId;
    final room = _room(chatId);
    // Said before the first await, so the first frame of the screen has it.
    if (!room.fetched) room.history = HistoryState.loading;

    if (!room.loaded) await _load(chatId, room);
    if (_disposed) return;

    // The socket only ever carries what happened while this device was
    // listening. Everything said before it first connected — which on a new
    // install is the entire conversation — only exists on the server until
    // somebody asks for it. A chat counts as fetched only once that came.
    if (!room.fetched) await _fetchNewest(chatId);
  }

  Future<void> retryHistory(String chatId) async {
    final room = _room(chatId);
    if (room.fetched || room.fetching) return;
    room.history = HistoryState.loading;
    _scheduleNotify();
    await _fetchNewest(chatId);
  }

  void closeChat(String chatId) {
    if (_activeChatId == chatId) _activeChatId = null;
    _rooms[chatId]?.shorten(LocalStore.pageSize);
  }

  Future<void> _load(String chatId, _Room room) async {
    // Read again when something was written while the page was being read.
    int turn;
    List<Message> page;
    do {
      turn = room.touched;
      page = await store.loadMessages(chatId);
      if (_disposed) return;
    } while (turn != room.touched);
    room.replaceAll(page);
    notifyListeners();
  }

  Future<void> _fetchNewest(String chatId) async {
    final room = _room(chatId);
    if (room.fetching) return;
    room.fetching = true;
    _scheduleNotify();

    try {
      final page = await api.history(chatId);
      if (_disposed || !identical(_rooms[chatId], room)) return;
      // Written to disk before it is shown, so the next cold start has it even
      // if the app dies in the meantime.
      await _takeNewestPage(chatId, page.messages, hasMore: page.hasMore);
      room
        ..fetched = true
        ..history = HistoryState.ready;
    } catch (err) {
      // Offline, or the server refused. The cached conversation stays on
      // screen and stays correct: a chat that empties itself because the radio
      // is off is a worse answer than a slightly stale one.
      _note('history not fetched', err);
      room.history = HistoryState.failed;
    } finally {
      room.fetching = false;
      _scheduleNotify();
    }
  }

  Future<void> _takeNewestPage(
    String chatId,
    List<Message> messages, {
    required bool hasMore,
  }) async {
    final (:standing, :moved) =
        await store.receiveNewestPage(chatId, messages, selfId: selfId);
    if (_disposed) return;
    final room = _rooms[chatId];
    if (moved && room != null && room.loaded) {
      // The page starts after a gap. What is before the gap leaves the screen
      // and comes back by reading up to it.
      await _load(chatId, room);
    } else {
      _fold(chatId, standing, page: true);
    }
    room?.hasMore = hasMore;
    _listDirty = true;
    _scheduleNotify();
  }

  /// Scroll-back: the page before the oldest message currently loaded, from the
  /// phone when it is here and from the server when it is not.
  ///
  /// Safe to call on every scroll frame — it returns immediately when a
  /// request is already running or the server has said there is no more.
  Future<void> loadOlderMessages(String chatId) async {
    final room = _rooms[chatId];
    if (room == null || room.fetching || room.asking) return;
    if (!room.hasMore || room.restingAfterFailure) return;

    // Only acked messages have a seq, and only a seq can anchor a page. A chat
    // holding nothing but unsent drafts has no server history to page into.
    final oldest = room.oldestSeq;
    if (oldest == null) return;
    if (oldest <= 1) {
      room.hasMore = false;
      _scheduleNotify();
      return;
    }

    room.asking = true;
    _scheduleNotify();
    try {
      final here = await store.loadOlder(chatId, before: oldest);
      if (_disposed) return;
      if (here.isNotEmpty) {
        // Unless the conversation was read anew meanwhile, from elsewhere.
        if (room.oldestSeq == oldest) _fold(chatId, here, page: true);
        return;
      }
      final page = await api.history(chatId, beforeSeq: oldest);
      if (_disposed) return;
      final standing = await store.receive(page.messages, selfId: selfId);
      if (_disposed || room.oldestSeq != oldest) return;
      _fold(chatId, standing, page: true);
      room.hasMore = page.hasMore;
    } catch (err) {
      _note('older messages not fetched', err);
      room.restAfterFailure();
    } finally {
      room.asking = false;
      _scheduleNotify();
    }
  }

  /// Folds copies the store took into a conversation that is in memory.
  ///
  /// A chat that was never opened has none, and gets none here: it is read from
  /// the store when it opens. What is older than the oldest in memory is only
  /// added as a [page] that reaches up to it, and with [onlyKnown] nothing is
  /// added at all.
  void _fold(
    String chatId,
    List<Message> messages, {
    bool page = false,
    bool onlyKnown = false,
  }) {
    if (messages.isEmpty) return;
    _rooms[chatId]?.fold(messages, page: page, onlyKnown: onlyKnown);
    _listDirty = true;
    _scheduleNotify();
  }

  void _foldAll(List<Message> messages) {
    final byChat = <String, List<Message>>{};
    for (final message in messages) {
      (byChat[message.chatId] ??= []).add(message);
    }
    byChat.forEach((chatId, together) => _fold(chatId, together));
  }

  // ----------------------------------------------------------------- the frames

  final Queue<Map<String, dynamic>> _inbox = Queue();
  bool _draining = false;

  void _onFrame(Map<String, dynamic> frame) {
    _inbox.add(frame);
    if (!_draining) unawaited(_drain());
  }

  /// Applies what came, in order and one after another. Messages that are
  /// waiting together are written together: a burst is one transaction and one
  /// rebuild.
  Future<void> _drain() async {
    _draining = true;
    try {
      while (_inbox.isNotEmpty && !_disposed) {
        final frame = _inbox.removeFirst();
        final kind = frame['t'];
        try {
          if (kind == 'message') {
            final together = [frame];
            while (_inbox.isNotEmpty && _inbox.first['t'] == 'message') {
              together.add(_inbox.removeFirst());
            }
            await _onMessages(together);
          } else {
            await _apply(frame);
          }
        } catch (err) {
          _note('a $kind frame was not applied', err);
        }
      }
    } finally {
      _draining = false;
    }
  }

  /// What went wrong, for the log: its kind and nothing from inside it, since a
  /// database error repeats the row it was about.
  static void _note(String what, Object err) => debugPrint(
        '$what (${err is ApiException ? '${err.code}, ${err.status}' : err.runtimeType})',
      );

  static Map<String, dynamic> _map(Object? value) => Map<String, dynamic>.from(value! as Map);

  static List<Message> _messages(Object? value) => [
        for (final m in value as List<dynamic>? ?? const []) Message.fromJson(_map(m)),
      ];

  Future<void> _onMessages(List<Map<String, dynamic>> frames) async {
    final messages = <Message>[];
    for (final frame in frames) {
      try {
        messages.add(Message.fromJson(_map(frame['d'])));
      } catch (err) {
        _note('a message frame could not be read', err);
      }
    }
    final standing = await store.receive(messages, selfId: selfId);
    if (_disposed) return;
    for (final message in messages) {
      _endTyping(message.chatId, message.senderId);
    }
    _foldAll(standing);
    _watchForGaps();
    if (messages.any((m) => !_chats.any((chat) => chat.id == m.chatId))) _fetchListSoon();
  }

  Future<void> _apply(Map<String, dynamic> frame) async {
    final kind = frame['t'];
    switch (kind) {
      case 'ready':
        await _onReady(_map(frame['d']));

      // Someone added you to a group, renamed it, or promoted you.
      //
      // Without this frame the chat only appears at the next reconnect, and a
      // phone stays connected for hours — so being added to a group would look
      // like nothing happening at all.
      case 'chat':
        await _takeSummaries([ChatSummary.fromJson(_map(frame['d']))]);
        _watchForGaps();

      // Removed, or you left from another device, or the room was taken down.
      case 'chat_removed':
        final chatId = _map(frame['d'])['chat_id'] as String;
        await store.removeChat(chatId);
        _forget(chatId);
        _chats = await store.loadChats();
        _scheduleNotify();

      case 'sent':
        await _onSent(_map(frame['d']));

      case 'sync':
        await _onSync(_map(frame['d']));

      case 'changed':
        final data = _map(frame['d']);
        await _takeChange(
          Message.fromJson(_map(data['message'])),
          hideSeq: (data['hide_seq'] as num?)?.toInt(),
        );

      case 'read':
        final data = _map(frame['d']);
        final chatId = data['chat_id'] as String;
        final upToSeq = data['up_to_seq'] as int;
        // Our own id: read on another of our phones.
        if (data['user_id'] == selfId) {
          await store.setReadCursor(chatId, upToSeq, selfId: selfId);
        } else {
          await store.setOthersRead(chatId, upToSeq);
        }
        _listDirty = true;
        _scheduleNotify();

      case 'typing':
        final data = _map(frame['d']);
        _onTyping(data['chat_id'] as String, data['user_id'] as String);

      case 'user':
        await _onPerson(PublicUser.fromJson(_map(frame['d'])));

      case 'new_sign_in' || 'report_closed':
        if (!_notices.isClosed) _notices.add(frame);

      case 'error':
        await _onError(_map(frame['d']));
    }
  }

  final _notices = StreamController<Map<String, dynamic>>.broadcast();

  /// The `new_sign_in` and `report_closed` frames as they came, `t` and `d`.
  Stream<Map<String, dynamic>> get notices => _notices.stream;

  Future<void> _onReady(Map<String, dynamic> data) async {
    final chats = [
      for (final chat in data['chats'] as List<dynamic>) ChatSummary.fromJson(_map(chat)),
    ];
    final readFurther = await store.takeList(chats, selfId: selfId);
    if (_disposed) return;
    final present = {for (final chat in chats) chat.id};
    _rooms.keys.where((id) => !present.contains(id)).toList().forEach(_forget);
    _gapAsked.clear();
    await _afterSummaries(chats, readFurther);
    if (_disposed) return;
    _listIsKnown();

    final user = data['user'];
    if (user is Map) {
      final me = PublicUser.fromJson(_map(user));
      await _learn([me]);
      onMyself?.call(me);
    }
    if (_disposed) return;

    await _sync();
    _unanswered.clear();
    _uploadLater.clear();
    unawaited(_pump());
    unawaited(_upload());

    // The page that did not come before.
    final active = _activeChatId;
    final room = _rooms[active];
    if (active != null && room != null) {
      room.restingUntil = null;
      if (room.history == HistoryState.failed) unawaited(retryHistory(active));
    }
  }

  void _forget(String chatId) {
    _rooms.remove(chatId);
    _readUpTo.remove(chatId);
    _typing.removeWhere((key, _) => key.$1 == chatId);
  }

  // -------------------------------------------------------------- catching up

  /// Called when a push says something changed, and when somebody asks for what
  /// is new.
  ///
  /// The push carries a chat id and a seq, never message text, so the content
  /// still has to be fetched. If the socket is up this is a cheap sync frame;
  /// if it is not, it is tried now, and opening it brings the same.
  Future<void> catchUp() async {
    if (_connected) {
      await _sync();
      unawaited(_pump());
    } else {
      socket.wake();
    }
  }

  /// [catchUp], and the list of chats asked for anew.
  Future<void> resync() async {
    if (_firstLoadFailed && !mustUpdate) {
      _firstLoadFailed = false;
      _loading = true;
      notifyListeners();
    }
    await catchUp();
    await _fetchList();
  }

  Future<void> _fetchList() async {
    try {
      final chats = await api.listChats();
      if (_disposed) return;
      await _takeSummaries(chats);
      _listIsKnown();
      _scheduleNotify();
    } on ApiException catch (err) {
      _note('the list was not fetched', err);
    }
  }

  Timer? _listTimer;

  /// A message came for a chat this phone does not know. Its `chat` frame is
  /// usually right behind it.
  void _fetchListSoon() {
    if (_disposed || (_listTimer?.isActive ?? false)) return;
    _listTimer = Timer(const Duration(seconds: 1), () => unawaited(_fetchList()));
  }

  /// As many chats as one `sync` frame holds.
  static const _cursorsInOne = 500;

  /// Tells the server where we got to, in every chat or in some; it replies with
  /// the diff.
  Future<void> _sync([Set<String>? only]) async {
    final cursors = [
      for (final cursor in await store.syncCursors())
        if (only == null || only.contains(cursor.chatId)) cursor,
    ];
    for (var from = 0; from < cursors.length; from += _cursorsInOne) {
      socket.send({
        't': 'sync',
        'd': {
          'cursors': [
            for (final cursor
                in cursors.sublist(from, min(from + _cursorsInOne, cursors.length)))
              {
                'chat_id': cursor.chatId,
                'last_seq': cursor.lastSeq,
                'change_seq': cursor.changeSeq,
                'hide_seq': cursor.hideSeq,
              },
          ],
        },
      });
    }
  }

  final Set<String> _askAgain = {};
  Timer? _askAgainTimer;

  /// Asks for these chats once more, together with whatever else is to be asked
  /// for in the next moment.
  void _syncSoon(String chatId, {Duration after = const Duration(milliseconds: 50)}) {
    _askAgain.add(chatId);
    if (_askAgainTimer?.isActive ?? false) return;
    if (_disposed) return;
    _askAgainTimer = Timer(after, () {
      final chats = {..._askAgain};
      _askAgain.clear();
      if (_connected && !_disposed) unawaited(_sync(chats));
    });
  }

  Future<void> _onSync(Map<String, dynamic> data) async {
    final chatId = data['chat_id'] as String;
    final standing = await store.receiveSync(
      chatId,
      _messages(data['messages']),
      _messages(data['changes']),
      changeSeq: (data['change_seq'] as num?)?.toInt(),
      hideSeq: (data['hide_seq'] as num?)?.toInt(),
      selfId: selfId,
    );
    if (_disposed) return;
    _fold(chatId, standing);

    if (data['more_changes'] == true) _syncSoon(chatId);
    // `has_more` means we fell too far behind to catch up inline; the newest is
    // fetched over HTTP rather than dragged through the socket, and what is
    // between comes when somebody reads up to it.
    if (data['has_more'] == true) unawaited(_backfill(chatId));
  }

  final Set<String> _backfilling = {};

  Future<void> _backfill(String chatId) async {
    if (!_backfilling.add(chatId)) return;
    try {
      final page = await api.history(chatId, limit: 100);
      if (_disposed) return;
      await _takeNewestPage(chatId, page.messages, hasMore: page.hasMore);
    } catch (err) {
      _note('backfill failed', err);
      _watchForGaps(after: const Duration(seconds: 10));
    } finally {
      _backfilling.remove(chatId);
    }
  }

  Timer? _gapTimer;

  /// How often each chat was asked for since `ready` because of a gap.
  final Map<String, int> _gapAsked = {};

  /// `seq` has no holes, so a number that was skipped is a message that is
  /// missing here. Usually it is a moment behind, on another path.
  void _watchForGaps({Duration after = const Duration(seconds: 1)}) {
    if (_disposed || (_gapTimer?.isActive ?? false)) return;
    _gapTimer = Timer(after, () async {
      if (!_connected || _disposed) return;
      final chats = await store.chatsWithGaps();
      for (final chatId in chats.difference(_backfilling)) {
        final asked = _gapAsked[chatId] = (_gapAsked[chatId] ?? 0) + 1;
        if (asked <= 3) _syncSoon(chatId);
      }
    });
  }

  /// A message as it now is, from a `changed` frame or the answer to our own
  /// request.
  Future<void> _takeChange(Message message, {int? hideSeq}) async {
    if (_disposed) return;
    final (:standing, :result) =
        await store.receiveChange(message, hideSeq: hideSeq, selfId: selfId);
    if (_disposed) return;
    _fold(message.chatId, standing);
    if (result == ChangeResult.behind) _syncSoon(message.chatId);
  }

  // ---------------------------------------------------------- changing messages

  /// New words for this person's own message. Throws [ApiException].
  Future<void> editText(String chatId, int seq, String text) async {
    await _takeChange(await _patiently(() => api.editMessage(chatId, seq, text)));
  }

  /// Removes a message from everybody's phones or from this person's own.
  /// Throws [ApiException].
  Future<void> deleteMessage(String chatId, int seq, {required bool forEveryone}) async {
    final (:message, :hideSeq) = await _patiently(
      () => api.takeAwayMessage(chatId, seq, forEveryone: forEveryone),
    );
    await _takeChange(message, hideSeq: hideSeq);
  }

  /// This person's own settings for a chat. Throws [ApiException].
  Future<void> changeSettings(
    String chatId, {
    bool? muted,
    bool? pinned,
    bool? archived,
  }) async {
    await adopt(
      await api.changeSettings(chatId, muted: muted, pinned: pinned, archived: archived),
    );
  }

  /// Asks again when the server says to slow down, three times at most.
  Future<T> _patiently<T>(Future<T> Function() ask) async {
    for (var tries = 0;; tries++) {
      try {
        return await ask();
      } on ApiException catch (err) {
        if (err.code != 'rate_limited' || tries == 3) rethrow;
        final wait = _waitBefore(tries, err.retryAfter);
        if (wait > _longestWait) rethrow;
        await _pause(wait);
        if (_disposed) rethrow;
      }
    }
  }

  static const _longestWait = Duration(seconds: 30);

  /// What the server named, else 2 s, 4 s, 8 s … up to 30 s.
  static Duration _waitBefore(int tries, int? retryAfter) => retryAfter != null
      ? Duration(seconds: max(retryAfter, 1))
      : Duration(seconds: min(2 << min(tries, 5), _longestWait.inSeconds));

  final Set<_Pause> _pauses = {};

  /// Waits, or less when the repository is put away.
  Future<void> _pause(Duration time) async {
    if (_disposed) return;
    final pause = _Pause(time);
    _pauses.add(pause);
    await pause.over;
    _pauses.remove(pause);
  }

  // ------------------------------------------------------------------ the outbox

  /// Writes the message locally first and returns immediately — the bubble
  /// appears whether or not there is a connection. Delivery is the outbox's
  /// problem from here on.
  Future<String?> sendText(String chatId, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    return sendPayload(chatId, {'type': 'text', 'text': trimmed});
  }

  /// Send any message payload — text, an attachment, and eventually a payment.
  ///
  /// Everything goes through here so that the optimistic-render-then-ack path
  /// is written once. Adding a message type must never mean adding a second
  /// send path, which is the whole premise of the open `type` enum in
  /// docs/PROTOCOL.md.
  ///
  /// For an attachment the bytes are already in storage by the time this is
  /// called — the payload carries the key, not the file — so a media message
  /// travels the same size as a text one and retries just as cheaply.
  /// Returns the `client_id` the message was stored under.
  ///
  /// [clientId] can be supplied by the caller so it knows the id *before* the
  /// message exists. The send animation needs that: setting the flag after
  /// awaiting would mean the bubble renders once plainly, then re-renders
  /// animating from zero opacity, which is a visible flash rather than an
  /// entrance.
  Future<String> sendPayload(
    String chatId,
    Map<String, dynamic> payload, {
    String? clientId,
  }) async {
    final message = Message(
      clientId: clientId ?? _uuid.v4(),
      chatId: chatId,
      senderId: selfId,
      payload: payload,
      createdAt: _now(),
      state: MessageState.pending,
    );
    // Nobody is signed in here any more.
    if (_disposed) return message.clientId;

    await store.putOutgoing(message);
    if (_disposed) return message.clientId;
    _typingSaidAt.remove(chatId);
    _fold(chatId, [message]);
    _sendNow();
    return message.clientId;
  }

  /// Sends a file. It is a message from this moment on: it waits on the phone
  /// with its words and what it answers, its file is taken to storage when there
  /// is a connection, and then it goes out like any other.
  Future<String> sendAttachment(
    String chatId,
    PickedMedia picked, {
    String? caption,
    int? replyToSeq,
    String? clientId,
  }) async {
    final id = clientId ?? _uuid.v4();
    final here = await media!.keep(picked, id: id);
    if (_disposed) {
      await media!.letGo(here);
      return id;
    }
    try {
      await sendPayload(
        chatId,
        {
          'type': 'media',
          'kind': MediaService.kindFor(picked.mime),
          'mime': picked.mime,
          'size': picked.size,
          'name': picked.name,
          if (caption != null && caption.isNotEmpty) 'caption': caption,
          if (replyToSeq != null) 'reply_to_seq': replyToSeq,
          Message.hereField: here,
        },
        clientId: id,
      );
    } catch (_) {
      await media!.letGo(here);
      rethrow;
    }
    return id;
  }

  /// The time of something written now. A phone's clock may be behind, and what
  /// was written last is the last there is.
  DateTime _now() {
    final now = DateTime.now();
    var newest = now;
    for (final chat in _chats) {
      final last = chat.lastMessage?.createdAt;
      if (last != null && !last.isBefore(newest)) {
        newest = last.add(const Duration(milliseconds: 1));
      }
    }
    return newest;
  }

  /// Why the server did not take a message, when it said so in this run.
  ApiException? refusalOf(String clientId) => _refusals[clientId];
  final Map<String, ApiException> _refusals = {};

  /// Sends a message that failed once more, under the same id.
  Future<void> retrySend(String chatId, String clientId) async {
    final waiting = await store.setUnsent(clientId, MessageState.pending, chatId: chatId);
    if (waiting == null || _disposed) return;
    _unanswered.remove(clientId);
    _uploadLater.remove(clientId);
    _refusals.remove(clientId);
    _fold(chatId, [waiting]);
    _sendNow();
  }

  /// Takes away a message that never left.
  Future<void> discard(String chatId, String clientId) async {
    if (!await store.discard(chatId, clientId) || _disposed) return;
    final here = _rooms[chatId]?.drop(clientId)?.here;
    _refusals.remove(clientId);
    _listDirty = true;
    _scheduleNotify();
    if (_uploading?.id == clientId) _uploading!.stop();
    if (here != null) await media?.letGo(here);
  }

  /// How many messages never left this phone.
  Future<int> unsentCount() => store.unsentCount();

  /// The chats they were written in.
  Future<List<ChatSummary>> chatsWithUnsent() async => [
        for (final id in await store.chatsWithUnsent())
          ..._chats.where((chat) => chat.id == id),
      ];

  void _sendNow() {
    // Somebody is waiting for this one, so the connection does not.
    if (socket.current == SocketStatus.disconnected) socket.wake();
    unawaited(_pump());
    unawaited(_upload());
  }

  // ------------------------------------------------------- files on their way

  /// The file that is being taken to storage. One at a time: two would only
  /// share the same slow line.
  _Upload? _uploading;

  /// Messages whose file could not be taken now, and how often that was tried.
  /// Each goes again when its time is up, and all of them with the next
  /// connection.
  final Map<String, int> _uploadLater = {};
  final Map<String, int> _uploadTries = {};

  /// Takes the files that wait to storage, the oldest first. Messages without a
  /// file do not wait for them.
  Future<void> _upload() async {
    final media = this.media;
    if (media == null || _uploading != null) return;
    final upload = _uploading = _Upload();
    try {
      while (_connected && !_disposed) {
        final next = (await store.pendingMessages())
            .where((m) => m.here != null && !_uploadLater.containsKey(m.clientId))
            .firstOrNull;
        if (next == null || _disposed) return;
        upload.next(next.clientId);
        await _uploadOne(media, next, upload.stopped);
      }
    } catch (err) {
      _note('the files that wait could not be read', err);
    } finally {
      _uploading = null;
    }
  }

  Future<void> _uploadOne(
    MediaService media,
    Message message,
    Future<void> stopped,
  ) async {
    final Message(:chatId, :clientId, here: here!) = message;
    try {
      final file = await media.waiting(here);
      if (file == null) throw const ApiException('upload_failed', 'the file is gone');
      final payload = await media.upload(
        chatId: chatId,
        media: PickedMedia(
          file: file,
          name: message.mediaName ?? here,
          mime: message.payload['mime'] as String,
          size: message.mediaSize,
        ),
        caption: message.caption,
        givenUp: stopped,
      );
      if (_disposed) return;
      final replyTo = message.replyToSeq;
      final ready = await store.setPayload(chatId, clientId, {
        ...payload,
        if (replyTo != null) 'reply_to_seq': replyTo,
      });
      if (_disposed || ready == null) return;
      await media.arrived(here, key: ready.mediaKey!);
      _uploadTries.remove(clientId);
      _fold(chatId, [ready]);
      unawaited(_pump());
    } catch (err) {
      if (_disposed) return;
      _note('a file was not taken to storage', err);
      final said = err is ApiException ? err : null;
      if (said != null && !_mayPass(said)) return _refused(clientId, said);
      // The ones after it do not wait for it.
      final tries = _uploadTries[clientId] = (_uploadTries[clientId] ?? 0) + 1;
      _uploadLater[clientId] = tries;
      unawaited(_pause(_waitBefore(tries, said?.retryAfter)).then((_) {
        if (_disposed || _uploadLater[clientId] != tries) return;
        _uploadLater.remove(clientId);
        unawaited(_upload());
      }));
    }
  }

  /// Whether the same may go through a little later.
  static bool _mayPass(ApiException err) =>
      const {
        'network',
        'timeout',
        'rate_limited',
        'internal',
        'unauthorized',
        'update_required',
      }.contains(err.code) ||
      err.status >= 500;

  /// The server does not take this message. It stays here with the reason, until
  /// the person who wrote it sends it again or takes it away.
  Future<void> _refused(String clientId, ApiException why) async {
    final failed = await store.setUnsent(clientId, MessageState.failed);
    if (_disposed || failed == null) return;
    _refusals[clientId] = why;
    _fold(failed.chatId, [failed]);
  }

  bool _pumping = false;
  bool _pumpAgain = false;

  /// The chats something is being sent in, and of those the ones to look at
  /// once more when that ends.
  final Set<String> _sending = {};
  final Set<String> _lookAgain = {};

  /// Messages the server gave no answer to on this connection. They go again on
  /// the next one.
  final Set<String> _unanswered = {};

  /// How long one chat may hold up the next.
  static const _turnWithin = Duration(seconds: 3);

  /// Sends everything that waits, oldest first and one chat after another. Same
  /// client_id as the first attempt, so the server recognises a retry and does
  /// not duplicate it.
  Future<void> _pump() async {
    _pumpAgain = true;
    if (_pumping) return;
    _pumping = true;
    try {
      while (_pumpAgain && _connected && !_disposed) {
        _pumpAgain = false;
        final waiting = {for (final message in await _waiting()) message.chatId};
        for (final chatId in waiting) {
          if (!_connected || _disposed) break;
          if (!_sending.add(chatId)) {
            _lookAgain.add(chatId);
            continue;
          }
          final turn = _Pause(_turnWithin);
          _pauses.add(turn);
          unawaited(_sendIn(chatId).catchError((Object err) {
            _note('sending stopped', err);
          }).whenComplete(() {
            _sending.remove(chatId);
            turn.end();
            if (_lookAgain.remove(chatId)) unawaited(_pump());
          }));
          await turn.over;
          _pauses.remove(turn);
        }
      }
    } catch (err) {
      _note('the outbox could not be read', err);
    } finally {
      _pumping = false;
    }
  }

  Future<List<Message>> _waiting() async => [
        for (final message in await store.pendingMessages())
          if (message.here == null && !_unanswered.contains(message.clientId)) message,
      ];

  /// Sends what waits in one chat, each message after the one before it was
  /// answered: that is what keeps the order people wrote in. No message goes
  /// twice in one round.
  Future<void> _sendIn(String chatId) async {
    final gone = <String>{};
    while (_connected && !_disposed) {
      final next = (await _waiting())
          .where((m) => m.chatId == chatId && !gone.contains(m.clientId))
          .firstOrNull;
      if (next == null || !await _deliver(next)) return;
      gone.add(next.clientId);
    }
  }

  /// How often a message goes again at once when the server is in trouble.
  static const _triesInARow = 3;

  /// How long the server has to say that it took a message.
  static const _ackWithin = Duration(seconds: 10);

  /// The messages that are on their way, and where the answer to each goes.
  final Map<String, Completer<_Answer>> _onTheirWay = {};

  void _answer(String clientId, _Answer answer) {
    final waiting = _onTheirWay[clientId];
    if (waiting != null && !waiting.isCompleted) waiting.complete(answer);
  }

  void _answerAll(_Answer answer) => _onTheirWay.keys.toList().forEach((id) {
        _answer(id, answer);
      });

  /// Runs while the server has asked for less.
  _Pause? _quiet;

  /// Sends one message and waits for what becomes of it. False when nothing more
  /// can go out over this connection.
  Future<bool> _deliver(Message message) async {
    final clientId = message.clientId;
    for (var tries = 0; !_disposed; tries++) {
      await _quiet?.over;
      final answered = _onTheirWay[clientId] = Completer<_Answer>();
      final written = socket.send({
        't': 'send',
        'd': {
          'client_id': clientId,
          'chat_id': message.chatId,
          'payload': message.payload,
        },
      });
      if (!written) {
        _onTheirWay.remove(clientId);
        return false;
      }
      final timer = Timer(_ackWithin, () => _answer(clientId, const _Silence()));
      final answer = await answered.future;
      timer.cancel();
      _onTheirWay.remove(clientId);

      switch (answer) {
        case _Settled():
          return true;
        case _Lost():
          return false;
        case _Silence():
          // Either the connection only looks open, which this finds out, or it
          // is this message alone.
          _unanswered.add(clientId);
          socket.wake();
          return true;
        case _SlowDown(:final retryAfter):
          final quiet = _quiet ??= _Pause(_waitBefore(tries, retryAfter));
          _pauses.add(quiet);
          await quiet.over;
          _pauses.remove(quiet);
          if (identical(_quiet, quiet)) _quiet = null;
          // Taken away while it waited.
          if (!(await _waiting()).any((m) => m.clientId == clientId)) return true;
        case _NotNow():
          // The next ones go before it when it takes long.
          if (tries == _triesInARow) {
            _unanswered.add(clientId);
            unawaited(_pause(_longestWait).then((_) {
              if (!_disposed && _unanswered.remove(clientId)) unawaited(_pump());
            }));
            return true;
          }
          await _pause(_waitBefore(tries, null));
          if (!(await _waiting()).any((m) => m.clientId == clientId)) return true;
      }
    }
    return false;
  }

  Future<void> _onSent(Map<String, dynamic> data) async {
    final clientId = data['client_id'] as String;
    final chatId = data['chat_id'] as String;
    final createdAt = data['created_at'];
    final sent = await store.markSent(
      chatId,
      clientId,
      id: data['id'] as String,
      seq: data['seq'] as int,
      createdAt:
          createdAt is int ? DateTime.fromMillisecondsSinceEpoch(createdAt) : null,
      selfId: selfId,
    );
    if (_disposed) return;
    if (sent == null) {
      // Taken away here after it had left. The server has it, so it is a message
      // like any other.
      _syncSoon(chatId);
    } else {
      _fold(chatId, [sent]);
      _watchForGaps();
    }
    _answer(clientId, const _Settled());
  }

  Future<void> _onError(Map<String, dynamic> data) async {
    final ref = data['ref'];
    final retryAfter = (data['retry_after'] as num?)?.ceil();
    final slowDown = data['code'] == 'rate_limited';

    if (ref is String) {
      if (slowDown) {
        _answer(ref, _SlowDown(retryAfter));
        return;
      }
      if (data['code'] == 'internal') {
        _answer(ref, const _NotNow());
        return;
      }
      await _refused(
        ref,
        ApiException('${data['code']}', '${data['message'] ?? ''}'),
      );
      if (_disposed) return;
      _answer(ref, const _Settled());
    } else if (slowDown && _connected) {
      // It does not say of what. A sync is the one that would be missed.
      _askAgainTimer?.cancel();
      for (final chat in _chats) {
        _syncSoon(chat.id, after: _waitBefore(2, retryAfter));
      }
    }
    debugPrint('socket error: ${data['code']}');
  }

  // --------------------------------------------------------------------- reading

  /// How far each chat was read in this run.
  final Map<String, int> _readUpTo = {};

  /// The chat was read up to [upToSeq]: an open conversation says it of its
  /// newest message. Said to the server only when it moves; without a connection
  /// it is said at the next one.
  void markRead(String chatId, int upToSeq) {
    if (upToSeq <= (_readUpTo[chatId] ?? 0)) return;
    _readUpTo[chatId] = upToSeq;
    unawaited(_markRead(chatId, upToSeq));
  }

  Future<void> _markRead(String chatId, int upToSeq) async {
    final moved = await store.setReadCursor(chatId, upToSeq, selfId: selfId);
    if (!moved || _disposed) return;
    _sayRead(chatId, upToSeq);
    _listDirty = true;
    _scheduleNotify();
  }

  void _sayRead(String chatId, int upToSeq) => socket.send({
        't': 'read',
        'd': {'chat_id': chatId, 'up_to_seq': upToSeq},
      });

  // --------------------------------------------------------------------- typing

  static const _typingTick = Duration(milliseconds: 250);

  /// A little over 4 s after the last frame. The other side says it again every
  /// 3 s for as long as somebody types.
  static const _typingTicks = 17;

  /// Who is typing where, and for how many ticks more.
  final Map<(String chatId, String userId), int> _typing = {};
  Timer? _typingTimer;

  void _onTyping(String chatId, String userId) {
    if (userId == selfId) return;
    final isNew = !_typing.containsKey((chatId, userId));
    _typing[(chatId, userId)] = _typingTicks;
    // The repeats are keepalives and must not rebuild the message list.
    if (isNew) _scheduleNotify();
    _typingTimer ??= Timer.periodic(_typingTick, (timer) {
      final before = _typing.length;
      _typing
        ..updateAll((_, left) => left - 1)
        ..removeWhere((_, left) => left <= 0);
      if (_typing.isEmpty) {
        timer.cancel();
        _typingTimer = null;
      }
      if (_typing.length != before) _scheduleNotify();
    });
  }

  /// Their message is here, so they are done writing it.
  void _endTyping(String chatId, String userId) {
    if (_typing.remove((chatId, userId)) != null) _scheduleNotify();
  }

  bool isTyping(String chatId) => _typing.keys.any((key) => key.$1 == chatId);

  /// The ids of those who are typing in a chat.
  List<String> typingIn(String chatId) => [
        for (final key in _typing.keys)
          if (key.$1 == chatId) key.$2,
      ];

  /// Last time we told the server *we* were typing, so keystrokes do not each
  /// become a socket frame.
  final Map<String, DateTime> _typingSaidAt = {};

  /// Throttled hard. This is called from `onChanged`, so without a throttle
  /// every keystroke became a WebSocket frame — a burst of traffic on metered
  /// mobile data, and a rebuild on the recipient for each one.
  void notifyTyping(String chatId) {
    final now = DateTime.now();
    final last = _typingSaidAt[chatId];
    if (last != null && now.difference(last) < const Duration(seconds: 3)) return;
    _typingSaidAt[chatId] = now;
    socket.send({
      't': 'typing',
      'd': {'chat_id': chatId},
    });
  }

  // --------------------------------------------------------- telling the screens

  /// Coalesce rebuilds to at most one per frame.
  ///
  /// `notifyListeners` rebuilds everything under an `AnimatedBuilder`, so
  /// calling it once per socket frame is the difference between a smooth list
  /// and a stuttering one.
  ///
  /// This waits for the next frame rather than a microtask, and the distinction
  /// matters: every WebSocket frame arrives in its own event-loop turn, so
  /// microtask batching would still produce one rebuild per message and achieve
  /// nothing. Deferring to the frame is what actually collapses a burst of
  /// twenty messages into one rebuild.
  bool _notifyScheduled = false;
  bool _listDirty = false;
  bool _disposed = false;

  void _scheduleNotify() {
    if (_disposed || _notifyScheduled) return;
    _notifyScheduled = true;

    SchedulerBinding.instance.addPostFrameCallback((_) async {
      _notifyScheduled = false;
      if (_disposed) return;

      if (_listDirty) {
        _listDirty = false;
        // One query now, rather than one per chat — see LocalStore.loadChats.
        final chats = await store.loadChats();
        // The await gives the widget tree a chance to be torn down underneath
        // us; notifying a disposed ChangeNotifier throws.
        if (_disposed) return;
        _chats = chats;
      }

      notifyListeners();
    });

    // `addPostFrameCallback` only runs if a frame is actually scheduled, and an
    // idle app schedules none. Without this, a message arriving while nothing
    // is animating would never be shown.
    SchedulerBinding.instance.scheduleFrame();
  }

  @override
  void dispose() {
    // Set before cancelling: a frame callback already queued will check this
    // and bail rather than notifying a disposed ChangeNotifier, which throws.
    _disposed = true;
    _frameSub.cancel();
    _stateSub.cancel();
    for (final timer in [_listTimer, _askAgainTimer, _gapTimer, _typingTimer]) {
      timer?.cancel();
    }
    for (final pause in _pauses.toList()) {
      pause.end();
    }
    _uploading?.stop();
    _answerAll(const _Lost());
    _notices.close();
    super.dispose();
  }
}

/// One conversation in memory.
class _Room {
  /// By `seq`, and what has not left yet at the end. Deleted ones are in it.
  List<Message> _all = [];
  List<Message>? _view;

  /// Read from the phone.
  bool loaded = false;

  /// Asked for at the server, and answered.
  bool fetched = false;

  /// A request for the newest page is running, or for an older one.
  bool fetching = false;
  bool asking = false;
  bool hasMore = true;
  HistoryState history = HistoryState.idle;

  /// Goes up with every message of this chat that was written.
  int touched = 0;

  /// After a page that did not come, scrolling does not ask again at once.
  DateTime? restingUntil;
  bool get restingAfterFailure => restingUntil?.isAfter(DateTime.now()) ?? false;
  void restAfterFailure() =>
      restingUntil = DateTime.now().add(const Duration(seconds: 3));

  List<Message> get view => _view ??= List.unmodifiable(_all);

  int? get oldestSeq => _all.isEmpty ? null : _all.first.seq;

  Message? at(int seq) {
    var low = 0;
    var high = _all.length - 1;
    while (low <= high) {
      final middle = (low + high) >> 1;
      final here = _key(_all[middle]);
      if (here == seq) return _all[middle];
      if (here < seq) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return null;
  }

  void replaceAll(List<Message> page) {
    _all = page;
    _view = null;
    loaded = true;
  }

  /// Sort key for a message that has not been acked yet: at the end. Pending
  /// messages were composed after everything the server has acked, and they slot
  /// into place once their seq arrives.
  static const _unsent = 9223372036854775807;
  static int _key(Message message) => message.seq ?? _unsent;

  static int _compare(Message a, Message b) {
    final bySeq = _key(a).compareTo(_key(b));
    return bySeq != 0 ? bySeq : a.createdAt.compareTo(b.createdAt);
  }

  void fold(List<Message> messages, {bool page = false, bool onlyKnown = false}) {
    touched += 1;
    if (!loaded) return;
    final oldest = page ? null : oldestSeq;
    bool mayAdd(Message m) =>
        !onlyKnown && (oldest == null || m.seq == null || m.seq! > oldest);

    var moved = false;
    if (messages.length == 1) {
      moved = _put(messages.first, _all.lastIndexWhere(
        (m) => m.clientId == messages.first.clientId,
      ), mayAdd(messages.first));
    } else {
      final indexOf = {for (var i = 0; i < _all.length; i++) _all[i].clientId: i};
      for (final message in messages) {
        final added = _all.length;
        if (_put(message, indexOf[message.clientId] ?? -1, mayAdd(message))) moved = true;
        if (_all.length > added) indexOf[message.clientId] = added;
      }
    }
    if (moved) _sort();
    _view = null;
  }

  /// Puts a message in the place of its older copy, or at the end. True when the
  /// order may have changed.
  bool _put(Message message, int at, bool mayAdd) {
    if (at == -1) {
      if (!mayAdd) return false;
      final inOrder = _all.isEmpty || _compare(_all.last, message) <= 0;
      _all.add(message);
      return !inOrder;
    }
    final held = _all[at];
    if (!Message.replaces(held, message)) return false;
    // What left does not go back to waiting.
    if (held.seq != null && message.seq == null) return false;
    _all[at] = message;
    return held.seq != message.seq;
  }

  /// The list is nearly in order, and one that already is costs one pass.
  void _sort() {
    // Not `List.sort`, which may swap two unsent messages of the same instant.
    for (var i = 1; i < _all.length; i++) {
      final message = _all[i];
      if (_compare(_all[i - 1], message) <= 0) continue;
      var low = 0;
      var high = i - 1;
      while (low < high) {
        final middle = (low + high) >> 1;
        if (_compare(_all[middle], message) <= 0) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      _all
        ..removeAt(i)
        ..insert(low, message);
    }
  }

  /// Takes out a message that never left, and gives it.
  Message? drop(String clientId) {
    touched += 1;
    final at = _all.lastIndexWhere((m) => m.clientId == clientId && m.seq == null);
    if (at == -1) return null;
    _view = null;
    return _all.removeAt(at);
  }

  /// Lets go of what was read far up, once nobody is looking.
  void shorten(int size) {
    if (!loaded || _all.length <= size * 2) return;
    _all = _all.sublist(_all.length - size);
    _view = null;
    hasMore = true;
  }
}

/// What became of a message that was sent.
sealed class _Answer {
  const _Answer();
}

/// Taken, or refused: either way it is out of the outbox.
class _Settled extends _Answer {
  const _Settled();
}

/// The connection ended first.
class _Lost extends _Answer {
  const _Lost();
}

/// Nothing came back in time.
class _Silence extends _Answer {
  const _Silence();
}

class _SlowDown extends _Answer {
  const _SlowDown(this.retryAfter);
  final int? retryAfter;
}

/// Something is wrong with the server for the moment, not with the message.
class _NotNow extends _Answer {
  const _NotNow();
}

/// The files on their way to storage, one after another. [stop] ends the one
/// that is under way.
class _Upload {
  String? id;
  Completer<void> _stopped = Completer();
  Future<void> get stopped => _stopped.future;

  void next(String clientId) {
    id = clientId;
    if (_stopped.isCompleted) _stopped = Completer();
  }

  void stop() {
    if (!_stopped.isCompleted) _stopped.complete();
  }
}

/// A wait that can be cut short.
class _Pause {
  _Pause(Duration time) {
    _timer = Timer(time, end);
  }

  late final Timer _timer;
  final _done = Completer<void>();
  Future<void> get over => _done.future;

  void end() {
    _timer.cancel();
    if (!_done.isCompleted) _done.complete();
  }
}
