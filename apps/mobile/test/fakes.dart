// What tests of screens share: the app's frame round a screen, a repository and
// a media service that answer from memory.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sakina/src/account_book.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/data_use.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/network.dart';
import 'package:sakina/src/photo_store.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/ui/sections/sections.dart';
import 'package:sakina/src/voice/voice_player.dart';

export 'fonts.dart';

const narrow = Size(320, 640);

L10n words(String language) => L10n(Locale(language));

/// [home] as the app frames it.
Widget frame(
  Widget home, {
  String language = 'ru',
  Brightness brightness = Brightness.dark,
  double textScale = 1,
  TargetPlatform platform = TargetPlatform.android,
  Widget Function(Widget child)? around,
}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: brightness == Brightness.dark
        ? SakinaTheme.night(platform: platform)
        : SakinaTheme.day(platform: platform),
    locale: Locale(language),
    supportedLocales: L10n.supportedLocales,
    localizationsDelegates: localizationDelegates,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: around == null ? child! : around(child!),
    ),
    home: home,
  );
}

void phone(WidgetTester tester, [Size size = narrow]) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

/// The keyboard, so high.
void keyboard(WidgetTester tester, double height) =>
    tester.view.viewInsets = FakeViewPadding(bottom: height);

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

/// A client whose server is [answer].
ApiClient apiWith(Future<http.Response> Function(http.Request request) answer) =>
    ApiClient(baseUrl: 'http://test', client: MockClient(answer))
      ..accessToken = 'access';

/// A client that is never answered.
ApiClient silentApi() => apiWith((_) => Completer<http.Response>().future);

http.Response answer(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json'},
    );

http.Response refusal(String code,
        [int status = 400, Map<String, Object> more = const {}]) =>
    answer({
      'error': {'code': code, 'message': 'server words, never shown', ...more},
    }, status);

const me = PublicUser(id: 'me', displayName: 'Ман');
const nozanin = PublicUser(id: 'u1', displayName: 'Нозанин Шарипова');
const farrukh = PublicUser(id: 'u2', displayName: 'Фаррух');

/// Noon of the day the tests run: what is said today is said today.
final noon = () {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 12);
}();

ChatSummary chat({
  String id = 'c1',
  String kind = 'group',
  String? title = 'Оила',
  String role = 'member',
  bool canPost = true,
  String? username,
  String? description,
  List<PublicUser> members = const [me, nozanin, farrukh],
  int memberCount = 3,
  int othersReadUpToSeq = 0,
  int unread = 0,
  Message? lastMessage,
}) =>
    ChatSummary(
      id: id,
      kind: kind,
      title: title,
      role: role,
      canPost: canPost,
      username: username,
      description: description,
      members: members,
      memberCount: memberCount,
      othersReadUpToSeq: othersReadUpToSeq,
      lastSeq: unread,
      readUpToSeq: 0,
      unread: unread,
      lastMessage: lastMessage,
    );

var _next = 0;

Message text(
  String words, {
  String from = 'u1',
  int? seq,
  DateTime? at,
  MessageState state = MessageState.sent,
  int? replyTo,
  String? clientId,
  bool deleted = false,
}) {
  _next += 1;
  return Message(
    clientId: clientId ?? 'k$_next',
    chatId: 'c1',
    senderId: from,
    seq: state == MessageState.sent ? seq ?? _next : seq,
    state: state,
    deleted: deleted,
    createdAt: at ?? noon.add(Duration(seconds: _next)),
    payload: {
      'type': 'text',
      'text': words,
      if (replyTo != null) 'reply_to_seq': replyTo,
    },
  );
}

Message attachment(
  String kind, {
  String from = 'u1',
  int size = 3 * 1024 * 1024,
  String name = 'ҳуҷҷат.pdf',
  String? caption,
  int? seq,
  MessageState state = MessageState.sent,
}) {
  _next += 1;
  return Message(
    clientId: 'k$_next',
    chatId: 'c1',
    senderId: from,
    seq: seq ?? _next,
    state: state,
    createdAt: noon.add(Duration(seconds: _next)),
    payload: {
      'type': 'media',
      'kind': kind,
      'key': 'chat/c1/$kind/$_next',
      'size': size,
      'name': name,
      'mime': 'application/pdf',
      if (caption != null) 'caption': caption,
    },
  );
}

Message service(String event, Map<String, String> meta, {String by = 'u1'}) {
  _next += 1;
  return Message(
    clientId: 'k$_next',
    chatId: 'c1',
    senderId: by,
    seq: _next,
    createdAt: noon.add(Duration(seconds: _next)),
    payload: {'type': 'system', 'event': event, 'meta': meta},
  );
}

class FakeRepository extends ChangeNotifier implements ChatRepository {
  FakeRepository({ApiClient? api, List<ChatSummary>? chats, List<Message>? messages})
      : api = api ?? apiWith((_) async => answer(const <String, Object>{})),
        chats = chats ?? [chat()],
        _messages = messages ?? [];

  @override
  final ApiClient api;

  @override
  String get selfId => 'me';
  @override
  String idNow(String chatId) => chatId;

  /// What waits to be sent, as the desk last said it.
  List<Recording> recordings = [];
  @override
  Future<List<Recording>> recordingsLeft() async => recordings;
  @override
  Future<void> keepRecordings(List<Recording> now) async => recordings = now;
  @override
  Stream<Map<String, dynamic>> get notices => const Stream.empty();

  @override
  late final AccountBook account = AccountBook(this);

  @override
  List<ChatSummary> chats;

  List<Message> _messages;
  set messages(List<Message> next) {
    _messages = next;
    notifyListeners();
  }

  @override
  List<Message> messagesFor(String chatId) => _messages;

  HistoryState history = HistoryState.ready;
  @override
  HistoryState historyState(String chatId) => history;
  @override
  bool historyLoading(String chatId) => history == HistoryState.loading;

  /// What the next call for older messages brings.
  List<Message>? older;
  @override
  bool hasMoreHistory(String chatId) => older != null;
  @override
  Future<void> loadOlderMessages(String chatId) async {
    final page = older;
    if (page == null) return;
    older = null;
    messages = [...page, ..._messages];
  }

  @override
  bool loading = false;
  @override
  bool firstLoadFailed = false;
  @override
  bool mustUpdate = false;
  SocketStatus _connection = SocketStatus.connected;
  @override
  SocketStatus get connection => _connection;
  set connection(SocketStatus status) {
    _connection = status;
    notifyListeners();
  }

  final names = <String, String>{
    'u1': nozanin.displayName,
    'u2': farrukh.displayName,
  };
  @override
  String? nameOf(String userId) => names[userId];

  @override
  void notifyTyping(String chatId) {}
  @override
  bool isWarm(String chatId, {int? at}) => true;
  @override
  Future<void> warm(String chatId, {int? at}) async {}
  @override
  Future<void> openChat(String chatId, {int? at}) async {}
  @override
  bool hasNewerMessages(String chatId) => false;
  @override
  Draft? draftOf(String chatId) => null;
  @override
  LineState get line => LineState.fine;
  @override
  void closeChat(String chatId) {}

  final read = <int>[];
  @override
  void markRead(String chatId, int upToSeq) => read.add(upToSeq);

  final sent = <Map<String, dynamic>>[];

  /// Nothing more can be written on this phone.
  bool full = false;

  /// Does what a real one does with what was written.
  void Function(Map<String, dynamic> payload, String clientId)? onSend;

  @override
  Future<String> sendPayload(
    String chatId,
    Map<String, dynamic> payload, {
    String? clientId,
  }) async {
    if (full) throw StateError('database or disk is full');
    sent.add(payload);
    onSend?.call(payload, clientId ?? 'sent');
    return clientId ?? 'sent';
  }

  @override
  Future<String> sendAttachment(
    String chatId,
    PickedMedia picked, {
    String? caption,
    int? replyToSeq,
    String? clientId,
  }) =>
      sendPayload(
        chatId,
        {
          'type': 'media',
          'name': picked.name,
          if (replyToSeq != null) 'reply_to_seq': replyToSeq,
        },
        clientId: clientId,
      );

  final refusals = <String, ApiException>{};
  @override
  ApiException? refusalOf(String clientId) => refusals[clientId];

  final retried = <String>[];
  @override
  Future<void> retrySend(String chatId, String clientId) async =>
      retried.add(clientId);

  final discarded = <String>[];
  @override
  Future<void> discard(String chatId, String clientId) async {
    discarded.add(clientId);
    messages = _messages.where((m) => m.clientId != clientId).toList();
  }

  int historyRetries = 0;
  @override
  Future<void> retryHistory(String chatId) async => historyRetries += 1;

  int resyncs = 0;
  @override
  Future<void> resync() async => resyncs += 1;

  final adopted = <String>[];
  @override
  Future<void> adopt(ChatSummary chat) async {
    adopted.add(chat.id);
    chats = [chat, ...chats.where((c) => c.id != chat.id)];
  }

  int unsent = 0;
  @override
  Future<int> unsentCount() async => unsent;

  List<ChatSummary> unsentIn = const [];
  @override
  Future<List<ChatSummary>> chatsWithUnsent() async => unsentIn;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Attachments without a disk or a network.
class FakeMedia implements MediaService {
  /// The keys that are on the phone already.
  final onDisk = <String>{};

  /// Set to make the next download fail.
  bool fails = false;

  int downloads = 0;
  PickedMedia? picked;

  @override
  File? known(String key) => onDisk.contains(key) ? File('/nowhere/$key') : null;

  @override
  Future<bool> isCached(String key) async => onDisk.contains(key);

  @override
  final loading = ValueNotifier<int>(0);
  @override
  LoadState stateOf(String key) =>
      onDisk.contains(key) ? LoadState.here : LoadState.absent;

  /// The files that wait to be sent, by the name their message has for them.
  final waits = <String, File>{};

  @override
  File? waitingNow(String name) => waits[name];

  @override
  Future<File?> waiting(String name) async => waits[name];

  @override
  Future<File> localFile({
    required String chatId,
    required String key,
    int? size,
    LoadSort? sort,
  }) async {
    downloads += 1;
    if (fails) throw const ApiException('network', 'no road');
    onDisk.add(key);
    return File('/nowhere/$key');
  }

  @override
  Future<PickedMedia?> pickImage({required bool fromCamera, String? chatId}) async => picked;

  @override
  Future<Map<String, dynamic>> upload({
    required String chatId,
    required PickedMedia media,
    String? caption,
    void Function(double progress)? onProgress,
    Future<void>? givenUp,
    LoadSort? sort,
  }) async =>
      {'type': 'media', 'kind': 'image', 'key': 'k', 'size': media.size};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Everything a section is given, with nothing behind it that a test did not
/// put there.
SectionScope scopeWith({
  ChatRepository? repository,
  MediaService? media,
  String? selfName = 'Нозанин',
  String? selfEmail,
  String language = 'ru',
  FutureOr<void> Function()? onSignOut,
}) {
  final chats = repository ?? FakeRepository();
  final files = media ?? FakeMedia();
  return SectionScope(
    repository: chats,
    media: files,
    photos: PhotoStore(silentApi()),
    pages: const SakinaSectionPages(),
    tab: ValueNotifier('chats'),
    settings: FakeSettings(),
    network: PhoneNetwork.silent(NetworkKind.wifi),
    use: FakeUse(),
    alerts: NoAlerts(),
    voices: VoicePlayer(repository: chats, media: files),
    deviceId: 'device',
    selfName: selfName,
    selfEmail: selfEmail,
    language: language,
    onLanguageChanged: (_) async {},
    themeId: null,
    onThemeChanged: (_) async {},
    onTextSizeChanged: (_) async {},
    onSignOut: () async => onSignOut?.call(),
  );
}

/// Settings nobody has touched.
class FakeSettings extends ChangeNotifier implements SakinaSettings {
  @override
  AutoLoad get autoLoad => AutoLoad.voices;
  @override
  int? get monthLimit => null;
  @override
  DateTime? get bundleStart => null;
  @override
  int? get keepAtMost => SakinaSettings.keepAtFirst;
  @override
  bool knowsSite(String host) => false;
  @override
  bool get askedAboutAlerts => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A phone that has used nothing, on Wi-Fi.
class FakeUse extends ChangeNotifier implements DataUse {
  @override
  int of(LoadSort sort) => 0;
  @override
  int get words => 0;
  @override
  int get total => 0;
  @override
  int? get left => null;
  @override
  bool get near => false;
  @override
  bool get over => false;
  @override
  DateTime get since => DateTime(2026, 12);
  @override
  DateTime get until => DateTime(2027);
  @override
  bool mayLoadByItself(LoadSort sort) => sort == LoadSort.photos || sort == LoadSort.voice;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
