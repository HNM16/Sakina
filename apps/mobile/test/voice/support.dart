/// What the tests of voice messages stand on: the phone's microphone and
/// loudspeaker stood in for, and a small composer as the real one puts the row.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/layout.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/glass.dart';
import 'package:sakina/src/ui/notice.dart';
import 'package:sakina/src/ui/sections/chats/voice/voice_bubble.dart';
import 'package:sakina/src/ui/sections/chats/voice/voice_row.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/voice/voice_channel.dart';
import 'package:sakina/src/voice/voice_desk.dart';

import '../bench.dart';

/// The phone's side of 'sakina/voice'.
class Recorder {
  Recorder(this.tester) {
    _messenger.setMockMethodCallHandler(VoiceChannel.channel, _answer);
    VoiceDesk.clock = tester.binding.clock.now;
  }

  final WidgetTester tester;

  static TestDefaultBinaryMessenger get _messenger =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Whether the microphone may be used now, and what the system's question
  /// ends with.
  bool permitted = true;
  bool allows = true;

  /// The names of what was asked, in order.
  final asked = <String>[];

  /// The arguments of the last 'play' and of the last 'seek'.
  Map<Object?, Object?>? played;
  int? sought;

  /// Not finished: the phone is still starting the microphone.
  Completer<void>? starting;

  /// What the phone says it recorded; null: it does not say.
  int? recorded;

  /// What the phone says the length of a sound is; null: it cannot.
  int? length;

  /// The file that is being recorded into.
  String? path;

  int count(String name) => asked.where((n) => n == name).length;

  Future<Object?> _answer(MethodCall call) async {
    asked.add(call.method);
    final args = call.arguments as Map<Object?, Object?>?;
    switch (call.method) {
      case 'permission':
        return permitted;
      case 'askPermission':
        return permitted = allows;
      case 'start':
        await starting?.future;
        path = args!['path']! as String;
        File(path!).writeAsBytesSync(List.filled(2000, 7));
        return null;
      case 'throwAway':
        File(path!).deleteSync();
        return null;
      case 'stop':
        return recorded;
      case 'play':
        played = args;
        return length;
      case 'seek':
        sought = args!['ms']! as int;
        return null;
    }
    return null;
  }

  /// The phone tells the app something.
  Future<void> say(String method, [Map<String, Object?>? args]) async {
    await _messenger.handlePlatformMessage(
      VoiceChannel.channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
      (_) {},
    );
  }

  /// So loud, twenty times a second, for [time].
  Future<void> hears(double peak, Duration time) async {
    const step = Duration(milliseconds: 50);
    for (var done = Duration.zero; done < time; done += step) {
      await say('level', {'peak': peak});
      await tester.pump(step);
    }
  }

  void dispose() {
    _messenger.setMockMethodCallHandler(VoiceChannel.channel, null);
    VoiceDesk.clock = DateTime.now;
  }
}

/// A composer as the real one puts [VoiceRow] round its own row: a field and
/// the microphone on a bar, and above them whatever [above] is.
class TestComposer extends StatefulWidget {
  const TestComposer({
    super.key,
    required this.scope,
    required this.chatId,
    this.replyToSeq,
    this.messages = const [],
    this.sent,
    this.busy,
  });

  final SectionScope scope;
  final String chatId;
  final int? replyToSeq;

  /// Voice messages that stand over the composer.
  final List<Message> messages;
  final List<String>? sent;
  final List<bool>? busy;

  @override
  State<TestComposer> createState() => _TestComposerState();
}

class _TestComposerState extends State<TestComposer> {
  final _room = ValueNotifier<double>(0);

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final words = L10n.of(context).t('kit.message');
    final field = TextField(
      style: SakinaType.body.copyWith(color: palette.ink),
      decoration: InputDecoration(
        isDense: true,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        hintText: words,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      ),
    );
    return Scaffold(
      backgroundColor: palette.chat,
      body: Column(
        children: [
          Expanded(
            child: ListView(
              reverse: true,
              padding: const EdgeInsets.all(8),
              children: [
                for (final message in widget.messages.reversed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: voiceMessage(widget.scope, message),
                  ),
              ],
            ),
          ),
          SakinaFloor(room: _room),
          ColoredBox(
            // An iPhone has no bar: the pieces lie on what is under them.
            color: apple ? palette.chat : palette.bar,
            child: SafeArea(
              top: false,
              child: Padding(
                // As the composer sets it.
                padding: EdgeInsets.symmetric(
                  horizontal: apple ? 14 : 8,
                  vertical: 8,
                ),
                child: VoiceRow(
                  scope: widget.scope,
                  chatId: widget.chatId,
                  replyToSeq: widget.replyToSeq,
                  onSent: (id) => widget.sent?.add(id),
                  onBusy: (busy) => widget.busy?.add(busy),
                  resting: (context, microphone) => Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 4,
                    children: [
                      Expanded(
                        child: apple
                            ? SakinaGlass(
                                borderRadius: BorderRadius.circular(22),
                                child: field,
                              )
                            : DecoratedBox(
                                decoration: BoxDecoration(
                                  color: palette.fieldBar,
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(minHeight: 48),
                                  child: Center(heightFactor: 1, child: field),
                                ),
                              ),
                      ),
                      SakinaPlateScope(
                        plate: apple ? SakinaPlate.alone : null,
                        child: microphone,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A voice message as the conversation places it.
Widget voiceMessage(SectionScope scope, Message message) {
  final mine = message.senderId == scope.repository.selfId;
  return SakinaBubble(
    mine: mine,
    sound: true,
    child: VoiceBubble(
      scope: scope,
      message: message,
      mine: mine,
      stamp: SakinaStamp(time: '20:31', mine: mine),
    ),
  );
}

/// The app over the trial server, with the small composer as its page and the
/// phone's side of voice messages stood in for.
class Stage {
  Stage._(this.bench, this.phone, this.chat, this.words);

  final Bench bench;
  final Recorder phone;

  /// A chat with one person, where one may write.
  final String chat;
  final L10n words;

  final sent = <String>[];
  final busy = <bool>[];

  WidgetTester get tester => bench.tester;

  static Future<Stage> open(
    WidgetTester tester, {
    String language = 'ru',
    double text = 1,
    Size size = const Size(375, 780),
    TargetPlatform platform = TargetPlatform.android,
    bool night = false,
    bool show = true,
  }) async {
    final bench = await Bench.open(
      tester,
      language: language,
      text: text,
      size: size,
      platform: platform,
      night: night,
    );
    final phone = Recorder(tester);
    final chat = bench.scope.repository.chats.firstWhere((c) => c.kind == 'direct').id;
    final stage = Stage._(bench, phone, chat, L10n(Locale(language)));
    await bench.done(bench.scope.repository.openChat(chat));
    if (show) await stage.show();
    return stage;
  }

  Future<void> show({int? replyToSeq, List<Message> messages = const []}) => bench.show(
        TestComposer(
          scope: bench.scope,
          chatId: chat,
          replyToSeq: replyToSeq,
          messages: messages,
          sent: sent,
          busy: busy,
        ),
      );

  String t(String key) => words.t(key);

  Finder get row => find.byType(VoiceRow);
  Finder get mic => find.byTooltip(t('kit.record'));
  Finder button(String key) => find.byWidgetPredicate(
        (widget) => widget is SakinaPress && widget.label == t(key),
      );
  Finder get send => button('kit.send').last;
  Finder get stop => button('app.voice_stop').first;
  Finder get delete => button('conversations.delete').first;
  Finder get play => button('kit.play').first;

  /// Takes the finger away [after] it came down.
  Future<void> lift(TestGesture finger, {required Duration after}) =>
      finger.up(timeStamp: after);

  /// Puts a finger on the microphone, and lets the recording begin.
  Future<TestGesture> press() async {
    final finger = await tester.startGesture(tester.getCenter(mic));
    await tester.pump();
    await tester.pump();
    return finger;
  }

  /// Starts a recording hands-free: a press shorter than 700 ms.
  Future<void> handsFree() async {
    final finger = await press();
    await finger.up();
    await tester.pump(const Duration(milliseconds: 400));
  }

  /// Records [time] hands-free and stops it.
  Future<void> stopped(Duration time) async {
    await handsFree();
    await tester.pump(time - const Duration(milliseconds: 400));
    await tester.tap(stop);
    await bench.wait(const Duration(milliseconds: 500));
  }

  /// The voice messages of this person in the chat, oldest first.
  List<Message> get voices => [
        for (final m in bench.scope.repository.messagesFor(chat))
          if (m.isVoice && m.senderId == bench.scope.repository.selfId) m,
      ];

  Future<void> close() async {
    await bench.close();
    phone.dispose();
  }
}
