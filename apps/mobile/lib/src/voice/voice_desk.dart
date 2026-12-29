/// Recordings: the one that is being made, those that wait to be listened to
/// and sent, and the one that was just thrown away.
///
/// It belongs to the app and not to a page, so that a recording outlives the
/// chat it was made in. What waits to be sent outlives the app too: it is
/// written down with the drafts, and is there again when the app starts.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../chat_repository.dart';
import '../motion.dart';
import '../over.dart';
import '../phone.dart';
import 'voice_channel.dart';

/// What came of asking for a recording.
enum VoiceStart {
  started,

  /// The system asked for the microphone and was given it. The press that
  /// asked records nothing.
  asked,

  /// The microphone may not be used.
  refused,

  /// Something is being recorded already.
  busy,

  /// The phone could not record.
  failed,
}

/// The recording that is being made.
class LiveRecording {
  LiveRecording._(this.chatId, this.file, this.started, {required this.held})
      : _lastLoud = started;

  final String chatId;
  final File file;

  /// When the microphone began to listen; until it does, when it was asked to.
  DateTime started;

  /// A finger is on the microphone. False: it records hands-free.
  bool held;

  /// How loud it was, 0 to 31, about twenty times a second.
  final levels = <int>[];

  /// Counts the levels that came, for whoever draws them.
  final heard = ValueNotifier<int>(0);

  /// How long it has been recording, in whole seconds.
  final seconds = ValueNotifier<int>(0);

  /// Nothing has been heard for [VoiceDesk.silence].
  final silent = ValueNotifier<bool>(false);

  DateTime _lastLoud;
  late final Future<bool> _ready;
}

/// A recording that is over and not sent.
class VoiceNote {
  VoiceNote._(this.chatId, this.file, this.durationMs, this.loudness, this.at);

  final String chatId;
  final File file;
  final int durationMs;

  /// As [LiveRecording.levels].
  final List<int> loudness;

  /// When it was over.
  final DateTime at;

  /// What the player knows it by.
  String get id => p.basename(file.path);
}

class VoiceDesk extends ChangeNotifier with QuietOnceOver, WidgetsBindingObserver {
  VoiceDesk({
    required this.repository,
    required this.beforeRecording,
    required this.gone,
  }) : _run = 'r${clock().microsecondsSinceEpoch}-${Random().nextInt(1 << 20)}' {
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  final ChatRepository repository;

  /// Nothing may be heard while something is recorded.
  final Future<void> Function() beforeRecording;

  /// A note with this id is sent or thrown away.
  final void Function(String id) gone;

  /// The time, in one place so that a test can move it.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  static DateTime time() => clock();

  /// Less than this is nothing and is not sent.
  static const shortest = Duration(milliseconds: 500);

  /// A finger taken from the microphone sooner than this leaves it recording
  /// hands-free.
  static const holdFor = Duration(milliseconds: 700);

  /// What is thrown away can be brought back when it is longer than this.
  static const worthKeeping = Duration(seconds: 3);

  /// So long without a sound, and the row says that nothing is heard.
  static const silence = Duration(seconds: 3);

  /// The longest recording. At the end of it it stops, and waits to be sent.
  static const longest = Duration(minutes: 30);

  /// A level under this is no sound at all: about 42 dB under the loudest.
  static const quietUnder = 5;

  /// The loudest of a moment, 0 to 1 as the phone gives it, on the scale of 0
  /// to 31 that a message carries. By what an ear makes of it: the bottom of
  /// the scale is 50 dB under the loudest.
  static int loudnessOf(double peak) {
    if (peak <= 0) return 0;
    final decibels = 20 * log(peak) / ln10;
    return ((decibels + 50) / 50 * 31).round().clamp(0, 31);
  }

  final String _run;
  var _count = 0;

  LiveRecording? _live;
  LiveRecording? get live => _live;

  /// The one that has stopped and is not yet waiting, so that the row does not
  /// go back to rest for that moment.
  LiveRecording? get closing => _closing;
  LiveRecording? _closing;

  /// The recordings that wait in their chats, the newest last.
  final _waiting = <VoiceNote>[];

  /// The recording that waits in this chat.
  VoiceNote? barOf(String chatId) =>
      _waiting.where((note) => sameChat(note.chatId, chatId)).lastOrNull;

  /// Two names of one chat: a page may have been opened before the server made
  /// the chat.
  bool sameChat(String one, String other) =>
      one == other || repository.idNow(one) == repository.idNow(other);

  VoiceNote? _thrown;
  Timer? _forget;
  Timer? _ticking;
  Future<void> _stopping = Future.value();
  var _asking = false;
  var _disposed = false;

  Directory? _folderCache;

  Future<Directory> _folder() async {
    final known = _folderCache;
    if (known != null) return known;
    final base = await getApplicationSupportDirectory();
    final folder = Directory(p.join(base.path, 'recordings'))
      ..createSync(recursive: true);
    await Phone.keepOutOfBackups(folder.path);
    return _folderCache = folder;
  }

  /// Takes up what waited when the app was closed, and removes the rest.
  Future<void> _open() async {
    try {
      final folder = await _folder();
      final left = await repository.recordingsLeft();
      if (_disposed) return;
      final here = {
        for (final entry in folder.listSync())
          if (entry is File) p.basename(entry.path): entry,
      };
      final notes = [
        for (final one in left)
          if (here.remove(one.file) case final file?)
            VoiceNote._(one.chatId, file, one.durationMs, one.loudness, one.at),
      ];
      for (final MapEntry(key: name, value: file) in here.entries) {
        if (!name.startsWith(_run)) _delete(file);
      }
      if (left.isEmpty) return;
      _waiting.insertAll(0, notes);
      _tell();
    } catch (err) {
      debugPrint('old recordings stayed (${err.runtimeType})');
    }
  }

  /// Says what waits, here and to the list of chats, which writes it down.
  void _tell() {
    if (_disposed) return;
    notifyListeners();
    unawaited(repository.keepRecordings([
      for (final note in _waiting)
        Recording(
          chatId: note.chatId,
          file: note.id,
          durationMs: note.durationMs,
          loudness: note.loudness,
          at: note.at,
        ),
    ]));
  }

  static void _delete(File file) {
    try {
      if (file.existsSync()) file.deleteSync();
    } on FileSystemException catch (err) {
      debugPrint('a recording stayed (${err.runtimeType})');
    }
  }

  // ------------------------------------------------------------- recording

  /// Asks for a recording in this chat. [held]: a finger is on the microphone.
  Future<VoiceStart> begin(String chatId, {required bool held}) async {
    if (_live != null || _asking || _disposed) return VoiceStart.busy;
    _asking = true;
    try {
      if (!await VoiceChannel.permitted()) {
        return await VoiceChannel.ask() ? VoiceStart.asked : VoiceStart.refused;
      }
      final folder = await _folder();
      await beforeRecording();
      await _stopping;
      if (_disposed) return VoiceStart.busy;
      final file = File(p.join(folder.path, '$_run-${_count++}.m4a'));
      final live = LiveRecording._(chatId, file, clock(), held: held);
      _live = live;
      final ready = live._ready = VoiceChannel.start(file.path).then(
        (_) {
          // A phone may take a second over it, and there is nothing of that
          // second in the file.
          live.started = live._lastLoud = clock();
          return true;
        },
        onError: (Object err) {
          debugPrint('the microphone did not start (${err.runtimeType})');
          return false;
        },
      );
      _ticking = Timer.periodic(SakinaMotion.quick, (_) => _tick());
      notifyListeners();
      if (await ready) return VoiceStart.started;
      if (identical(_live, live)) _drop();
      _delete(file);
      return VoiceStart.failed;
    } catch (err) {
      debugPrint('no recording (${err.runtimeType})');
      return VoiceStart.failed;
    } finally {
      _asking = false;
    }
  }

  /// The finger went up, and it goes on.
  void lock() {
    final live = _live;
    if (live == null || !live.held) return;
    live.held = false;
    notifyListeners();
  }

  /// The phone heard so much.
  void level(double peak) {
    final live = _live;
    if (live == null) return;
    final loudness = loudnessOf(peak);
    live.levels.add(loudness);
    if (loudness >= quietUnder) {
      live
        .._lastLoud = clock()
        ..silent.value = false;
    }
    live.heard.value++;
  }

  void _tick() {
    final live = _live;
    if (live == null) return;
    final now = clock();
    final elapsed = now.difference(live.started);
    live.seconds.value = elapsed.inSeconds;
    live.silent.value = now.difference(live._lastLoud) >= silence;
    if (elapsed >= longest) unawaited(keep());
  }

  void _drop() {
    _ticking?.cancel();
    _ticking = null;
    _live = null;
    notifyListeners();
  }

  /// Ends the recording. Null: there was none, or nothing worth a message.
  Future<VoiceNote?> finish() {
    final live = _live;
    if (live == null) return Future.value();
    final now = clock();
    _drop();
    final ended = _end(live, now);
    _stopping = ended.then<void>((_) {}, onError: (Object _) {});
    return ended;
  }

  Future<VoiceNote?> _end(LiveRecording live, DateTime at) async {
    if (!await live._ready) return null;
    final elapsed = at.difference(live.started);
    try {
      if (elapsed < shortest) {
        await VoiceChannel.throwAway();
        _delete(live.file);
        return null;
      }
      final measured = await VoiceChannel.stop();
      if (!live.file.existsSync() || live.file.lengthSync() == 0) return null;
      if (measured != null && measured > 0 && measured < shortest.inMilliseconds) {
        _delete(live.file);
        return null;
      }
      return VoiceNote._(
        live.chatId,
        live.file,
        measured == null || measured <= 0 ? elapsed.inMilliseconds : measured,
        List.unmodifiable(live.levels),
        at,
      );
    } catch (err) {
      debugPrint('a recording was not ended (${err.runtimeType})');
      _delete(live.file);
      return null;
    }
  }

  /// Ends the recording and leaves it waiting in its chat.
  Future<void> keep() async {
    final live = _live;
    if (live == null) return;
    _closing = live;
    final note = await finish();
    if (identical(_closing, live)) _closing = null;
    if (note != null) {
      _wait(note);
    } else if (!_disposed) {
      notifyListeners();
    }
  }

  void _wait(VoiceNote note) {
    if (_disposed) return _delete(note.file);
    _waiting.add(note);
    _tell();
  }

  // ---------------------------------------------------------------- after it

  bool _take(VoiceNote note) {
    if (!_waiting.remove(note)) return false;
    notifyListeners();
    return true;
  }

  /// Sends [note]. The clientId of the message, or null when it did not go to
  /// the store: the recording then waits as before.
  Future<String?> send(VoiceNote note, {int? replyToSeq}) async {
    gone(note.id);
    final waited = _take(note);
    try {
      final id = await repository.sendVoice(
        note.chatId,
        file: note.file,
        durationMs: note.durationMs,
        loudness: note.loudness,
        replyToSeq: replyToSeq,
      );
      // Until now it was written down as waiting.
      if (waited) _tell();
      _delete(note.file);
      return id;
    } catch (err) {
      debugPrint('a voice message was not written down (${err.runtimeType})');
      if (note.file.existsSync()) _wait(note);
      return null;
    }
  }

  /// Throws [note] away. True when it can be brought back, for [keepFor].
  bool throwAway(VoiceNote note, {required Duration keepFor}) {
    gone(note.id);
    if (_take(note)) _tell();
    if (note.durationMs <= worthKeeping.inMilliseconds) {
      _delete(note.file);
      return false;
    }
    _forgetThrown();
    _thrown = note;
    _forget = Timer(keepFor, _forgetThrown);
    return true;
  }

  void _forgetThrown() {
    _forget?.cancel();
    _forget = null;
    final thrown = _thrown;
    _thrown = null;
    if (thrown != null) _delete(thrown.file);
  }

  /// What was thrown away waits in its chat again. What is being recorded there
  /// meanwhile is ended first and waits behind it.
  Future<void> bringBack(VoiceNote note) async {
    if (!identical(_thrown, note)) return;
    _forget?.cancel();
    _forget = null;
    _thrown = null;
    final live = _live;
    if (live != null && sameChat(live.chatId, note.chatId)) await keep();
    _wait(note);
  }

  // ---------------------------------------------------------------- the phone

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
      unawaited(keep());
    }
  }

  /// The person has signed out: nothing of theirs stays.
  void forgetAll() {
    for (final note in _waiting) {
      _delete(note.file);
    }
    _waiting.clear();
    _tell();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _forgetThrown();
    final live = _live;
    _ticking?.cancel();
    _live = null;
    if (live != null) {
      unawaited(VoiceChannel.throwAway().then<void>((_) {}, onError: (Object _) {}));
      _delete(live.file);
    }
    super.dispose();
  }
}
