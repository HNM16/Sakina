import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api_account.dart';
import 'api_client.dart';
import 'api_people.dart';
import 'chat_repository.dart';
import 'local_store.dart';
import 'media_service.dart';
import 'models.dart';
import 'over.dart';
import 'still.dart';

/// The members of a group or a channel that this phone knows: the owner first,
/// then the admins, then the others by name.
@immutable
class RoomMembers {
  const RoomMembers({required this.people, required this.total, required this.all});

  final List<ChatMember> people;

  /// How many there are, also those who are not in [people].
  final int total;

  /// Nobody is missing in [people].
  final bool all;
}

/// The people around this account: their cards, whom it has blocked, who is in
/// which room, and everything that can be asked or changed about them.
///
/// What was asked before is on the phone and is given at once; the answer of
/// the server is written there first and then told. Everything that asks the
/// server throws [ApiException].
class PeopleBook extends ChangeNotifier with QuietOnceOver, SaysWhenStill {
  PeopleBook(this._repository, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  final ChatRepository _repository;
  final DateTime Function() _now;

  ApiClient get _api => _repository.api;
  String get _self => _repository.selfId;

  final _cards = <String, PersonCard>{};
  final _rooms = <String, _Room>{};

  /// Members of groups that were asked for in earlier runs.
  final _met = <String>{};
  List<PersonCard>? _blocked;
  Set<String> _blockedIds = const {};
  bool _disposed = false;

  void _say() {
    if (!_disposed) notifyListeners();
  }

  /// What the phone knows from before. Called by the repository at its start.
  Future<void> read() async {
    final store = _repository.store;
    for (final MapEntry(:key, :value) in (await store.loadCards()).entries) {
      _cards.putIfAbsent(key, () => value);
    }
    _met.addAll(await store.membersOfGroups());
    final kept = (await store.kept(_blockedList))?.json;
    if (_blocked == null && kept is List) _setBlocked(readList(kept, PersonCard.fromJson));
    _say();
  }

  // --------------------------------------------------------------- who is known

  /// The people of this person's direct chats, the latest first. Without those
  /// who are blocked.
  List<PublicUser> get recent {
    final chats = [
      for (final chat in _repository.chats)
        if (chat.isDirect && !chat.blocked) chat,
    ];
    final at = {
      for (final chat in chats)
        chat.id: chat.lastMessage?.createdAt.millisecondsSinceEpoch ?? 0,
    };
    chats.sort((a, b) => at[b.id]!.compareTo(at[a.id]!));
    return [
      for (final chat in chats)
        if (_repository.otherIn(chat) case final PublicUser other)
          if (!isBlocked(other.id)) other,
    ];
  }

  /// The people of this person's groups there is no direct chat with, by name.
  /// Without those who are blocked.
  List<PublicUser> get fromGroups {
    final known = {
      _self,
      for (final chat in _repository.chats)
        if (_repository.otherIn(chat) case final PublicUser other) other.id,
    };
    final ids = <String>{
      ..._met,
      for (final chat in _repository.chats)
        if (chat.isGroup)
          for (final member in chat.members) member.id,
    }..removeAll(known);
    final people = [
      for (final id in ids)
        if (!isBlocked(id))
          if (_repository.person(id) case final PublicUser person) person,
    ];
    return _byName(people, (person) => person);
  }

  static List<T> _byName<T>(List<T> people, PublicUser Function(T) of) {
    final names = {
      for (final one in people) one: (of(one).displayName.toLowerCase(), of(one).id),
    };
    return people
      ..sort((a, b) {
        final byName = names[a]!.$1.compareTo(names[b]!.$1);
        return byName != 0 ? byName : names[a]!.$2.compareTo(names[b]!.$2);
      });
  }

  // ------------------------------------------------------------------- the cards

  /// Somebody's card as this phone last had it, with their name of now. Null
  /// when it was never opened.
  PersonCard? cardOf(String id) =>
      _cards[id]?.as(user: _repository.person(id), blocked: isBlocked(id));

  /// Asks for somebody's card. Null when there is no such person, or not for
  /// this one.
  Future<PersonCard?> load(String id) => _once('card $id', () async {
        final card = await _api.person(id);
        if (card == null) {
          _cards.remove(id);
          await _repository.store.removeCard(id);
        } else {
          await _take(card);
        }
        _say();
        return card;
      });

  Future<void> _take(PersonCard card) async {
    _cards[card.id] = card;
    await _repository.store.putCard(card, _now());
    await _repository.learnPeople([
      PublicUser(
        id: card.id,
        displayName: card.displayName,
        username: card.username,
        avatarKey: card.avatarKey,
      ),
    ]);
    if (card.blocked != isBlocked(card.id)) {
      _blockedIds = card.blocked
          ? {..._blockedIds, card.id}
          : _blockedIds.difference({card.id});
    }
  }

  // The server counts how often a name or a link is asked for, so an answer
  // serves again for a while.
  static const _answerServes = Duration(minutes: 2);
  final _answers = <String, (DateTime, Object?)>{};
  final _asking = <String, Future<Object?>>{};

  /// One question at a time: those who ask the same wait for the same answer.
  Future<T> _once<T>(String question, Future<T> Function() ask) async {
    final running = _asking[question];
    if (running != null) return await running as T;
    final started = ask();
    _asking[question] = started;
    try {
      return await started;
    } finally {
      unawaited(_asking.remove(question));
    }
  }

  Future<T> _forAWhile<T>(String question, Future<T> Function() ask) async {
    final held = _answers[question];
    if (held != null && _now().difference(held.$1) < _answerServes) return held.$2 as T;
    final answer = await _once(question, ask);
    _answers[question] = (_now(), answer);
    return answer;
  }

  static String _plain(String name) => name.trim().replaceFirst(RegExp('^@'), '').toLowerCase();

  /// The person or channel with exactly this @name, or null.
  Future<LinkTarget?> find(String username) => _forAWhile('name ${_plain(username)}', () async {
        final target = await _api.byName(username);
        if (target is PersonTarget) await _take(target.person);
        return target;
      });

  /// Whom a person's link leads to, or null.
  Future<LinkTarget?> openLink(String token) => _forAWhile('link $token', () async {
        final target = await _api.openLink(token);
        if (target is PersonTarget) await _take(target.person);
        return target;
      });

  /// Whether an @name is free, for oneself or for a channel one owns.
  Future<NameStatus> nameStatus(String username, {String? chatId}) => _forAWhile(
        'status ${_plain(username)} $chatId',
        () => _api.nameStatus(username, chatId: chatId),
      );

  // ------------------------------------------------------------------- the chats

  /// The groups this phone knows both to be in.
  List<ChatSummary> sharedGroups(String personId) => [
        for (final chat in _repository.chats)
          if (chat.isGroup &&
              (chat.members.any((member) => member.id == personId) ||
                  (_rooms[chat.id]?.holds(personId) ?? false)))
            chat,
      ];

  /// The direct chat with somebody, if there is one.
  ChatSummary? chatWithKnown(String personId) => _repository.chats
      .where((chat) => chat.isDirect && chat.members.any((member) => member.id == personId))
      .where((chat) => personId != _self)
      // One that is on this phone alone only until there is another.
      .fold(null, (found, chat) => found == null || _isAhead(found) ? chat : found);

  static bool _isAhead(ChatSummary chat) => chat.id.startsWith(LocalStore.ahead);

  /// The direct chat with somebody: the one there is, or a new one. When the
  /// server cannot be asked it is made on this phone, and what is written in it
  /// waits like anything else that is written without a connection.
  Future<ChatSummary> chatWith(String personId) async {
    final known = chatWithKnown(personId);
    if (known != null) return known;
    if (_repository.line != LineState.fine) {
      final ahead = await _repository.chatAhead(personId);
      if (ahead != null) return ahead;
    }
    try {
      return await _once(
        'chat with $personId',
        () => _adopt(_api.createDirectChat(personId)),
      );
    } on ApiException catch (err) {
      final ahead = err.isNetwork ? await _repository.chatAhead(personId) : null;
      if (ahead == null) rethrow;
      return ahead;
    }
  }

  Future<ChatSummary> _adopt(Future<ChatSummary> asked) async {
    final chat = await asked;
    await _repository.adopt(chat);
    return chat;
  }

  // ------------------------------------------------------------------- blocking

  static const _blockedList = 'blocked';

  /// Everybody this person has blocked, the latest first. Null until it was
  /// asked for once.
  List<PersonCard>? get blocked => _blocked;

  bool isBlocked(String id) =>
      _blockedIds.contains(id) || (chatWithKnown(id)?.blocked ?? false);

  Future<void> loadBlocked() => _once('blocked', () async {
        final people = await _api.blocked();
        _setBlocked(people);
        await _keepBlocked();
        _say();
      });

  void _setBlocked(List<PersonCard> people) {
    _blocked = List.unmodifiable(people);
    _blockedIds = {for (final person in people) person.id};
  }

  Future<void> _keepBlocked() async {
    final list = _blocked;
    if (list == null) return;
    await _repository.store.keep(
      _blockedList,
      [for (final person in list) person.toJson()],
      _now(),
    );
  }

  Future<void> block(String id) async {
    await _api.block(id);
    final person = _repository.person(id);
    final list = _blocked;
    if (list != null && list.every((one) => one.id != id)) {
      _setBlocked([
        PersonCard(
          id: id,
          displayName: person?.displayName ?? _cards[id]?.displayName ?? '',
          username: person?.username ?? _cards[id]?.username,
          blocked: true,
          blockedAt: _now(),
        ),
        ...list,
      ]);
    }
    _blockedIds = {..._blockedIds, id};
    await _blockChanged(id, blocked: true);
  }

  Future<void> unblock(String id) async {
    await _api.unblock(id);
    final list = _blocked;
    if (list != null) _setBlocked([...list.where((one) => one.id != id)]);
    _blockedIds = _blockedIds.difference({id});
    await _blockChanged(id, blocked: false);
  }

  Future<void> _blockChanged(String id, {required bool blocked}) async {
    await _keepBlocked();
    final card = _cards[id];
    if (card != null) {
      _cards[id] = card.as(blocked: blocked);
      await _repository.store.putCard(_cards[id]!, _now());
    }
    // The server says the same with a `chat` frame, when there is a connection.
    final chat = chatWithKnown(id);
    if (chat != null) await _repository.setBlocked(chat.id, blocked: blocked);
    _say();
  }

  Future<void> report(ReportDraft draft) => _api.report(draft);

  // -------------------------------------------------------------------- the rooms

  static const _membersAtOnce = 100;

  /// The members of a room that this phone knows. Null while it knows none of
  /// them and the server has not said who they are.
  RoomMembers? membersOf(String chatId) {
    final room = _rooms[chatId];
    if (room == null || room.people.isEmpty && !room.asked) return null;
    return room.shown;
  }

  /// Reads the members of a room from this phone, and then asks the server for
  /// the first page of them, or with [more] for the page after those that are
  /// here. A reader of a channel is given only its owner and admins.
  Future<void> loadMembers(String chatId, {bool more = false}) =>
      _once('members $chatId $more', () async {
        final room = _rooms[chatId] ??= _Room();
        if (room.people.isEmpty && !room.asked) {
          final kept = await _repository.store.loadMembers(chatId);
          if (kept != null && !room.asked) {
            room.put(kept.people, total: kept.total, first: true);
            _say();
          }
        }
        if (more && (room.noMore || room.people.isEmpty && room.asked)) return;

        final offset = more && room.asked ? room.answered : 0;
        final (:members, :total) =
            await _api.listMembers(chatId, limit: _membersAtOnce, offset: offset);
        await _repository.learnPeople([for (final member in members) member.user]);
        await _repository.store
            .putMembers(chatId, members, total: total, first: offset == 0, at: _now());
        if (_disposed) return;
        room
          ..put(members, total: total, first: offset == 0)
          ..asked = true
          ..stale = false
          ..answered = offset + members.length
          ..noMore = members.length < _membersAtOnce || offset + members.length >= total;
        if (_isGroup(chatId)) _met.addAll([for (final member in members) member.user.id]);
        _lastRoom = chatId;
        _say();
      });

  bool _isGroup(String chatId) =>
      _repository.chats.any((chat) => chat.id == chatId && chat.isGroup);

  /// The room whose members were asked for last.
  String? _lastRoom;

  /// A room as the server now describes it. When somebody came or went,
  /// or can do something else than before, and its members are on a page, they are asked for again.
  void roomChanged(ChatSummary chat) {
    final room = _rooms[chat.id];
    if (room == null || !room.asked) return;
    room.stale = true;
    if (!hasListeners || _lastRoom != chat.id) return;
    unawaited(loadMembers(chat.id).catchError((Object err) {
      debugPrint('the members were not asked for again (${err.runtimeType})');
    }));
  }

  /// This person left it.
  void forgetRoom(String chatId) => _rooms.remove(chatId);

  /// Makes a group with [people], at least one of them, and gives who could not
  /// be added. The server does not say why.
  Future<({ChatSummary chat, List<String> refused})> createGroup({
    required String title,
    required List<String> people,
    PickedMedia? photo,
  }) async {
    final others = {...people}..remove(_self);
    if (others.isEmpty) {
      throw const ApiException('bad_request', 'a group needs somebody else');
    }
    // Before the group, so that a photo that cannot be read leaves no group
    // without one behind.
    final key = photo == null ? null : await _api.uploadPhoto(photo.file.path);
    final (:chat, :refused) =
        await _api.openGroup(title: title.trim(), memberIds: others.toList());
    await _repository.adopt(chat);
    return (chat: await _withPhoto(chat, key), refused: refused);
  }

  Future<ChatSummary> createChannel({
    required String title,
    String? description,
    String? username,
    PickedMedia? photo,
  }) async {
    final key = photo == null ? null : await _api.uploadPhoto(photo.file.path);
    final chat = await _adopt(_api.createChannel(
      title: title.trim(),
      description: description?.trim(),
      username: username == null ? null : _plain(username),
    ));
    return _withPhoto(chat, key);
  }

  /// The room is there by now, so a photo that does not get up does not undo
  /// it: the room has none, and its page can be given one.
  Future<ChatSummary> _withPhoto(ChatSummary chat, String? key) async {
    if (key == null) return chat;
    try {
      return await _adopt(_api.setChatPhoto(chat.id, key));
    } on ApiException catch (err) {
      debugPrint('a new room has no photo (${err.code})');
      return chat;
    }
  }

  Future<ChatSummary> joinChannel(String username) => _adopt(_api.joinChannel(_plain(username)));

  /// Leaves a group or a channel. Its messages leave this phone with it.
  Future<void> leave(String chatId) async {
    await _api.removeMember(chatId, _self);
    await _repository.letGoOf(chatId);
    _say();
  }

  /// Adds people, and gives those who could not be added.
  Future<List<String>> addPeople(String chatId, List<String> ids) async {
    final refused = await _api.addMembers(chatId, ids);
    await _askAgain(chatId);
    return refused;
  }

  Future<void> removePerson(String chatId, String id) async {
    await _api.removeMember(chatId, id);
    await _repository.store.removeMember(chatId, id);
    _rooms[chatId]?.remove(id);
    _say();
  }

  // ignore: avoid_positional_boolean_parameters
  Future<void> setAdmin(String chatId, String id, bool admin) async {
    final role = admin ? 'admin' : 'member';
    await _api.setRole(chatId, id, role);
    await _repository.store.setRole(chatId, id, role);
    _rooms[chatId]?.setRole(id, role);
    _say();
  }

  /// What is done is done: a list that does not come is asked for next time.
  Future<void> _askAgain(String chatId) async {
    final room = _rooms[chatId];
    if (room == null || !room.asked) return;
    try {
      await loadMembers(chatId);
    } on ApiException catch (err) {
      debugPrint('the members were not asked for again (${err.code})');
    }
  }

  /// Null leaves a field as it is, '' takes it away. The name of a channel, and
  /// what new members of a group see, are for its owner alone.
  Future<void> changeRoom(
    String chatId, {
    String? title,
    String? description,
    String? username,
    bool? newMembersSeeHistory,
  }) =>
      _adopt(_api.updateChat(
        chatId,
        title: title?.trim(),
        description: description?.trim(),
        username: username == null ? null : _plain(username),
        newMembersSeeHistory: newMembersSeeHistory,
      ));

  /// Null takes the photo away.
  Future<void> setRoomPhoto(String chatId, PickedMedia? photo) async {
    if (photo == null) {
      await _adopt(_api.removeChatPhoto(chatId));
    } else {
      await _adopt(_api.setChatPhoto(chatId, await _api.uploadPhoto(photo.file.path)));
    }
  }

  /// The photos, videos and files of a chat that this phone has the messages
  /// of, newest first; [beforeSeq] for the page after.
  Future<List<Message>> mediaIn(String chatId, {int limit = 100, int? beforeSeq}) =>
      _repository.store.mediaIn(chatId, limit: limit, beforeSeq: beforeSeq);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The members of one room in memory.
class _Room {
  final people = <String, ChatMember>{};
  int total = 0;

  /// The server was asked in this run, how many it has given, and whether it
  /// has more of them.
  bool asked = false;
  int answered = 0;
  bool noMore = false;

  /// Somebody came, went or was given another role since.
  bool stale = false;

  RoomMembers? _shown;

  bool holds(String id) => people.containsKey(id);

  void put(List<ChatMember> page, {required int total, required bool first}) {
    if (first) people.clear();
    for (final member in page) {
      people[member.user.id] = member;
    }
    this.total = total;
    _shown = null;
  }

  void remove(String id) {
    if (people.remove(id) == null) return;
    total -= 1;
    answered -= 1;
    _shown = null;
  }

  void setRole(String id, String role) {
    final held = people[id];
    if (held == null) return;
    people[id] = ChatMember(user: held.user, role: role);
    _shown = null;
  }

  static const _order = {'owner': 0, 'admin': 1};

  RoomMembers get shown {
    final kept = _shown;
    if (kept != null) return kept;
    final byName = PeopleBook._byName(people.values.toList(), (member) => member.user);
    return _shown = RoomMembers(
      people: List.unmodifiable([
        for (final rank in [0, 1, 2])
          for (final member in byName)
            if ((_order[member.role] ?? 2) == rank) member,
      ]),
      total: total,
      all: people.length >= total,
    );
  }
}
