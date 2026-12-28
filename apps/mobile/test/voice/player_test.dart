/// The one player: where it goes on from, what starts by itself and what takes
/// that away, and when a message counts as heard.
///
/// The chat, the files and the phone's loudspeaker are stood in for.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/voice/voice_player.dart';

import 'support.dart';

class _Chats extends ChangeNotifier implements ChatRepository {
  final all = <Message>[];
  final heard = <String>{};

  @override
  String get selfId => 'me';
  @override
  String idNow(String chatId) => chatId;
  @override
  Future<List<Recording>> recordingsLeft() async => const [];
  @override
  Future<void> keepRecordings(List<Recording> now) async {}

  @override
  List<Message> messagesFor(String chatId) =>
      [for (final m in all) if (m.chatId == chatId) m];

  @override
  bool isHeard(Message voice) =>
      voice.senderId == selfId || heard.contains(voice.clientId);

  @override
  Future<void> markHeard(Message voice) async {
    if (heard.add(voice.clientId)) notifyListeners();
  }

  void changed() => notifyListeners();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Files implements MediaService {
  final here = <String>{};
  final loads = <String>[];

  /// When set, a load waits for it.
  Completer<void>? gate;
  bool fails = false;

  @override
  LoadState stateOf(String key) => here.contains(key) ? LoadState.here : LoadState.absent;

  @override
  Future<bool> isCached(String key) async => here.contains(key);

  @override
  Future<File> load(String key, {required LoadSort sort, int? bytes}) async {
    loads.add(key);
    await gate?.future;
    if (fails) throw const FileSystemException('no');
    here.add(key);
    return File(key);
  }

  @override
  File? waitingNow(String name) => null;

  @override
  Future<File?> waiting(String name) async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Message _message(String id, {String from = 'ocha', String type = 'voice', int seconds = 10}) =>
    Message(
      clientId: id,
      chatId: 'chat',
      senderId: from,
      createdAt: DateTime(2026, 12, 27, 20, 31),
      payload: {'type': type, 'key': 'key-$id', 'duration_ms': seconds * 1000},
    );

class _Stage {
  _Stage(this.tester) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => Directory.systemTemp.path,
    );
    phone = Recorder(tester);
    player = VoicePlayer(repository: chats, media: files);
  }

  final WidgetTester tester;
  final chats = _Chats();
  final files = _Files();
  late final Recorder phone;
  late final VoicePlayer player;

  /// A message that is on the phone already.
  Message add(String id, {String from = 'ocha', String type = 'voice', bool onPhone = true}) {
    final message = _message(id, from: from, type: type);
    chats.all.add(message);
    if (onPhone) files.here.add('key-$id');
    return message;
  }

  Future<void> play(Message message) async {
    await player.toggle(message);
    await tester.pump();
  }

  int get session => phone.played!['id']! as int;

  /// The phone plays from [from] to [to], a tenth of a second at a time.
  Future<void> sounds(int from, int to) async {
    for (var ms = from + 100; ms <= to; ms += 100) {
      await phone.say('position', {'id': session, 'ms': ms});
    }
  }

  /// It comes to its end, and the time it takes for the next to start.
  Future<void> ends({Duration after = const Duration(milliseconds: 400)}) async {
    await sounds(player.now!.position.inMilliseconds, player.now!.length.inMilliseconds);
    await phone.say('finished', {'id': session});
    await tester.pump(after);
    await tester.pump();
  }

  void dispose() {
    player.dispose();
    phone.dispose();
  }
}

void main() {
  testWidgets('it goes on from the same second when one comes back', (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one');
    final two = stage.add('two', from: 'me');
    await stage.play(one);
    await stage.sounds(0, 4000);
    await stage.play(two);
    await stage.sounds(0, 1000);
    expect(stage.player.placeOf(one), 4000);

    await stage.play(one);
    expect(stage.phone.played!['ms'], 4000);
    // Paused and taken up again.
    await stage.sounds(4000, 6000);
    await stage.play(one);
    expect(stage.player.now!.playing, isFalse);
    await stage.play(one);
    expect(stage.phone.played!['ms'], 6000);
    stage.dispose();
  });

  testWidgets('the very next voice of the same person starts by itself after 400 ms',
      (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one');
    stage.add('two');
    await stage.play(one);
    await stage.ends(after: const Duration(milliseconds: 399));
    expect(stage.phone.count('play'), 1);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump();
    expect(stage.player.now!.id, 'two');
    expect(stage.phone.count('play'), 2);
    stage.dispose();
  });

  // Each of the five, missing alone.
  for (final (name, arrange) in <(String, void Function(_Stage))>[
    ('it is not the very next: a message of anybody stands between', (s) {
      s
        ..add('x', from: 'bobo', type: 'text')
        ..add('two');
    }),
    ('it is not a voice: a photo stops the run', (s) {
      s
        ..add('x', type: 'media')
        ..add('two');
    }),
    ('it is from somebody else', (s) => s.add('two', from: 'bobo')),
    ('it has been heard', (s) {
      s.add('two');
      s.chats.heard.add('two');
    }),
    ('it is not on the phone yet', (s) => s.add('two', onPhone: false)),
  ]) {
    testWidgets('nothing starts by itself when $name', (tester) async {
      final stage = _Stage(tester);
      final one = stage.add('one');
      arrange(stage);
      await stage.play(one);
      await stage.ends(after: const Duration(seconds: 2));
      expect(stage.phone.count('play'), 1);
      expect(stage.player.now, isNull);
      stage.dispose();
    });
  }

  for (final (name, does) in <(String, Future<void> Function(_Stage, Message))>[
    ('touches anything', (s, one) async => s.player.touched()),
    ('pauses', (s, one) => s.player.pause()),
    ('leaves the chat', (s, one) async => s.player.chatLeft('chat')),
    ('plays another', (s, one) => s.player.toggle(one)),
    ('records', (s, one) => s.player.desk.begin('chat', held: false)),
  ]) {
    testWidgets('a start that waits is taken away when the person $name', (tester) async {
      final stage = _Stage(tester);
      final one = stage.add('one');
      stage.add('two');
      await stage.play(one);
      await stage.ends(after: const Duration(milliseconds: 200));
      await does(stage, one);
      await tester.pump(const Duration(seconds: 2));
      expect(
        [for (var i = 0; i < stage.phone.count('play'); i++) i],
        hasLength(name == 'plays another' ? 2 : 1),
      );
      expect(stage.player.now?.id, isNot('two'));
      await stage.player.desk.finish();
      stage.dispose();
    });
  }

  testWidgets('it is heard when three quarters of it have sounded, wherever in it',
      (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one');
    await stage.play(one);
    expect(stage.chats.heard, isEmpty, reason: 'a start is not listening');
    await stage.sounds(0, 7400);
    expect(stage.chats.heard, isEmpty);
    await stage.sounds(7400, 7500);
    expect(stage.chats.heard, {'one'});
    stage.dispose();
  });

  testWidgets('moving to the end is not listening', (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one');
    await stage.play(one);
    await stage.player.seek(.9);
    await stage.sounds(9000, 10000);
    await stage.phone.say('finished', {'id': stage.session});
    await tester.pump(const Duration(seconds: 1));
    expect(stage.chats.heard, isEmpty);

    // The same stretch over and over is not more of it.
    for (var i = 0; i < 9; i++) {
      stage.player.moveTo(one, 0);
      await stage.play(one);
      await stage.sounds(0, 1000);
      await stage.player.pause();
    }
    expect(stage.chats.heard, isEmpty);
    stage.dispose();
  });

  testWidgets('a word from the phone that comes after a move is not a stretch listened to',
      (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one');
    await stage.play(one);
    await stage.sounds(0, 1000);
    await stage.player.seek(.9);
    // It was said before the move and arrives after it.
    await stage.phone.say('position', {'id': stage.session, 'ms': 1100});
    await stage.sounds(9000, 10000);
    expect(stage.chats.heard, isEmpty);
    stage.dispose();
  });

  testWidgets('leaving the chat stops it, and it keeps its place', (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one');
    await stage.play(one);
    await stage.sounds(0, 3000);
    stage.player.chatLeft('another');
    expect(stage.player.now!.playing, isTrue);
    stage.player.chatLeft('chat');
    await tester.pump();
    expect(stage.player.now, isNull);
    expect(stage.phone.count('stopPlaying'), 1);
    expect(stage.player.placeOf(one), 3000);
    stage.dispose();
  });

  testWidgets('what the phone stops is paused where it stood: a call, headphones taken out',
      (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one');
    stage.add('two');
    await stage.play(one);
    await stage.sounds(0, 3000);
    await stage.phone.say('paused', {'id': stage.session, 'ms': 3050});
    expect(stage.player.now!.playing, isFalse);
    expect(stage.player.placeOf(one), 3050);
    await tester.pump(const Duration(seconds: 2));
    expect(stage.phone.count('play'), 1);
    stage.dispose();
  });

  testWidgets('one that is not here is brought first, and a second press stops that',
      (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one', onPhone: false);
    stage.files.gate = Completer<void>();
    unawaited(stage.player.toggle(one));
    await tester.pump();
    expect(stage.player.now!.loading, isTrue);
    unawaited(stage.player.toggle(one));
    await tester.pump();
    stage.files.gate!.complete();
    await tester.pump();
    expect(stage.player.now!.loading, isFalse);
    expect(stage.phone.count('play'), 0);

    await stage.play(one);
    expect(stage.phone.count('play'), 1);
    stage.dispose();
  });

  testWidgets('one that does not come says so, and a press tries again', (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one', onPhone: false);
    stage.files.fails = true;
    await stage.play(one);
    expect(stage.player.now!.failed, isTrue);
    stage.files.fails = false;
    await stage.play(one);
    expect(stage.player.now!.failed, isFalse);
    expect(stage.player.now!.playing, isTrue);
    stage.dispose();
  });

  testWidgets('a message that is deleted stops', (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one');
    await stage.play(one);
    stage.chats.all[0] = Message(
      clientId: 'one',
      chatId: 'chat',
      senderId: 'ocha',
      createdAt: one.createdAt,
      payload: const {},
      deleted: true,
    );
    stage.chats.changed();
    await tester.pump();
    expect(stage.player.now, isNull);
    expect(stage.phone.count('stopPlaying'), 1);
    stage.dispose();
  });

  testWidgets('what the phone says of an earlier sound is not heard', (tester) async {
    final stage = _Stage(tester);
    final one = stage.add('one');
    final two = stage.add('two', from: 'bobo');
    await stage.play(one);
    final first = stage.session;
    await stage.play(two);
    await stage.phone.say('position', {'id': first, 'ms': 9000});
    await stage.phone.say('finished', {'id': first});
    expect(stage.player.now!.id, 'two');
    expect(stage.player.now!.position, Duration.zero);
    expect(stage.player.now!.playing, isTrue);
    stage.dispose();
  });
}
