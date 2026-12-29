// What the tests of writing and sending stand on: the app over the trial
// server (test/bench.dart), and a chat page that holds the composer over the
// messages, as the conversation page does.
import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/demo/demo_pictures.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/sections/chats/conversation/links.dart';
import 'package:sakina/src/ui/sections/chats/conversation/message_facts.dart';
import 'package:sakina/src/ui/sections/chats/conversation/message_row.dart';
import 'package:sakina/src/ui/sections/chats/write/composer.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/when.dart';

// Only a test stands in for the phone's video.
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import '../bench.dart';

/// The chat called [name].
String chatNamed(Bench bench, String name) => bench.scope.repository.chats
    .firstWhere((chat) =>
        chat.title == name ||
        chat.title == null &&
            chat.members.any((member) =>
                member.id != bench.scope.repository.selfId && member.displayName == name))
    .id;

/// A chat as far as the composer and the bubbles make it.
class Talk extends StatefulWidget {
  const Talk({
    super.key,
    required this.scope,
    required this.chatId,
    this.covered = false,
    this.arrived,
  });

  final SectionScope scope;
  final String chatId;
  final bool covered;
  final PickedMedia? arrived;

  @override
  State<Talk> createState() => TalkState();
}

class TalkState extends State<Talk> {
  Message? replyTo;
  Message? editing;
  final sent = <String>[];

  void reply(Message message) => setState(() {
        replyTo = message;
        editing = null;
      });

  void change(Message message) => setState(() {
        editing = message;
        replyTo = null;
      });

  @override
  void initState() {
    super.initState();
    widget.scope.repository.openChat(widget.chatId);
  }

  @override
  Widget build(BuildContext context) {
    final repository = widget.scope.repository;
    return SakinaPage.fixed(
      title: const SakinaTitle('Чат'),
      ground: SakinaGround.chat,
      body: ListenableBuilder(
        listenable: repository,
        builder: (context, _) {
          final messages = repository.messagesFor(widget.chatId).reversed.toList();
          final covered = MediaQuery.paddingOf(context);
          return ListView.builder(
            reverse: true,
            padding: EdgeInsets.only(top: covered.top + 8, bottom: covered.bottom + 8),
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final message = messages[index];
              final mine = message.senderId == repository.selfId;
              return _InItsRow(
                key: ValueKey(message.clientId),
                scope: widget.scope,
                message: message,
                covered: widget.covered,
                tick: !mine
                    ? null
                    : message.state == MessageState.pending
                        ? TickState.sending
                        : TickState.sent,
              );
            },
          );
        },
      ),
      foot: Composer(
        scope: widget.scope,
        chatId: widget.chatId,
        replyTo: replyTo,
        editing: editing,
        onLeaveReply: () => setState(() => replyTo = null),
        onLeaveEditing: () => setState(() => editing = null),
        onSent: sent.add,
        arrived: widget.arrived,
      ),
    );
  }
}

/// Opens [chat] on the bench.
Future<TalkState> talk(Bench bench, String chat, {bool covered = false, PickedMedia? arrived}) async {
  await bench.show(Talk(
    scope: bench.scope,
    chatId: chatNamed(bench, chat),
    covered: covered,
    arrived: arrived,
  ));
  return bench.tester.state<TalkState>(find.byType(Talk, skipOffstage: false));
}

/// A picture of [width] by [height] on the disk, as the gallery hands one over,
/// of at least [weight] bytes.
Future<PickedMedia> picture(
  WidgetTester tester, {
  String name = 'акс.png',
  int width = 480,
  int height = 360,
  int weight = 0,
}) async {
  final file = (await tester.runAsync(() async {
    final folder = await Directory.systemTemp.createTemp('sakina_write_');
    addTearDown(() => folder.delete(recursive: true));
    var bytes = await demoDrawing('non', width, height);
    if (weight > bytes.length) bytes = Uint8List(weight)..setAll(0, bytes);
    return File('${folder.path}/$name').writeAsBytes(bytes);
  }))!;
  return PickedMedia(
    file: file,
    name: name,
    mime: MediaService.mimeFor(name),
    size: file.lengthSync(),
    width: width,
    height: height,
  );
}

/// The phone answers as on a bench, and makes a smaller picture of [weight]
/// bytes.
void smallerIs(Bench bench, int weight) {
  const channel = MethodChannel('sakina/phone');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'about') return {'name': 'Redmi A3'};
    bench.phone.add(call);
    final asked = call.arguments as Map<Object?, Object?>?;
    if (call.method == 'measure') return {'width': 480, 'height': 360};
    if (call.method == 'openFile') return true;
    if (call.method == 'smallerPicture') {
      final from = File(asked!['path']! as String);
      final to = File('${from.path}.small.jpg');
      final bytes = from.readAsBytesSync();
      to.writeAsBytesSync(bytes.length > weight ? bytes.sublist(0, weight) : bytes);
      return {'path': to.path, 'width': 480, 'height': 360};
    }
    return null;
  });
}

/// The size a file of [bytes] is written as.
String written(int bytes, [String language = 'ru']) =>
    sizeWords(L10n(Locale(language)), bytes);

/// A message as a chat shows it. Nothing here opens anything.
class _InItsRow extends StatelessWidget implements RowHost {
  const _InItsRow({
    super.key,
    required this.scope,
    required this.message,
    required this.covered,
    this.tick,
  });

  @override
  final SectionScope scope;
  final Message message;
  final bool covered;
  final TickState? tick;

  @override
  Widget build(BuildContext context) => MessageRow(
        host: this,
        facts: RowFacts(
          message: message,
          mine: message.senderId == scope.repository.selfId,
          tick: tick,
          covered: covered,
        ),
      );

  @override
  void openMenu(BuildContext pressed, RowFacts facts) {}
  @override
  void act(MessageAct act, Message message) {}
  @override
  void openPerson(String userId) {}
  @override
  void openLinkOf(FoundLink link) {}
  @override
  void goTo(int seq) {}
}

/// Messages one over another, each in its bubble: for what the chats of the
/// trial server do not hold.
Future<void> shelf(Bench bench, List<Message> messages, {bool covered = false}) => bench.show(
      SakinaPage.fixed(
        title: const SakinaTitle('Чат'),
        ground: SakinaGround.chat,
        body: Builder(
          builder: (context) => ListView(
            padding: MediaQuery.paddingOf(context) + const EdgeInsets.symmetric(vertical: 8),
            children: [
              for (final message in messages)
                _InItsRow(scope: bench.scope, message: message, covered: covered),
            ],
          ),
        ),
      ),
    );

/// A message of [kind] from somebody else, that names a file.
Message attachment(
  Bench bench,
  String kind, {
  String? key,
  String? here,
  String? name,
  int size = 4096,
  int? width,
  int? height,
  int? durationMs,
  String? caption,
  MessageState state = MessageState.sent,
}) {
  final chat = chatNamed(bench, 'Оча');
  final ext = switch (kind) { 'image' => 'png', 'video' => 'mp4', _ => 'pdf' };
  return Message(
    clientId: '$kind-${key ?? here}',
    chatId: chat,
    senderId: here != null ? bench.scope.repository.selfId : 'somebody',
    seq: here != null ? null : 900,
    state: state,
    createdAt: DateTime(2026, 12, 27, 12, 40),
    payload: {
      'type': 'media',
      'kind': kind,
      if (key != null) 'key': key,
      if (here != null) Message.hereField: here,
      'name': name ?? 'ҳуҷҷат.$ext',
      'mime': MediaService.mimeFor('a.$ext'),
      'size': size,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (durationMs != null) 'duration_ms': durationMs,
      if (caption != null) 'caption': caption,
    },
  );
}

/// Waits until [finder] finds something, for ten seconds at most.
Future<void> until(Bench bench, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await bench.wait(const Duration(milliseconds: 100));
  }
}

/// A phone that plays any file: 34 seconds, 640 by 360.
class FakeVideo extends VideoPlayerPlatform {
  bool playing = false;
  bool disposed = false;
  final _events = StreamController<VideoEvent>();

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    _events.add(VideoEvent(
      eventType: VideoEventType.initialized,
      duration: const Duration(seconds: 34),
      size: const Size(640, 360),
    ));
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => _events.stream;

  @override
  Future<void> play(int playerId) async => playing = true;

  @override
  Future<void> pause(int playerId) async => playing = false;

  @override
  Future<void> dispose(int playerId) async => disposed = true;

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox.expand();
}
