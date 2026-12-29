import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:uuid/uuid.dart';

import 'account_book.dart';
import 'account_models.dart';
import 'api_client.dart';
import 'local_store.dart';
import 'media_service.dart';
import 'models.dart';
import 'network.dart';
import 'over.dart';
import 'people_book.dart';
import 'photo_store.dart';
import 'search_words.dart';
import 'settings.dart' show LoadSort;
import 'socket_client.dart';
import 'still.dart';

export 'models.dart' show Draft, Recording;

/// Whether the history of a chat has come from the server in this run.
enum HistoryState { idle, loading, failed, ready }

/// What a search found on this phone.
@immutable
class Found {
  const Found({this.chats = const [], this.people = const [], this.messages = const []});

  final List<ChatSummary> chats;
  final List<PublicUser> people;

  /// Newest first, 50 at most.
  final List<Message> messages;

  bool get isEmpty => chats.isEmpty && people.isEmpty && messages.isEmpty;
}

/// What the line over the chats says: nothing, that the phone has no internet,
/// or that there is one and our server does not answer.
enum LineState { fine, noInternet, noServer }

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
class ChatRepository extends ChangeNotifier with QuietOnceOver, SaysWhenStill {
  /// [known] is the list when it was read from the phone already.
  /// [onMyself] hears of this person's own name and photo as the server has them,
  /// and [onEmail] of the address they sign in with.
  /// [media] takes attachments to storage, [photos] keeps the pictures of
  /// people, and [network] says what the phone is connected with. [arrival] is
  /// how this person came to Sakina, when it was on this phone.
  ChatRepository({
    required this.api,
    required this.store,
    required this.socket,
    required this.selfId,
    List<ChatSummary> known = const [],
    this.onMyself,
    this.onEmail,
    this.media,
    this.photos,
    this.network,
    this.arrival,
    Random? chance,
  })  : _chats = known,
        _loading = known.isEmpty,
        _chance = chance ?? Random() {
    for (final chat in known) {
      for (final person in chat.members) {
        _people[person.id] = person;
      }
    }
    _frameSub = socket.frames.listen(_onFrame);
    _stateSub = socket.connectionState.listen(_onConnectionState);
    network?.addListener(_onNetwork);
  }

  final ApiClient api;
  final LocalStore store;
  final SocketClient socket;
  final String selfId;
  final void Function(PublicUser me)? onMyself;
  final void Function(String email)? onEmail;
  final MediaService? media;
  final PhotoStore? photos;
  final PhoneNetwork? network;
  final Arrival? arrival;
  final Random _chance;

  /// The people of this account's chats and groups, and what was asked about
  /// them.
  late final PeopleBook people = PeopleBook(this);

  /// This person's own account.
  late final AccountBook account = AccountBook(this);

  static const _uuid = Uuid();

  late final StreamSubscription<Map<String, dynamic>> _frameSub;
  late final StreamSubscription<SocketStatus> _stateSub;

  // ------------------------------------------------- a chat ahead of the server

  static bool _isAhead(String chatId) => chatId.startsWith(LocalStore.ahead);

  /// The chats that were made here first, and which each of them has become.
  final Map<String, String> _became = {};

  /// The id of a chat as the server knows it, for a page that was opened before
  /// there was one.
  String idNow(String chatId) => _became[chatId] ?? chatId;

  /// A chat with somebody there is none with yet, on this phone alone: what is
  /// written in it waits here, and the server is asked for the chat as soon as
  /// it can be. Null for somebody this phone does not know.
  Future<ChatSummary?> chatAhead(String personId) async {
    final person = _people[personId];
    if (person == null) return null;
    final self = _people[selfId];
    final chat = ChatSummary(
      id: '${LocalStore.ahead}$personId',
      kind: 'direct',
      lastSeq: 0,
      readUpToSeq: 0,
      members: [if (self != null) self, person],
      memberCount: 2,
    );
    await store.putAhead(chat);
    final chats = await store.loadChats();
    if (_disposed) return chat;
    _chats = chats;
    _scheduleNotify();
    return chat;
  }

  bool _makingChats = false;

  /// Asks the server for the chats that something waits in. An answer that says
  /// no is why those messages did not go.
  Future<void> _makeChats() async {
    if (_makingChats || !_connected || _disposed) return;
    _makingChats = true;
    var again = false;
    try {
      final waiting = {
        for (final message in await store.pendingMessages())
          if (_isAhead(message.chatId)) message.chatId,
      };
      for (final from in waiting) {
        final personId = from.substring(LocalStore.ahead.length);
        try {
          final known = people.chatWithKnown(personId);
          final ChatSummary chat;
          if (known == null || _isAhead(known.id)) {
            chat = await _patiently(() => api.createDirectChat(personId));
            await adopt(chat);
          } else {
            chat = known;
          }
          if (_disposed) return;
          await _becomes(from, chat.id);
        } on ApiException catch (err) {
          _note('a chat was not made', err);
          if (_disposed) return;
          if (_mayPass(err)) {
            again = true;
            continue;
          }
          for (final message in await store.pendingMessages()) {
            if (message.chatId == from) await _refused(message.clientId, err);
          }
        }
      }
    } catch (err) {
      _note('the chats that wait could not be read', err);
    } finally {
      _makingChats = false;
    }
    if (again) {
      unawaited(_pause(_longestWait).then((_) => _makeChats()));
    }
  }

  Future<void> _becomes(String from, String to) async {
    await _writeDrafts();
    await store.becomes(from, to);
    if (_disposed) return;
    _became[from] = to;
    final draft = _drafts.remove(from);
    if (draft != null) _drafts.putIfAbsent(to, () => draft);
    final opened = _opened.indexOf(from);
    if (opened >= 0) {
      _opened.remove(to);
      _opened[_opened.indexOf(from)] = to;
    }
    _rooms.remove(from);
    final room = _room(to);
    await _load(to, room);
    if (_disposed) return;
    final chats = await store.loadChats();
    if (_disposed) return;
    _chats = chats;
    if (_activeChatId == from) {
      _activeChatId = to;
      if (!room.fetched) {
        room.history = HistoryState.loading;
        unawaited(_fetchNewest(to));
      }
    }
    if (_recordings.isNotEmpty) await keepRecordings(_recordings);
    if (_disposed) return;
    notifyListeners();
    unawaited(_pump());
    unawaited(_upload());
  }

  /// What did not get out of the chats that are gone: whoever wrote it is told,
  /// and can still take the words.
  Future<void> _sayUnsent(Map<String, List<String>> left) async {
    for (final MapEntry(key: chatId, value: words) in left.entries) {
      final chat = _chats.where((chat) => chat.id == chatId).firstOrNull;
      if (chat == null || _notices.isClosed) continue;
      final room = _rooms[chatId];
      if (room != null) {
        for (final message in await store.loadUnsent(chatId)) {
          final failed = await store.setUnsent(message.clientId, MessageState.failed);
          if (failed != null) _fold(chatId, [failed]);
        }
      }
      _notices.add({
        't': 'unsent_left',
        'd': {
          'name': chat.isDirect
              ? nameOf(chat.members.where((one) => one.id != selfId).firstOrNull?.id ?? '')
              : chat.title,
          'words': words.where((one) => one.trim().isNotEmpty).join('\n\n'),
        },
      });
    }
  }

  // ------------------------------------------------------------ the connection

  SocketStatus _connection = SocketStatus.disconnected;
  SocketStatus get connection => _connection;

  /// The server no longer speaks this version's language: the app has to be
  /// updated, and does not try again by itself.
  bool get mustUpdate => _connection == SocketStatus.mustUpdate;

  bool get _connected => socket.current == SocketStatus.connected;

  void _onConnectionState(SocketStatus state) {
    final before = _connection;
    _connection = state;
    if (state == SocketStatus.disconnected || state == SocketStatus.mustUpdate) {
      _answerAll(const _Lost());
      if (_loading) {
        _loading = false;
        _firstLoadFailed = true;
      }
      if (before == SocketStatus.connected) _keepUpdatedAt();
    }
    switch (state) {
      case SocketStatus.connecting:
        _tryIsNew = true;
      case SocketStatus.disconnected when before == SocketStatus.connecting:
        _tryFailed();
      case SocketStatus.connected:
        _trouble = LineState.fine;
        _unproven = false;
      default:
    }
    if (!_disposed) notifyListeners();
  }

  /// What the last try to connect said is wrong.
  LineState _trouble = LineState.fine;

  /// The phone has said that there is no network, and nothing was heard over
  /// the open connection since.
  bool _unproven = false;

  late NetworkKind _networkBefore = network?.kind ?? NetworkKind.unknown;

  /// The try that runs was begun over the network the phone is on now.
  bool _tryIsNew = true;
  Timer? _backTimer;

  /// What the line over the chats says. That the phone has no internet, until a
  /// try over its network has failed too; from then on that our server does not
  /// answer.
  LineState get line {
    if (mustUpdate) return LineState.fine;
    if (network?.kind == NetworkKind.none) return LineState.noInternet;
    if (_connected && !_unproven) return LineState.fine;
    return _trouble;
  }

  void _tryFailed() => _trouble = switch (network?.kind) {
        NetworkKind.wifi || NetworkKind.mobile when _tryIsNew => LineState.noServer,
        NetworkKind.wifi || NetworkKind.mobile => _trouble,
        _ => LineState.noInternet,
      };

  /// The phone's network went, came back, or is another one. When there is one,
  /// it is tried once, about a second later: a network that is just there often
  /// carries nothing yet, and the phones of a whole street should not all knock
  /// in the same moment.
  void _onNetwork() {
    if (_disposed) return;
    final before = _networkBefore;
    final now = _networkBefore = network!.kind;
    _backTimer?.cancel();
    if (now == NetworkKind.none) {
      _unproven = true;
      _trouble = LineState.noInternet;
    } else if (now != NetworkKind.unknown && before != NetworkKind.unknown) {
      _tryIsNew = false;
      final wait = Duration(milliseconds: 1000 + _chance.nextInt(1000));
      _backTimer = Timer(wait, () {
        if (_disposed) return;
        // What was begun over the old network ends in nothing, and says so only
        // much later.
        if (socket.current == SocketStatus.connecting && !_tryIsNew) {
          socket.reopen();
          _tryIsNew = true;
        } else {
          socket.wake();
        }
      });
    }
    notifyListeners();
  }

  DateTime? _heardAt;
  DateTime? _updatedAt;

  /// When this phone last had everything the server has, or null when never.
  DateTime? get updatedAt => _connected ? _heardAt ?? _updatedAt : _updatedAt;

  void _keepUpdatedAt() {
    final at = _heardAt;
    if (at == null) return;
    _updatedAt = at;
    unawaited(_quietly('the time of the last news', () => store.setUpdatedAt(at)));
  }

  /// Writes down what is only in memory, before the phone may close the app.
  Future<void> putDown() async {
    if (_connected) _keepUpdatedAt();
    await _writeDrafts();
  }

  /// For what nobody waits for: a failure goes to the log.
  Future<void> _quietly(String what, Future<void> Function() work) async {
    try {
      await work();
    } catch (err) {
      _note('$what was not kept', err);
    }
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
      for (final MapEntry(key: chatId, value: draft) in (await store.loadDrafts()).entries) {
        _drafts.putIfAbsent(chatId, () => draft);
      }
      _heard.addAll(await store.loadHeard());
      await _readRefusals();
      for (final chatId in await store.loadOpened()) {
        if (!_opened.contains(chatId)) _opened.add(chatId);
      }
      _updatedAt ??= await store.updatedAt();
      await people.read();
      await account.read();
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
    if (!_disposed) await _foldOld();
  }

  Future<void>? _folding;

  /// The messages of an earlier version are made ready for the search.
  Future<void> _foldOld() => _folding ??= store.foldOld().catchError((Object err) {
        _note('old messages were not made ready for the search', err);
        _folding = null;
      });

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
      final room = _rooms[chat.id];
      if (room != null && (room.oldestSeq ?? chat.historyAfterSeq + 1) <= chat.historyAfterSeq) {
        await _startAnew(chat.id, room);
        if (_disposed) return;
      }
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
    final before = _people[person.id]?.avatarKey;
    _people[person.id] = person;
    await store.putPerson(person);
    if (before != null && before != person.avatarKey) unawaited(photos?.forget(before));
    _listDirty = true;
    _scheduleNotify();
    // The frame has no `about` in it: for our own id it only says that
    // something changed.
    if (person.id == selfId) unawaited(_readMyself());
  }

  Future<void> _readMyself() async {
    try {
      await account.loadMe();
    } catch (err) {
      _note('own profile not read', err);
    }
  }

  /// This person's own account, as the server just gave it.
  Future<void> takeMyself(Me me) async {
    if (await _learn([me.user])) _scheduleNotify();
    if (_disposed) return;
    onMyself?.call(me.user);
    for (final identity in me.identities ?? const <IdentityEntry>[]) {
      if (identity.kind == 'email') {
        onEmail?.call(identity.value);
        break;
      }
    }
  }

  /// This person blocked the other one of a direct chat, or did so no longer.
  Future<void> setBlocked(String chatId, {required bool blocked}) async {
    await store.setBlocked(chatId, blocked: blocked);
    _listDirty = true;
    _scheduleNotify();
  }

  /// This person left a chat, or it is gone.
  Future<void> letGoOf(String chatId) async {
    await store.removeChat(chatId);
    if (_disposed) return;
    _chats = [..._chats.where((chat) => chat.id != chatId)];
    _forget(chatId);
    if (_recordings.isNotEmpty) await keepRecordings(_recordings);
    _listDirty = true;
    _scheduleNotify();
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

  /// Called when a chat screen opens, and to go to one message of a chat that is
  /// open: [at] its number.
  ///
  /// Local first, network second, and the order is the whole design: the
  /// cached conversation paints on the first frame with the radio off, and the
  /// server's copy merges in behind it. A messenger that shows a spinner where
  /// the conversation was is a messenger that feels broken on a bad connection,
  /// which in this market is most connections.
  ///
  /// A message far up opens a window: the messages round it, from which
  /// [loadOlderMessages] and [loadNewerMessages] go on. What arrives meanwhile
  /// is kept and counted and does not come into it.
  Future<void> openChat(String chatId, {int? at}) async {
    chatId = idNow(chatId);
    _activeChatId = chatId;
    _remember(chatId);
    final room = _room(chatId);
    if (at != null) return _openAt(chatId, room, at);
    if (room.isWindow) return goToNewest(chatId);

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

  /// Whether what the phone has of this chat is in memory, round the message
  /// [at] when there is one.
  bool isWarm(String chatId, {int? at}) {
    final room = _rooms[chatId];
    if (room == null || !room.loaded) return false;
    return at == null ? !room.isWindow : room.at(at) != null;
  }

  /// Brings what the phone has of this chat into memory, so that a page that
  /// comes over the screen has it from its first frame. Nothing is asked of the
  /// server, and nothing is told.
  Future<void> warm(String chatId, {int? at}) async {
    if (isWarm(chatId, at: at) || _activeChatId == chatId) return;
    final room = _room(chatId);
    try {
      if (at == null) return await _read(chatId, room);
      final page = await store.loadAround(chatId, at, each: _windowSide);
      if (page.isEmpty || _disposed || _activeChatId == chatId) return;
      _open(chatId, room, page);
      await _endWindow(chatId, room);
    } catch (err) {
      _note('a chat was not read beforehand', err);
    }
  }

  Future<void> retryHistory(String chatId) async {
    final room = _room(chatId);
    final wanted = room.wanted;
    if (wanted != null) return _openAt(chatId, room, wanted);
    if (room.fetched || room.fetching) return;
    room.history = HistoryState.loading;
    _scheduleNotify();
    await _fetchNewest(chatId);
  }

  void closeChat(String chatId) {
    chatId = idNow(chatId);
    if (_activeChatId == chatId) _activeChatId = null;
    final room = _rooms[chatId];
    room?.wanted = null;
    if (room != null && room.isWindow) {
      // The next one opens with the newest.
      room.empty();
    } else {
      room?.shorten(LocalStore.pageSize);
    }
    unawaited(_writeDrafts());
  }

  /// How much a window has on either side of its message.
  static const _windowSide = 50;

  Future<void> _openAt(String chatId, _Room room, int at) async {
    room.wanted = null;
    if (room.at(at) != null) {
      // On the page already. The newest still has to come once, except into a
      // window.
      if (!room.fetched && !room.isWindow) await _fetchNewest(chatId);
      return;
    }

    room
      ..history = HistoryState.loading
      ..fetching = true;
    _scheduleNotify();
    var page = const <Message>[];
    Object? failed;
    try {
      page = await store.loadAround(chatId, at, each: _windowSide);
      if (page.isEmpty) {
        final answer = await api.history(
          chatId,
          beforeSeq: at + _windowSide ~/ 2 + 1,
          limit: _windowSide * 2,
        );
        if (_disposed) return;
        await store.receive(answer.messages, selfId: selfId);
        page = await store.loadAround(chatId, at, each: _windowSide);
      }
    } catch (err) {
      failed = err;
      _note('the messages round one were not fetched', err);
    } finally {
      room.fetching = false;
    }
    if (_disposed || !identical(_rooms[chatId], room)) return;

    if (page.isEmpty) {
      // Not to be had now, or not there at all: the newest is shown.
      if (!room.loaded || room.isWindow) {
        room.isWindow = false;
        await _load(chatId, room);
        if (_disposed) return;
      }
      if (failed != null) {
        room
          ..wanted = at
          ..history = HistoryState.failed;
        _scheduleNotify();
        return;
      }
      if (!room.fetched) return _fetchNewest(chatId);
      room.history = HistoryState.ready;
      _scheduleNotify();
      return;
    }

    _open(chatId, room, page);
    await _endWindow(chatId, room);
    _scheduleNotify();
  }

  void _open(String chatId, _Room room, List<Message> page) => room
    ..replaceAll(page)
    ..isWindow = true
    ..hasMore = page.first.seq! > _firstSeq(chatId)
    ..history = HistoryState.ready;

  /// Whether there are newer messages than those in memory: the chat was opened
  /// at an old one, and [goToNewest] or reading on leads out of there.
  bool hasNewerMessages(String chatId) => _rooms[chatId]?.isWindow ?? false;

  /// The page after the newest message in memory, from the phone when it is
  /// here and from the server when it is not. Safe to call on every scroll
  /// frame, like [loadOlderMessages].
  Future<void> loadNewerMessages(String chatId) async {
    final room = _rooms[chatId];
    if (room == null || !room.isWindow || room.fetching || room.askingNewer) return;
    if (room.newerRestsUntil?.isAfter(DateTime.now()) ?? false) return;
    final newest = room.newestSeq;
    if (newest == null) return goToNewest(chatId);

    room.askingNewer = true;
    _scheduleNotify();
    try {
      final here = await store.loadNewer(chatId, after: newest);
      if (_disposed) return;
      if (here.isNotEmpty) {
        if (room.isWindow && room.newestSeq == newest) _fold(chatId, here, page: true);
      } else {
        final page = await api.history(chatId, afterSeq: newest);
        if (_disposed) return;
        final standing = await store.receive(page.messages, selfId: selfId);
        if (_disposed || !room.isWindow || room.newestSeq != newest) return;
        _fold(chatId, standing, page: true);
        // The server has nothing after them, so there is nothing.
        if (!page.hasMore) await _endWindow(chatId, room, surely: true);
      }
      await _endWindow(chatId, room);
    } catch (err) {
      _note('newer messages not fetched', err);
      room.newerRestsUntil = DateTime.now().add(const Duration(seconds: 3));
    } finally {
      room.askingNewer = false;
      _scheduleNotify();
    }
  }

  /// A window that has reached the newest message is a conversation like any
  /// other.
  Future<void> _endWindow(String chatId, _Room room, {bool surely = false}) async {
    var waiting = const <Message>[];
    int turn;
    do {
      if (_disposed || !room.isWindow) return;
      turn = room.touched;
      if (!surely && (room.newestSeq ?? 0) < await store.lastSeq(chatId)) return;
      waiting = await store.loadUnsent(chatId);
      // Something came meanwhile that a window does not take.
      surely = false;
    } while (turn != room.touched);
    if (_disposed || !room.isWindow) return;
    room.isWindow = false;
    _fold(chatId, waiting);
    if (!room.fetched && _activeChatId == chatId) unawaited(_fetchNewest(chatId));
  }

  /// The first message of a chat that this person may see.
  int _firstSeq(String chatId) {
    for (final chat in _chats) {
      if (chat.id == chatId) return chat.historyAfterSeq + 1;
    }
    return 1;
  }

  /// The messages in memory are from before the chat starts for this person: they
  /// leave the screen, and it is read again from the server.
  Future<void> _startAnew(String chatId, _Room room) async {
    room
      ..wanted = null
      ..isWindow = false
      ..hasMore = true
      ..fetched = false;
    await _load(chatId, room);
    if (!_disposed && _activeChatId == chatId) unawaited(_fetchNewest(chatId));
  }

  /// Leaves the old messages for the newest ones.
  Future<void> goToNewest(String chatId) async {
    final room = _room(chatId);
    room.wanted = null;
    if (!room.isWindow) return;
    room.isWindow = false;
    if (!room.fetched) room.history = HistoryState.loading;
    await _load(chatId, room);
    if (_disposed) return;
    room.hasMore = true;
    if (!room.fetched) await _fetchNewest(chatId);
  }

  // ------------------------------------------------------- opened on this phone

  final List<String> _opened = [];

  /// The chats somebody opened on this phone, the last one first.
  List<String> get recentlyOpened => [
        for (final id in _opened)
          if (_chats.any((chat) => chat.id == id)) id,
      ];

  void _remember(String chatId) {
    if (_opened.firstOrNull != chatId) {
      _opened
        ..remove(chatId)
        ..insert(0, chatId);
      _scheduleNotify();
    }
    unawaited(_quietly('an opened chat', () => store.putOpened(chatId, DateTime.now())));
  }

  Future<void> _load(String chatId, _Room room) async {
    await _read(chatId, room);
    if (!_disposed) notifyListeners();
  }

  Future<void> _read(String chatId, _Room room) async {
    // Read again when something was written while the page was being read.
    int turn;
    List<Message> page;
    do {
      turn = room.touched;
      page = await store.loadMessages(chatId);
      if (_disposed) return;
    } while (turn != room.touched);
    room.replaceAll(page);
  }

  Future<void> _fetchNewest(String chatId) async {
    final room = _room(chatId);
    if (room.fetching) return;
    if (_isAhead(chatId)) {
      // The server has nothing of it.
      room
        ..fetched = true
        ..hasMore = false
        ..history = HistoryState.ready;
      _scheduleNotify();
      return;
    }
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
    if (room != null && room.isWindow) {
      // Kept, and not brought into the old messages somebody is reading.
      _fold(chatId, standing, onlyKnown: true);
      return;
    }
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
    if (oldest <= _firstSeq(chatId)) {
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
    if (_connected) {
      _heardAt = DateTime.now();
      if (_unproven && network?.kind != NetworkKind.none) {
        _unproven = false;
        _trouble = LineState.fine;
        _scheduleNotify();
      }
    }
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
        final chat = ChatSummary.fromJson(_map(frame['d']));
        await _takeSummaries([chat]);
        people.roomChanged(chat);
        _watchForGaps();

      // Removed, or you left from another device, or the room was taken down.
      case 'chat_removed':
        final chatId = _map(frame['d'])['chat_id'] as String;
        await _writeDrafts();
        await _sayUnsent(await store.unsentWords(only: chatId));
        await letGoOf(chatId);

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
    final present = {for (final chat in chats) chat.id};
    await _writeDrafts();
    await _sayUnsent(await store.unsentWords(present: present));
    final readFurther = await store.takeList(chats, selfId: selfId);
    for (final chatId in await store.emptyAhead()) {
      if (chatId != _activeChatId) await store.removeChat(chatId);
    }
    if (_disposed) return;
    _rooms.keys
        .where((id) => !present.contains(id) && !_isAhead(id))
        .toList()
        .forEach(_forget);
    _gapAsked.clear();
    await _afterSummaries(chats, readFurther);
    if (_disposed) return;
    _listIsKnown();
    if (_recordings.isNotEmpty) await keepRecordings(_recordings);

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
    unawaited(_makeChats());
    unawaited(_pump());
    unawaited(_upload());

    // The page that did not come before.
    final active = _activeChatId;
    final room = _rooms[active];
    if (active != null && room != null) {
      room.restingUntil = null;
      if (room.history == HistoryState.failed) {
        // The newest, not the old message that did not come: by now somebody is
        // reading here.
        room.wanted = null;
        unawaited(retryHistory(active));
      }
    }
  }

  void _forget(String chatId) {
    _rooms.remove(chatId);
    _drafts.remove(chatId);
    _unwritten.remove(chatId);
    _opened.remove(chatId);
    _heard.removeWhere((voice) => voice.$1 == chatId);
    people.forgetRoom(chatId);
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

  /// True when the list came.
  Future<bool> _fetchList() async {
    try {
      final chats = await api.listChats();
      if (_disposed) return true;
      await _takeSummaries(chats);
      _listIsKnown();
      _scheduleNotify();
      return true;
    } on ApiException catch (err) {
      _note('the list was not fetched', err);
      return false;
    }
  }

  Timer? _listTimer;

  /// A message came for a chat this phone does not know. Its `chat` frame is
  /// usually right behind it. Until the list came it is asked for again, less and
  /// less often: the messages are here, and nobody could find them. The next
  /// connection brings the list by itself.
  void _fetchListSoon({int tries = 0}) {
    if (_disposed || (_listTimer?.isActive ?? false)) return;
    final after = tries == 0 ? const Duration(seconds: 1) : _waitBefore(tries - 1, null);
    _listTimer = Timer(after, () async {
      if (await _fetchList() || !_connected) return;
      _fetchListSoon(tries: tries + 1);
    });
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

  /// New words for a message that has not left yet. One that was refused goes
  /// again with them; one that left meanwhile is changed like any other. Throws
  /// [ApiException].
  Future<void> rewrite(String chatId, String clientId, String text) async {
    chatId = idNow(chatId);
    final waiting = await store.unsent(chatId, clientId);
    if (waiting == null || _disposed) {
      final sent = messagesFor(chatId).where((m) => m.clientId == clientId).firstOrNull?.seq;
      if (sent == null) throw const ApiException('not_found', 'the message is gone');
      return editText(chatId, sent, text);
    }
    final next = await store.setPayload(chatId, clientId, {
      ...waiting.payload,
      waiting.isMedia ? 'caption' : 'text': text,
    });
    if (next == null || _disposed) return;
    _fold(chatId, [next]);
    if (next.state == MessageState.failed) await retrySend(chatId, clientId);
  }

  /// The words each message went out with. Those that were changed while it was
  /// on its way go after it.
  final Map<String, String?> _wentWith = {};

  static String? _wordsIn(Message message) =>
      message.isMedia ? message.caption : message.payload['text'] as String?;

  Future<void> _changedOnTheWay(Message sent) async {
    if (!_wentWith.containsKey(sent.clientId)) return;
    final went = _wentWith.remove(sent.clientId);
    final now = _wordsIn(sent);
    if (now == went || sent.seq == null) return;
    try {
      await editText(sent.chatId, sent.seq!, now ?? '');
    } catch (err) {
      _note('words changed on the way were not taken', err);
      _syncSoon(sent.chatId);
    }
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
    chatId = idNow(chatId);
    if (_isAhead(chatId)) throw const ApiException('network', 'no such chat yet');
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

  // -------------------------------------------------------------------- drafts

  final Map<String, Draft> _drafts = {};

  /// Drafts that are not written down yet.
  final Set<String> _unwritten = {};
  Timer? _draftTimer;

  /// What somebody typed in a chat and did not send, or null. With it the
  /// recording that waits there.
  Draft? draftOf(String chatId) {
    final id = idNow(chatId);
    final typed = _drafts[id];
    final said = _recordings.where((one) => idNow(one.chatId) == id).lastOrNull;
    if (said == null) return typed;
    return Draft(
      text: typed?.text ?? '',
      replyToSeq: typed?.replyToSeq,
      at: typed != null && typed.at.isAfter(said.at) ? typed.at : said.at,
      voiceMs: said.durationMs,
    );
  }

  List<Recording> _recordings = const [];

  /// The recordings the app was closed with, of the chats that are still there.
  Future<List<Recording>> recordingsLeft() async {
    try {
      final left = await store.recordings();
      if (left.isEmpty) return left;
      final chats = {for (final chat in await store.loadChats()) chat.id};
      // After a sign-in that ended there is no list yet, and they stay.
      if (chats.isEmpty) return left;
      return [
        for (final one in left)
          if (chats.contains(one.chatId)) one,
      ];
    } catch (err) {
      _note('the recordings could not be read from the phone', err);
      return const [];
    }
  }

  /// What waits in the chats to be listened to and sent, the newest last. The
  /// sound itself is kept by whoever says this. With a chat goes what waited in
  /// it.
  Future<void> keepRecordings(List<Recording> now) async {
    if (_disposed) return;
    final chats = {for (final chat in _chats) chat.id};
    _recordings = [
      for (final one in now)
        if (_loading || chats.contains(idNow(one.chatId))) one.into(idNow(one.chatId)),
    ];
    _scheduleNotify();
    final written = _recordings;
    await _quietly('a recording', () => store.putRecordings(written));
  }

  /// Keeps what stands in the field, with the message it answers; '' takes it
  /// away. Called at every letter: it is known at once, and written down and
  /// told twice a second at most.
  Future<void> saveDraft(String chatId, String text, {int? replyToSeq}) async {
    if (_disposed) return;
    chatId = idNow(chatId);
    final held = _drafts[chatId];
    if (text.trim().isEmpty) {
      if (held == null) return;
      _drafts.remove(chatId);
    } else {
      if (held != null && held.text == text && held.replyToSeq == replyToSeq) return;
      _drafts[chatId] = Draft(text: text, replyToSeq: replyToSeq, at: DateTime.now());
    }
    _unwritten.add(chatId);
    _draftTimer ??= Timer(const Duration(milliseconds: 500), () => unawaited(_writeDrafts()));
  }

  Future<void> _writeDrafts() async {
    _draftTimer?.cancel();
    _draftTimer = null;
    if (_unwritten.isEmpty) return;
    final chats = {..._unwritten};
    _unwritten.clear();
    for (final chatId in chats) {
      await _quietly('a draft', () => store.putDraft(chatId, _drafts[chatId]));
    }
    if (!_disposed) _scheduleNotify();
  }

  /// What was typed has been sent.
  Future<void> _draftSent(String chatId) async {
    chatId = idNow(chatId);
    if (!_drafts.containsKey(chatId)) return;
    _drafts.remove(chatId);
    _unwritten.add(chatId);
    await _writeDrafts();
  }

  // ------------------------------------------------------------------ the outbox

  /// Writes the message locally first and returns immediately — the bubble
  /// appears whether or not there is a connection. Delivery is the outbox's
  /// problem from here on.
  Future<String?> sendText(String chatId, String text, {int? replyToSeq}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    final id = await sendPayload(chatId, {
      'type': 'text',
      'text': trimmed,
      if (replyToSeq != null) 'reply_to_seq': replyToSeq,
    });
    if (!_disposed) await _draftSent(chatId);
    return id;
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
    chatId = idNow(chatId);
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

    // Whoever writes wants to see it, and it stands with the newest.
    if (hasNewerMessages(chatId)) await goToNewest(chatId);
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
    final kind = MediaService.kindFor(picked.mime);
    final seen = kind != 'file';
    await _sendFile(chatId, id, picked, {
      'type': 'media',
      'kind': kind,
      'mime': picked.mime,
      'size': picked.size,
      'name': picked.name,
      // So that its place on the other phone has its shape before it came.
      if (seen && picked.width != null && picked.height != null) ...{
        'width': picked.width,
        'height': picked.height,
      },
      if (kind == 'video' && picked.durationMs != null) 'duration_ms': picked.durationMs,
      if (caption != null && caption.isNotEmpty) 'caption': caption,
      if (replyToSeq != null) 'reply_to_seq': replyToSeq,
    });
    await _replySent(chatId, replyToSeq);
    return id;
  }

  /// As many numbers as a voice message has for its loudness.
  static const _waveform = 64;

  /// Sends a recording, the way of [sendAttachment]. [loudness] is how loud it
  /// was from its start to its end, 0 to 31, as many as there are.
  Future<String> sendVoice(
    String chatId, {
    required File file,
    required int durationMs,
    required List<int> loudness,
    int? replyToSeq,
  }) async {
    final id = _uuid.v4();
    final size = await file.length();
    await _sendFile(
      chatId,
      id,
      PickedMedia(file: file, name: _voiceName, mime: _voiceMime, size: size),
      {
        'type': 'voice',
        'duration_ms': max(durationMs, 1),
        if (loudness.isNotEmpty) 'waveform': gatherLoudness(loudness, _waveform),
        'size': size,
        if (replyToSeq != null) 'reply_to_seq': replyToSeq,
      },
    );
    await _replySent(chatId, replyToSeq);
    return id;
  }

  static const _voiceName = 'voice.m4a';
  static const _voiceMime = 'audio/mp4';

  /// [loudness] in [count] numbers or fewer, each the loudest of its part, so
  /// that a short word in a long silence is still seen.
  @visibleForTesting
  static List<int> gatherLoudness(List<int> loudness, int count) {
    final parts = min(count, loudness.length);
    return [
      for (var i = 0; i < parts; i++)
        loudness
            .sublist(i * loudness.length ~/ parts, (i + 1) * loudness.length ~/ parts)
            .reduce(max)
            .clamp(0, 31),
    ];
  }

  /// An answer that was a file: what is typed beside it stays, and answers
  /// nothing any more.
  Future<void> _replySent(String chatId, int? replyToSeq) async {
    final draft = _drafts[chatId];
    if (_disposed || draft == null || replyToSeq == null || draft.replyToSeq != replyToSeq) return;
    await saveDraft(chatId, draft.text);
  }

  Future<void> _sendFile(
    String chatId,
    String id,
    PickedMedia picked,
    Map<String, dynamic> payload, {
    bool copy = false,
  }) async {
    final here = await media!.keep(picked, id: id, copy: copy);
    if (_disposed) return media!.letGo(here);
    try {
      await sendPayload(chatId, {...payload, Message.hereField: here}, clientId: id);
    } catch (_) {
      await media!.letGo(here);
      rethrow;
    }
  }

  /// Sends messages on to other chats, in the order they stand in. Each is a
  /// message of its own from here on: it waits, fails and goes again alone, and
  /// says nothing of where it came from.
  ///
  /// A file is taken from this phone, and brought here first when it is not on
  /// it; then it is taken to storage anew for every chat.
  Future<void> forward(List<Message> messages, List<String> chatIds) async {
    final ordered = [
      for (final message in messages)
        if (!message.deleted && const {'text', 'media', 'voice'}.contains(message.type)) message,
    ]..sort((a, b) => (a.seq ?? _last).compareTo(b.seq ?? _last));

    for (final chatId in {...chatIds}) {
      for (final message in ordered) {
        if (_disposed) return;
        final payload = {...message.payload}
          ..removeWhere((field, _) => const {
                'reply_to_seq',
                'key',
                'thumb_key',
                Message.hereField,
                Message.fromField,
              }.contains(field));
        if (message.type == 'text') {
          await sendPayload(chatId, payload);
          continue;
        }
        final file = await _fileOf(message);
        if (file != null) {
          await _sendFile(chatId, _uuid.v4(), _asPicked(message, file), payload, copy: true);
        } else if (message.mediaKey ?? message.from case final String key) {
          await sendPayload(chatId, {...payload, Message.fromField: key});
        }
      }
    }
  }

  static const _last = 0x7fffffffffffffff;

  /// The file of a message as far as it is on this phone.
  Future<File?> _fileOf(Message message) async {
    final here = message.here;
    if (here != null) return media?.waiting(here);
    final key = message.mediaKey;
    return key == null || !await media!.isCached(key)
        ? null
        : media!.load(key, sort: _sortOf(message));
  }

  static LoadSort _sortOf(Message message) => message.isVoice
      ? LoadSort.voice
      : switch (message.mediaKind) {
          'image' => LoadSort.photos,
          'video' => LoadSort.videos,
          _ => LoadSort.files,
        };

  static PickedMedia _asPicked(Message message, File file) => PickedMedia(
        file: file,
        name: message.isVoice ? _voiceName : message.mediaName ?? 'file',
        mime: message.isVoice ? _voiceMime : message.payload['mime'] as String,
        size: message.mediaSize,
      );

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

  /// Why the server did not take a message, when it said so.
  ApiException? refusalOf(String clientId) => _refusals[clientId];
  final Map<String, ApiException> _refusals = {};

  static const _whyRefused = 'refused';

  /// Written down with what the server says beside its code and nothing else, for
  /// as long as the message is here.
  Future<void> _keepRefusals() => _quietly(
        'why a message was refused',
        () => store.keep(
          _whyRefused,
          {
            for (final MapEntry(key: id, value: why) in _refusals.entries)
              id: {
                'code': why.code,
                'message': why.message,
                'status': why.status,
                if (why.left != null) 'left': why.left,
              },
          },
          DateTime.now(),
        ),
      );

  Future<void> _readRefusals() async {
    final kept = await store.kept(_whyRefused);
    if (kept == null) return;
    final waiting = await store.unsentIds();
    for (final MapEntry(key: id, value: why) in _map(kept.json).entries) {
      if (!waiting.contains(id)) continue;
      final said = _map(why);
      _refusals.putIfAbsent(
        id,
        () => ApiException(
          '${said['code']}',
          '${said['message']}',
          status: (said['status'] as num?)?.toInt() ?? 0,
          details: said,
        ),
      );
    }
  }

  void _forgetRefusal(String clientId) {
    if (_refusals.remove(clientId) != null) unawaited(_keepRefusals());
  }

  /// Sends a message that failed once more, under the same id.
  Future<void> retrySend(String chatId, String clientId) async {
    final waiting = await store.setUnsent(clientId, MessageState.pending, chatId: chatId);
    if (waiting == null || _disposed) return;
    _unanswered.remove(clientId);
    _uploadLater.remove(clientId);
    _uploadTries.remove(clientId);
    _forgetRefusal(clientId);
    _fold(chatId, [waiting]);
    _sendNow();
  }

  /// Takes away a message that never left. A file of it that is on its way stops,
  /// and nothing of it stays on this phone.
  Future<void> discard(String chatId, String clientId) async {
    final waiting = await store.unsent(chatId, clientId);
    if (waiting == null || !await store.discard(chatId, clientId) || _disposed) return;
    _rooms[chatId]?.drop(clientId);
    _forgetRefusal(clientId);
    _uploadLater.remove(clientId);
    _uploadTries.remove(clientId);
    _listDirty = true;
    _scheduleNotify();
    if (_uploading?.id == clientId) {
      _uploading!.stop();
      final from = waiting.from;
      if (from != null) await media?.stopLoading(from);
    }
    _progress.remove(clientId)?.value = null;
    // By its message as it was written: it may never have been on a page.
    if (waiting.here case final String here) await media?.letGo(here);
  }

  /// How many messages never left this phone, with the recordings that wait to
  /// be sent.
  Future<int> unsentCount() async => await store.unsentCount() + _recordings.length;

  /// The chats they are in.
  Future<List<ChatSummary>> chatsWithUnsent() async => [
        for (final id in {
          ...await store.chatsWithUnsent(),
          for (final one in _recordings) idNow(one.chatId),
        })
          ..._chats.where((chat) => chat.id == id),
      ];

  void _sendNow() {
    // Somebody is waiting for this one, so the connection does not.
    if (socket.current == SocketStatus.disconnected) socket.wake();
    unawaited(_makeChats());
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

  final Map<String, ValueNotifier<double?>> _progress = {};

  /// How far the file of a message that waits is on its way to storage, 0 to 1.
  /// Null while it does not move: it waits, was refused, or is there.
  ValueListenable<double?> progressOf(String clientId) =>
      _progress[clientId] ??= StillValue(null);

  /// Takes the files that wait to storage, the oldest first. Messages without a
  /// file do not wait for them.
  Future<void> _upload() async {
    final media = this.media;
    if (media == null || _uploading != null) return;
    final upload = _uploading = _Upload();
    try {
      while (_connected && !_disposed) {
        final next = (await store.pendingMessages())
            .where((m) =>
                m.waitsForFile &&
                !_isAhead(m.chatId) &&
                !_uploadLater.containsKey(m.clientId))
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
    final Message(:chatId, :clientId) = message;
    final sort = _sortOf(message);
    final progress = progressOf(clientId) as ValueNotifier<double?>;
    try {
      progress.value = 0;
      if (message.from != null) {
        final fetched = await _fetchFirst(media, message, sort);
        if (_disposed || fetched == null) return;
        message = fetched;
      }
      final here = message.here!;
      final file = await media.waiting(here);
      if (file == null) throw const ApiException('upload_failed', 'the file is gone');
      final stored = await media.upload(
        chatId: chatId,
        media: _asPicked(message, file),
        givenUp: stopped,
        sort: sort,
        onProgress: (share) {
          if (!_disposed) progress.value = share;
        },
      );
      if (_disposed) return;
      final ready = await store.setPayload(chatId, clientId, {
        ...message.payload,
        'key': stored['key'],
        // The server's word for it, not ours.
        if (message.isMedia) 'kind': stored['kind'],
      }..remove(Message.hereField));
      if (_disposed || ready == null) return;
      await media.arrived(here, key: ready.mediaKey!, sort: sort);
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
    } finally {
      if (!_disposed) progress.value = null;
    }
  }

  /// Brings the file of a forwarded message here, and puts it where the ones
  /// that wait are. Null when the message was taken away meanwhile.
  Future<Message?> _fetchFirst(MediaService media, Message message, LoadSort sort) async {
    final Message(:chatId, :clientId, from: from!) = message;
    final file = await media.load(from, sort: sort, bytes: message.mediaSize);
    final here = await media.keep(_asPicked(message, file), id: clientId, copy: true);
    final next = await store.setPayload(chatId, clientId, {
      ...message.payload,
      Message.hereField: here,
    }..remove(Message.fromField));
    if (next == null) {
      await media.letGo(here);
    } else {
      _fold(chatId, [next]);
    }
    return next;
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
    await _keepRefusals();
    if (_disposed) return;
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
        final waiting = {
          for (final message in await _waiting())
            if (!_isAhead(message.chatId)) message.chatId,
        };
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
          if (!message.waitsForFile && !_unanswered.contains(message.clientId)) message,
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
      _wentWith[clientId] = _wordsIn(message);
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
      unawaited(_changedOnTheWay(sent));
    }
    _progress.remove(clientId);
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

  // The marks of voices are of this phone alone: the server is told nothing.
  final Set<(String chatId, String clientId)> _heard = {};

  /// Whether a voice message was listened to here. One's own always is.
  bool isHeard(Message voice) =>
      voice.senderId == selfId || _heard.contains((voice.chatId, voice.clientId));

  Future<void> markHeard(Message voice) async {
    if (isHeard(voice) || !_heard.add((voice.chatId, voice.clientId))) return;
    _scheduleNotify();
    await _quietly('a heard voice', () => store.putHeard(voice.chatId, voice.clientId));
  }

  /// A direct chat in which somebody else wrote and this person never has.
  /// Known only when all of the chat is on this phone, and false until then.
  bool isStranger(String chatId) => _chats.any((chat) => chat.id == chatId && chat.stranger);

  /// Whether there is a field to write in: not for the reader of a channel, and
  /// not to somebody this person has blocked.
  bool canWrite(ChatSummary chat) => chat.canPost && !chat.blocked;

  /// The chats a message can be sent on to.
  bool canForwardTo(ChatSummary chat) => canWrite(chat);

  /// How far each chat was read in this run.
  final Map<String, int> _readUpTo = {};

  /// The chat was read up to [upToSeq], the lowest message that was on the
  /// screen, and no further: what stands below it still waits. Said to the
  /// server only when it moves; without a connection it is said at the next one.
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

  // --------------------------------------------------------------------- search

  final Map<String, (Object of, String folded)> _foldedNames = {};

  /// A name as a search compares it, folded once for as long as it is the same.
  String _foldedName(String id, String name) {
    final held = _foldedNames[id];
    if (held != null && held.$1 == name) return held.$2;
    final folded = foldWords(name);
    _foldedNames[id] = (name, folded);
    return folded;
  }

  /// Looks for [words] in what is on this phone; the server is not asked.
  ///
  /// Chats by their title, or the name and @name of the person in them; people
  /// there is no chat with yet by name and @name; messages by words anywhere in
  /// their text, their caption or the name of their file, the newest first and
  /// 50 of them. Every word has to be there. With [chatId] only the messages of
  /// that chat.
  Future<Found> search(String words, {String? chatId}) async {
    final asked = wordsOf(words);
    if (asked.isEmpty) return const Found();

    final chats = <ChatSummary>[];
    final people = <PublicUser>[];
    if (chatId == null) {
      final names = asked.map((word) => word.startsWith('@') ? word.substring(1) : word).toList();
      bool found(String id, String name, String? username) {
        // An @ asks for the name behind it and for no other.
        final folded = asked.every((word) => word.startsWith('@')) ? '' : _foldedName(id, name);
        final handle = username?.toLowerCase() ?? '';
        return [
          for (final (i, word) in asked.indexed)
            word.startsWith('@')
                ? names[i].isNotEmpty && handle.startsWith(names[i])
                : folded.contains(word) || handle.contains(word),
        ].every((found) => found);
      }

      final met = <String>{selfId};
      for (final chat in _chats) {
        final other = chat.isDirect ? otherIn(chat) : null;
        if (other != null) met.add(other.id);
        if (other != null
            ? found(other.id, nameOf(other.id) ?? other.displayName, other.username)
            : found(chat.id, chat.title ?? '', chat.username)) {
          chats.add(chat);
        }
      }
      for (final person in _people.values) {
        if (met.contains(person.id) || this.people.isBlocked(person.id)) continue;
        if (found(person.id, person.displayName, person.username)) people.add(person);
      }
      people.sort((a, b) => a.displayName.compareTo(b.displayName));
    }
    await _foldOld();
    final messages = await store.findMessages(asked, chatId: chatId);
    return Found(chats: chats, people: people, messages: messages);
  }

  /// The other person of a direct chat, as they are now; null in any other chat.
  PublicUser? otherIn(ChatSummary chat) {
    if (!chat.isDirect) return null;
    final other = chat.members.where((person) => person.id != selfId).firstOrNull;
    return other == null ? null : _people[other.id] ?? other;
  }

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

  /// The ids of those who are typing in a chat.
  List<String> typingIn(String chatId) => [
        for (final key in _typing.keys)
          if (key.$1 == chatId) key.$2,
      ];

  /// Last time we told the server *we* were typing, so keystrokes do not each
  /// become a socket frame.
  final Map<String, DateTime> _typingSaidAt = {};

  /// Says that this person is typing, and nothing in a direct chat they have
  /// never written in: somebody they have not answered does not learn that they
  /// are there.
  ///
  /// Throttled hard. This is called from `onChanged`, so without a throttle
  /// every keystroke became a WebSocket frame — a burst of traffic on metered
  /// mobile data, and a rebuild on the recipient for each one.
  void notifyTyping(String chatId) {
    final chat = _chats.where((chat) => chat.id == chatId).firstOrNull;
    if (chat == null || chat.isDirect && !chat.answered) return;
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
  ///
  /// While a page or a sheet is on its way nothing is read and nothing is told:
  /// see [Stillness].
  bool _notifyScheduled = false;
  bool _listDirty = false;
  bool _disposed = false;

  void _scheduleNotify() {
    if (_disposed || _notifyScheduled) return;
    _notifyScheduled = true;
    Stillness.when(_tellNext);
  }

  void _tellNext() {
    if (_disposed) return;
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
    network?.removeListener(_onNetwork);
    for (final timer in [
      _listTimer,
      _askAgainTimer,
      _gapTimer,
      _typingTimer,
      _backTimer,
      _draftTimer,
    ]) {
      timer?.cancel();
    }
    for (final pause in _pauses.toList()) {
      pause.end();
    }
    _uploading?.stop();
    _answerAll(const _Lost());
    _notices.close();
    people.dispose();
    account.dispose();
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

  /// What is in memory is round an old message, and there is something newer
  /// that is not in it. See [ChatRepository.openChat].
  bool isWindow = false;
  bool askingNewer = false;
  DateTime? newerRestsUntil;

  /// The message the chat was to be opened at, when it could not be had.
  int? wanted;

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

  /// Of those that have left.
  int? get newestSeq {
    for (var i = _all.length - 1; i >= 0; i--) {
      if (_all[i].seq != null) return _all[i].seq;
    }
    return null;
  }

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
    bool mayAdd(Message m) => isWindow
        ? page
        : !onlyKnown && (oldest == null || m.seq == null || m.seq! > oldest);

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

  /// As if it had never been read.
  void empty() {
    touched += 1;
    _all = [];
    _view = null;
    loaded = false;
    isWindow = false;
    hasMore = true;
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
