// What the tests of the list share: the bench with the trial world in it and
// the things a person does to it, and a list that answers from memory.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/chat_repository.dart' show LineState;
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/sections/chats/list/chat_row.dart';
import 'package:sakina/src/ui/sections/chats/list/chats_page.dart';

import '../bench.dart';
import '../fakes.dart';

String chatId(String key) => demoChatIds[key]!;

/// The row of the chat [key] in the list that is on the screen.
Finder row(String key) => find.byWidgetPredicate(
      (widget) => widget is ListChatRow && widget.data.id == chatId(key),
    );

/// The row of the chat with this [id].
Finder rowOf(String id) => find.byWidgetPredicate(
      (widget) => widget is ListChatRow && widget.data.id == id,
    );

/// The first page, as the shell holds it.
Finder get page => find.byType(ChatsPage);

/// Puts a chat aside, mutes or pins it, and waits for the server.
Future<void> change(
  Bench bench,
  String key, {
  bool? muted,
  bool? pinned,
  bool? archived,
}) async {
  await bench.done(bench.scope.repository.changeSettings(
    chatId(key),
    muted: muted,
    pinned: pinned,
    archived: archived,
  ));
  await bench.wait(const Duration(milliseconds: 300));
}

/// Whether the chat stands aside, as the phone has it.
bool aside(Bench bench, String key) => bench.scope.repository.chats
    .firstWhere((chat) => chat.id == chatId(key))
    .archived;

/// Words that were typed in a chat and not sent.
Future<void> draft(Bench bench, String key, String words) async {
  await bench.done(bench.scope.repository.saveDraft(chatId(key), words));
  await bench.wait(const Duration(seconds: 1));
}

/// Opens a chat and leaves it, so that its messages are on the phone.
Future<void> opened(Bench bench, String key) async {
  await bench.done(bench.scope.repository.openChat(chatId(key)));
  await bench.wait(const Duration(seconds: 1));
  bench.scope.repository.closeChat(chatId(key));
}

/// Scrolls the row to the middle of the screen, clear of the header and the bar.
Future<void> intoView(Bench bench, String key) async {
  if (row(key).evaluate().isEmpty) {
    await bench.tester.scrollUntilVisible(
      row(key),
      120,
      scrollable:
          find.descendant(of: page, matching: find.byType(Scrollable)).first,
    );
  }
  await Scrollable.ensureVisible(bench.tester.element(row(key)), alignment: .5);
  await bench.wait(const Duration(milliseconds: 500));
}

// ------------------------------------------------------- a list from memory

/// A repository whose list a test writes.
class ListRepository extends FakeRepository {
  ListRepository({super.chats});

  Arrival? arrived;

  @override
  LineState line = LineState.fine;

  @override
  Arrival? get arrival => arrived;

  final typing = <String, List<String>>{};
  final drafts = <String, Draft>{};

  @override
  List<String> typingIn(String chatId) => typing[chatId] ?? const [];

  @override
  Draft? draftOf(String chatId) => drafts[chatId];

  @override
  List<String> get recentlyOpened => const [];

  @override
  DateTime? get updatedAt => null;

  void change() => notifyListeners();

  /// Puts [chat] in the place of the one with its id.
  void replace(ChatSummary chat) {
    chats = [
      for (final old in chats) old.id == chat.id ? chat : old,
    ];
    notifyListeners();
  }
}

/// A chat of the fake list: by default one person's, with nothing in it.
ChatSummary summary(
  String id, {
  String kind = 'direct',
  String? title,
  Message? last,
  int unread = 0,
  bool muted = false,
  bool pinned = false,
  bool archived = false,
  String role = 'member',
  int othersReadUpToSeq = 0,
}) =>
    ChatSummary(
      id: id,
      kind: kind,
      title: title ?? (kind == 'direct' ? null : id),
      role: role,
      members: [
        me,
        if (kind == 'direct')
          PublicUser(id: 'u-$id', displayName: title ?? id)
        else ...const [nozanin, farrukh],
      ],
      memberCount: kind == 'direct' ? 2 : 3,
      lastSeq: last?.seq ?? 0,
      readUpToSeq: 0,
      unread: unread,
      lastMessage: last,
      muted: muted,
      pinned: pinned,
      archived: archived,
      othersReadUpToSeq: othersReadUpToSeq,
    );

/// A message of the fake list, [minute] minutes after noon.
Message said(
  String chatId,
  String words, {
  String from = 'u1',
  int minute = 0,
  int seq = 1,
  MessageState state = MessageState.sent,
  bool deleted = false,
  Map<String, dynamic>? payload,
}) =>
    Message(
      clientId: '$chatId-$minute-$seq',
      chatId: chatId,
      senderId: from,
      seq: state == MessageState.sent ? seq : null,
      state: state,
      deleted: deleted,
      createdAt: noon.add(Duration(minutes: minute)),
      payload: payload ?? {'type': 'text', 'text': words},
    );
