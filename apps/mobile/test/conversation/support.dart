// What the tests of the conversation share: a repository that answers from
// memory and writes down what is asked of it, and a phone round the page.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/data_use.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/network.dart';
import 'package:sakina/src/people_book.dart';
import 'package:sakina/src/photo_store.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/keyboard.dart';
import 'package:sakina/src/ui/pages.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/chats/conversation/message_row.dart';
import 'package:sakina/src/ui/sections/chats/conversation_list.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/voice/voice_player.dart';

export '../fonts.dart';

L10n words([String language = 'ru']) => L10n(Locale(language));

const me = PublicUser(id: 'me', displayName: 'Ман');
const nozanin = PublicUser(id: 'u1', displayName: 'Нозанин Шарипова', username: 'nozanin');
const farrukh = PublicUser(id: 'u2', displayName: 'Фаррух', username: 'farrukh');

const chatId = 'c1';

/// Everything that is on the screen.
const picture = ValueKey('picture');

/// Noon of the day the tests run: what is said today is said today.
final noon = () {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 12);
}();

ChatSummary chatOf({
  String kind = 'group',
  String? title = 'Оила',
  String role = 'member',
  bool canPost = true,
  bool blocked = false,
  bool muted = false,
  bool stranger = false,
  bool answered = true,
  List<PublicUser>? members,
  int memberCount = 3,
  int othersReadUpToSeq = 0,
  int lastSeq = 0,
  int readUpToSeq = 0,
  int unread = 0,
}) =>
    ChatSummary(
      id: chatId,
      kind: kind,
      title: kind == 'direct' ? null : title,
      role: role,
      canPost: canPost,
      blocked: blocked,
      muted: muted,
      stranger: stranger,
      answered: answered,
      members: members ?? (kind == 'direct' ? const [me, nozanin] : const [me, nozanin, farrukh]),
      memberCount: memberCount,
      othersReadUpToSeq: othersReadUpToSeq,
      lastSeq: lastSeq,
      readUpToSeq: readUpToSeq,
      unread: unread,
    );

/// A message with the number [seq], or one that waits when there is none.
Message said(
  String text, {
  String from = 'u1',
  int? seq,
  DateTime? at,
  MessageState? state,
  int? replyTo,
  String? id,
  bool deleted = false,
  DateTime? editedAt,
}) =>
    Message(
      clientId: id ?? 'm${seq ?? text}',
      chatId: chatId,
      senderId: from,
      seq: seq,
      state: state ?? (seq == null ? MessageState.pending : MessageState.sent),
      deleted: deleted,
      editedAt: editedAt,
      createdAt: at ?? noon.add(Duration(minutes: 10 * (seq ?? 60))),
      payload: {
        'type': 'text',
        'text': text,
        if (replyTo != null) 'reply_to_seq': replyTo,
      },
    );

Message sentFile(
  String kind, {
  String from = 'u1',
  required int seq,
  String? caption,
  int? replyTo,
}) =>
    Message(
      clientId: 'm$seq',
      chatId: chatId,
      senderId: from,
      seq: seq,
      createdAt: noon.add(Duration(minutes: 10 * seq)),
      payload: {
        'type': kind == 'voice' ? 'voice' : 'media',
        'kind': kind,
        'key': 'chat/c1/$kind/$seq',
        'size': 3 * 1024 * 1024,
        'name': 'ҳуҷҷат.pdf',
        'mime': 'application/pdf',
        if (kind == 'voice' || kind == 'video') 'duration_ms': 42000,
        if (caption != null) 'caption': caption,
        if (replyTo != null) 'reply_to_seq': replyTo,
      },
    );

Message service(String event, Map<String, String> meta, {String by = 'u1', required int seq}) =>
    Message(
      clientId: 'm$seq',
      chatId: chatId,
      senderId: by,
      seq: seq,
      createdAt: noon.add(Duration(minutes: 10 * seq)),
      payload: {'type': 'system', 'event': event, 'meta': meta},
    );

/// [count] messages by turns, some of them long, with the numbers from [from].
List<Message> talk(int count, {int from = 1}) => [
      for (var seq = from; seq < from + count; seq++)
        said(
          '№$seq${seq % 7 == 0 ? ' гапи дароз, ки ба як сатр намеғунҷад ва поён меравад' : ''}',
          from: seq.isEven ? 'me' : 'u1',
          seq: seq,
          at: noon.subtract(Duration(minutes: 20 * (from + count - seq))),
        ),
    ];

/// Answers like the real one, from memory. A test changes what it holds and says
/// so with [tell].
class Told extends ChangeNotifier implements ChatRepository {
  Told({ChatSummary? chat, List<Message>? messages})
      : chats = [chat ?? chatOf()],
        _messages = messages ?? [];

  @override
  final ApiClient api = ApiClient(
    baseUrl: 'http://test',
    client: MockClient((_) => Completer<http.Response>().future),
  )..accessToken = 'access';

  @override
  String get selfId => 'me';

  @override
  List<ChatSummary> chats;

  ChatSummary get chat => chats.single;

  void tell({ChatSummary? chat, List<Message>? messages, HistoryState? history, LineState? line}) {
    if (chat != null) chats = [chat];
    if (messages != null) _messages = messages;
    if (history != null) this.history = history;
    if (line != null) this.line = line;
    notifyListeners();
  }

  List<Message> _messages;
  @override
  List<Message> messagesFor(String chatId) => _messages;
  @override
  Message? messageAt(String chatId, int seq) {
    for (final message in _messages) {
      if (message.seq == seq) return message;
    }
    return null;
  }

  @override
  bool wasDeleted(String chatId, int seq) => messageAt(chatId, seq)?.deleted ?? false;

  @override
  String idNow(String chatId) => chatId;

  /// The words that messages which have not left were given, by their id.
  final rewritten = <String, String>{};
  @override
  Future<void> rewrite(String chatId, String clientId, String text) async =>
      rewritten[clientId] = text;

  HistoryState history = HistoryState.ready;
  @override
  HistoryState historyState(String chatId) => history;
  @override
  bool historyLoading(String chatId) => history == HistoryState.loading;

  /// Pages that are still to be had: the older ones, and those after a window.
  final older = <List<Message>>[];
  final newer = <List<Message>>[];

  int askedForOlder = 0;
  int askedForNewer = 0;

  @override
  bool hasMoreHistory(String chatId) => older.isNotEmpty;
  @override
  bool hasNewerMessages(String chatId) => newer.isNotEmpty;

  @override
  Future<void> loadOlderMessages(String chatId) async {
    if (older.isEmpty) return;
    askedForOlder++;
    final page = older.removeLast();
    await null;
    tell(messages: [...page, ..._messages]);
  }

  @override
  Future<void> loadNewerMessages(String chatId) async {
    if (newer.isEmpty) return;
    askedForNewer++;
    final page = newer.removeAt(0);
    await null;
    tell(messages: [..._messages, ...page]);
  }

  /// The numbers the chat was opened at; null is the newest.
  final opened = <int?>[];

  /// What comes when it is opened at a message that is not here.
  List<Message> Function(int at)? round;

  @override
  bool isWarm(String chatId, {int? at}) => true;
  @override
  Future<void> warm(String chatId, {int? at}) async {}
  @override
  Future<void> openChat(String chatId, {int? at}) async {
    opened.add(at);
    if (at == null || messageAt(chatId, at) != null) return;
    final page = round?.call(at);
    await null;
    if (page != null) {
      tell(messages: page);
    }
  }

  int wentToNewest = 0;
  List<Message>? newest;
  @override
  Future<void> goToNewest(String chatId) async {
    wentToNewest++;
    newer.clear();
    await null;
    tell(messages: newest);
  }

  int closed = 0;
  @override
  void closeChat(String chatId) => closed++;

  int historyRetries = 0;
  @override
  Future<void> retryHistory(String chatId) async => historyRetries++;

  @override
  LineState line = LineState.fine;
  @override
  DateTime? get updatedAt => noon;
  @override
  SocketStatus get connection =>
      line == LineState.fine ? SocketStatus.connected : SocketStatus.disconnected;

  /// Where the phone keeps what is not in memory.
  @override
  late final LocalStore store = _Kept(this);
  final kept = <int, Message>{};

  final names = {
    'u1': nozanin.displayName,
    'u2': farrukh.displayName,
  };
  @override
  String? nameOf(String userId) => names[userId];
  @override
  PublicUser? person(String userId) => null;
  @override
  PublicUser? otherIn(ChatSummary chat) => chat.isDirect
      ? chat.members.where((person) => person.id != selfId).firstOrNull
      : null;

  List<String> typing = const [];
  @override
  List<String> typingIn(String chatId) => typing;

  @override
  bool isStranger(String chatId) => chats.any((chat) => chat.stranger);
  @override
  bool canWrite(ChatSummary chat) => chat.canPost && !chat.blocked;

  final drafts = <String, Draft>{};
  @override
  Draft? draftOf(String chatId) => drafts[chatId];
  @override
  Future<void> saveDraft(String chatId, String text, {int? replyToSeq}) async {}
  @override
  void notifyTyping(String chatId) {}
  @override
  bool isHeard(Message voice) => voice.senderId == selfId;
  @override
  ValueListenable<double?> progressOf(String clientId) => ValueNotifier(null);

  /// How far it was said to be read, each time.
  final read = <int>[];
  @override
  void markRead(String chatId, int upToSeq) => read.add(upToSeq);

  final refusals = <String, ApiException>{};
  @override
  ApiException? refusalOf(String clientId) => refusals[clientId];

  final retried = <String>[];
  @override
  Future<void> retrySend(String chatId, String clientId) async => retried.add(clientId);

  final discarded = <String>[];
  @override
  Future<void> discard(String chatId, String clientId) async {
    discarded.add(clientId);
    tell(messages: [
      for (final message in _messages)
        if (message.clientId != clientId) message,
    ]);
  }

  final sent = <({Map<String, dynamic> payload, String? clientId})>[];
  @override
  Future<String> sendPayload(
    String chatId,
    Map<String, dynamic> payload, {
    String? clientId,
  }) async {
    sent.add((payload: payload, clientId: clientId));
    return clientId ?? 'sent';
  }

  /// Why the server does not take what is asked of it next.
  ApiException? no;

  final deleted = <({int seq, bool forEveryone})>[];
  @override
  Future<void> deleteMessage(String chatId, int seq, {required bool forEveryone}) async {
    if (no case final no?) throw no;
    deleted.add((seq: seq, forEveryone: forEveryone));
    tell(messages: [
      for (final message in _messages)
        message.seq == seq ? said('', seq: seq, from: message.senderId, deleted: true) : message,
    ]);
  }

  final settings = <bool>[];
  @override
  Future<void> changeSettings(String chatId, {bool? muted, bool? pinned, bool? archived}) async {
    if (no case final no?) throw no;
    settings.add(muted!);
    tell(chat: chatOf(kind: chat.kind, canPost: chat.canPost, muted: muted));
  }

  @override
  late final PeopleBook people = _People(this);
  final unblocked = <String>[];

  /// The groups both are in.
  List<ChatSummary> shared = const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _People extends ChangeNotifier implements PeopleBook {
  _People(this.told);

  final Told told;

  @override
  List<ChatSummary> sharedGroups(String personId) => told.shared;
  @override
  Future<void> unblock(String id) async => told.unblocked.add(id);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Kept implements LocalStore {
  _Kept(this.told);

  final Told told;

  @override
  Future<List<Message>> loadAround(String chatId, int seq, {int each = 50}) async =>
      [if (told.kept[seq] case final message?) message];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Attachments without a disk or a network.
class NoMedia implements MediaService {
  @override
  Future<bool> isCached(String key) async => false;
  @override
  LoadState stateOf(String key) => LoadState.absent;
  @override
  final loading = ValueNotifier(const {});
  @override
  File? waitingNow(String name) => File('/nowhere/$name');
  @override
  Future<File?> waiting(String name) async => waitingNow(name);
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      invocation.memberName == #receivedOf ? ValueNotifier<int>(0) : null;
}

/// Where the page led, one line for each.
class Led extends SakinaPages {
  final to = <String>[];

  @override
  Future<void> chat(
    BuildContext context,
    SectionScope scope,
    String chatId, {
    int? seq,
    bool searching = false,
    bool fresh = false,
    PickedMedia? arrived,
  }) async =>
      to.add('chat $chatId');
  @override
  Future<void> person(BuildContext context, SectionScope scope, String personId,
          {String? roomId}) async =>
      to.add('person $personId ${roomId ?? '-'}');
  @override
  Future<void> room(BuildContext context, SectionScope scope, String chatId) async =>
      to.add('room $chatId');
  @override
  Future<void> channel(BuildContext context, SectionScope scope, ChannelCard card) async =>
      to.add('channel');
  @override
  Future<void> newChat(BuildContext context, SectionScope scope,
          {bool find = false, String words = ''}) async =>
      to.add('new chat');
  @override
  Future<void> invite(BuildContext context, SectionScope scope) async => to.add('invite');
  @override
  Future<void> scan(BuildContext context, SectionScope scope) async => to.add('scan');
  @override
  final scans = ValueNotifier(true);
  @override
  Future<void> myCode(BuildContext context, SectionScope scope) async => to.add('my code');
  @override
  Future<void> devices(BuildContext context, SectionScope scope) async => to.add('devices');
  @override
  Future<void> search(BuildContext context, SectionScope scope, {String? chatId}) async =>
      to.add('search ${chatId ?? '-'}');
}

/// Which sites were agreed to.
class Agreed extends ChangeNotifier implements SakinaSettings {
  final sites = <String>{};
  @override
  bool knowsSite(String host) => sites.contains(host);
  @override
  Future<void> rememberSite(String host) async => sites.add(host);
  @override
  AutoLoad get autoLoad => AutoLoad.voices;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Uses extends ChangeNotifier implements DataUse {
  @override
  bool mayLoadByItself(LoadSort sort) => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Writes down that the person did something else, and that a chat was left.
class Player extends VoicePlayer {
  Player({required super.repository, required super.media});

  int touches = 0;
  final left = <String>[];
  @override
  void touched() => touches++;
  @override
  void chatLeft(String chatId) => left.add(chatId);
}

/// A phone with the page of the chat on it.
class Phone {
  Phone._(this.tester, this.told);

  final WidgetTester tester;
  final Told told;
  final led = Led();
  final agreed = Agreed();
  late final Player voices = Player(repository: told, media: NoMedia());

  /// What was asked of the phone itself: an address to open, words to keep, a
  /// movement of its motor.
  final asked = <MethodCall>[];

  late final scope = SectionScope(
    repository: told,
    media: NoMedia(),
    photos: PhotoStore(told.api),
    pages: led,
    tab: ValueNotifier('chats'),
    settings: agreed,
    network: PhoneNetwork.silent(NetworkKind.wifi),
    use: _Uses(),
    alerts: NoAlerts(),
    voices: voices,
    deviceId: 'device',
    selfName: 'Ман',
    language: null,
    onLanguageChanged: (_) async {},
    themeId: null,
    onThemeChanged: (_) async {},
    onTextSizeChanged: (_) async {},
    onSignOut: () async {},
  );

  static Future<Phone> open(
    WidgetTester tester, {
    ChatSummary? chat,
    List<Message>? messages,
    Told? told,
    int? seq,
    String language = 'ru',
    Size size = const Size(360, 780),
    double text = 1,
    TargetPlatform platform = TargetPlatform.android,
    Brightness brightness = Brightness.dark,
    bool still = false,
    bool settle = true,
  }) async {
    final phone = Phone._(tester, told ?? Told(chat: chat, messages: messages));
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(tester.view.reset);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const own = MethodChannel('sakina/phone');
    messenger
      ..setMockMethodCallHandler(own, (call) async {
        phone.asked.add(call);
        return true;
      })
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        phone.asked.add(call);
        return null;
      });
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(own, null)
        ..setMockMethodCallHandler(SystemChannels.platform, null);
    });

    final keyboard = KeyboardStaysAway()..start();
    addTearDown(keyboard.stop);
    await tester.pumpWidget(RepaintBoundary(
      key: picture,
      child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: brightness == Brightness.dark
          ? SakinaTheme.night(platform: platform)
          : SakinaTheme.day(platform: platform),
      locale: Locale(language),
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: localizationDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(text),
          disableAnimations: still,
        ),
        child: child!,
      ),
      navigatorObservers: [keyboard],
      home: const Scaffold(body: Text('список')),
    )));
    phone.show(seq: seq);
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
    return phone;
  }

  NavigatorState get navigator => tester.state<NavigatorState>(find.byType(Navigator).first);

  void show({int? seq}) => unawaited(navigator.push<void>(MaterialPageRoute(
        builder: (_) => ConversationPage(scope: scope, chatId: chatId, seq: seq),
      )));

  /// The page goes, and with it every clock that was running.
  Future<void> leave() async {
    navigator.popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
  }

  ScrollPosition get position => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(ConversationList),
          matching: find.byType(Scrollable),
        ),
      )
      .position;

  /// Moves the list by so much, as a finger does.
  Future<void> scroll(double by) async {
    await tester.drag(find.byType(ConversationList), Offset(0, by), warnIfMissed: false);
    await tester.pumpAndSettle();
  }
}

/// The row of the message with this number, or this id.
Finder rowOf(Object message) => find.byWidgetPredicate(
      (widget) =>
          widget is MessageRow &&
          (message is int
              ? widget.facts.message.seq == message
              : widget.facts.message.clientId == message),
    );

/// What of it can be pressed: the bubble, without what is empty beside it.
Finder bubbleOf(Object message) => find
    .descendant(
      of: find.descendant(of: rowOf(message), matching: find.byType(SakinaBubble)),
      matching: find.byType(SakinaPress),
    )
    .first;

/// How often each kind of widget is built while [body] runs.
Future<Map<Type, int>> builds(Future<void> Function() body) async {
  final built = <Type, int>{};
  debugOnRebuildDirtyWidget = (element, _) {
    final kind = element.widget.runtimeType;
    built[kind] = (built[kind] ?? 0) + 1;
  };
  try {
    await body();
  } finally {
    debugOnRebuildDirtyWidget = null;
  }
  return built;
}
