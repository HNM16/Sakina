import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../chat_repository.dart';
import '../media_service.dart';
import '../models.dart';
import '../over.dart';
import '../settings.dart';
import 'voice_channel.dart';
import 'voice_desk.dart';

/// The one player of voice messages in the whole app, and with it the
/// recordings of this phone, see [desk].
///
/// It goes on from the same second when one comes back to a message. When a
/// message has played to its end, the next one starts by itself only if it is
/// the very next message of the chat, a voice, from the same person, not yet
/// heard and already on the phone. Whatever the person does meanwhile takes
/// that start away.
///
/// [notifyListeners] says that something else plays, or plays no longer. How
/// far it has got is said by [ticks], twenty times a second, so that only what
/// draws it has to hear that.
class VoicePlayer extends ChangeNotifier with QuietOnceOver, WidgetsBindingObserver {
  VoicePlayer({required this.repository, required this.media}) {
    desk = VoiceDesk(
      repository: repository,
      beforeRecording: pause,
      gone: _forget,
    );
    VoiceChannel.channel.setMethodCallHandler(_heard);
    repository.addListener(_onRepository);
    WidgetsBinding.instance.addObserver(this);
  }

  final ChatRepository repository;
  final MediaService media;

  /// What is being recorded and what waits to be sent.
  late final VoiceDesk desk;

  /// Between a message that played to its end and the next one.
  static const beforeNext = Duration(milliseconds: 400);

  /// A message is heard when this much of it has sounded, wherever in it.
  static const heardShare = .75;

  /// A tenth of a second, as which what has sounded is counted.
  static const _slice = 100;

  /// Between two words from the phone, more than this is a move and not
  /// playing.
  static const _longestStep = 1500;

  _Sound? _sound;
  Timer? _next;
  var _request = 0;
  var _session = 0;
  var _disposed = false;

  final _places = <(String?, String), int>{};
  final _sounded = <(String?, String), Set<int>>{};

  final _ticks = _Ticks();

  /// Heard when the place in what plays has changed.
  Listenable get ticks => _ticks;

  VoiceNow? get now {
    final sound = _sound;
    if (sound == null) return null;
    return VoiceNow(
      id: sound.id,
      chatId: sound.chatId,
      playing: sound.playing,
      loading: sound.loading,
      failed: sound.failed,
      position: Duration(milliseconds: sound.positionMs),
      length: Duration(milliseconds: sound.lengthMs),
    );
  }

  bool _is(String? chatId, String id) =>
      _sound?.id == id && _sound?.chatId == chatId;

  /// Where in [message] it stands, in milliseconds: 0 for one not begun.
  int placeOf(Message message) => _is(message.chatId, message.clientId)
      ? _sound!.positionMs
      : _places[(message.chatId, message.clientId)] ?? 0;

  /// Plays [message], or pauses it when it plays. One that is not on the phone
  /// is fetched first.
  Future<void> toggle(Message message) async {
    if (desk.live != null) return;
    if (_is(message.chatId, message.clientId)) {
      // As it is now: one that was waiting may have gone meanwhile.
      final sound = _sound!..message = message;
      // A second press on one that is on its way takes the start away.
      if (sound.loading || sound.playing) return pause();
      _next?.cancel();
      return _start(sound);
    }
    await _leave();
    final sound = _sound = _Sound(
      message.clientId,
      message.chatId,
      message.durationMs ?? 0,
      message: message,
    )..positionMs = _places[(message.chatId, message.clientId)] ?? 0;
    return _start(sound);
  }

  /// A recording of this phone's own, by its [VoiceNote.id].
  Future<void> playFile(String id, File file, {required int durationMs}) async {
    if (desk.live != null) return;
    if (_is(null, id)) {
      if (_sound!.playing) return pause();
      return _start(_sound!);
    }
    await _leave();
    final sound = _sound = _Sound(id, null, durationMs, file: file)
      ..positionMs = _places[(null, id)] ?? 0;
    return _start(sound);
  }

  /// Moves [message] to [share] of its length, without starting it.
  void moveTo(Message message, double share) {
    if (_is(message.chatId, message.clientId)) {
      unawaited(seek(share));
      return;
    }
    final length = message.durationMs ?? 0;
    _places[(message.chatId, message.clientId)] =
        (share.clamp(0.0, 1.0) * length).round();
    _ticks.say();
  }

  /// Moves what is current.
  Future<void> seek(double share) async {
    final sound = _sound;
    if (sound == null) return;
    final ms = (share.clamp(0.0, 1.0) * sound.lengthMs).round();
    sound
      ..positionMs = ms
      ..last = ms;
    _places[sound.key] = ms;
    _ticks.say();
    if (sound.playing) await _say(() => VoiceChannel.seek(ms));
  }

  Future<void> pause() async {
    _next?.cancel();
    final sound = _sound;
    if (sound == null) return;
    if (sound.loading) {
      _request++;
      sound.loading = false;
      notifyListeners();
    }
    if (!sound.playing) return;
    sound.playing = false;
    _places[sound.key] = sound.positionMs;
    notifyListeners();
    await _say(VoiceChannel.pause);
  }

  /// The person did something: a voice that waits to start does not start.
  void touched() {
    _next?.cancel();
    final sound = _sound;
    if (sound == null || !sound.loading) return;
    _request++;
    sound.loading = false;
    notifyListeners();
  }

  /// The chat was left: nothing of it goes on.
  void chatLeft(String chatId) {
    _next?.cancel();
    if (_sound?.chatId == chatId) unawaited(_leave(say: true));
  }

  // ------------------------------------------------------------------ inside

  Future<void> _leave({bool say = false}) async {
    _next?.cancel();
    _request++;
    final sound = _sound;
    if (sound == null) return;
    if (sound.playing) _places[sound.key] = sound.positionMs;
    final sounded = sound.playing;
    _sound = null;
    if (say) notifyListeners();
    if (sounded) await _say(VoiceChannel.stopPlaying);
  }

  void _forget(String id) {
    if (_is(null, id)) unawaited(_leave(say: true));
    _places.remove((null, id));
  }

  Future<File?> _fileOf(Message message) async {
    if (message.here case final String name) {
      final waiting = await media.waiting(name);
      if (waiting != null) return waiting;
    }
    final key = message.mediaKey;
    if (key == null || !await media.isCached(key)) return null;
    return media.load(key, sort: LoadSort.voice, bytes: message.mediaSize);
  }

  Future<void> _start(_Sound sound) async {
    final request = ++_request;
    var file = sound.file;
    final message = sound.message;
    if (message != null) {
      try {
        file = await _fileOf(message);
        if (request != _request) return;
        if (file == null) {
          final key = message.mediaKey;
          if (key == null) throw const FileSystemException('nowhere');
          sound
            ..loading = true
            ..failed = false;
          notifyListeners();
          file = await media.load(key, sort: LoadSort.voice, bytes: message.mediaSize);
        }
      } catch (err) {
        debugPrint('a voice message did not come (${err.runtimeType})');
        if (request != _request) return;
        sound
          ..loading = false
          ..failed = true;
        notifyListeners();
        return;
      }
    }
    if (request != _request || file == null) return;

    final session = ++_session;
    final from = sound.positionMs >= sound.lengthMs ? 0 : sound.positionMs;
    sound
      ..positionMs = from
      ..last = from
      ..loading = false
      ..failed = false
      ..playing = true;
    notifyListeners();
    try {
      final length = await VoiceChannel.play(
        id: session,
        path: file.path,
        positionMs: from,
      );
      if (session == _session && length != null && length > 0) {
        sound.lengthMs = length;
      }
    } catch (err) {
      debugPrint('a voice message did not play (${err.runtimeType})');
      if (session != _session) return;
      sound
        ..playing = false
        ..failed = true;
      notifyListeners();
    }
  }

  Future<void> _heard(MethodCall call) async {
    final said = call.arguments as Map<Object?, Object?>? ?? const {};
    if (call.method == 'level') {
      return desk.level((said['peak']! as num).toDouble());
    }
    if (call.method == 'interrupted') return desk.keep();

    final sound = _sound;
    if (sound == null || said['id'] != _session || !sound.playing) return;
    final ms = (said['ms'] as num?)?.toInt();
    switch (call.method) {
      case 'position':
        _advance(sound, ms!);
        _ticks.say();
      case 'paused':
        _advance(sound, ms!);
        sound.playing = false;
        _places[sound.key] = sound.positionMs;
        notifyListeners();
      case 'finished':
        _advance(sound, sound.lengthMs);
        _finished(sound);
      case 'failed':
        sound
          ..playing = false
          ..failed = true;
        notifyListeners();
    }
  }

  /// It has sounded up to [ms].
  void _advance(_Sound sound, int ms) {
    final from = sound.last;
    sound
      ..last = ms
      ..positionMs = ms;
    final message = sound.message;
    if (message == null || ms <= from || ms - from > _longestStep) return;
    final sounded = _sounded[sound.key] ??= {};
    for (var slice = from ~/ _slice; slice * _slice < ms; slice++) {
      sounded.add(slice);
    }
    if (sounded.length * _slice >= sound.lengthMs * heardShare) {
      unawaited(repository.markHeard(message));
    }
  }

  void _finished(_Sound sound) {
    _places.remove(sound.key);
    _sound = null;
    notifyListeners();
    final message = sound.message;
    if (message == null || _nextAfter(message) == null) return;
    _next = Timer(beforeNext, () {
      // Asked again: something may have come or gone meanwhile.
      final next = _nextAfter(message);
      if (next != null) unawaited(toggle(next));
    });
  }

  /// The message that starts by itself after [message], if one does.
  Message? _nextAfter(Message message) {
    final all = repository.messagesFor(message.chatId);
    final at = all.indexWhere((other) => other.clientId == message.clientId);
    if (at < 0 || at + 1 >= all.length) return null;
    final next = all[at + 1];
    if (next.deleted ||
        !next.isVoice ||
        next.senderId != message.senderId ||
        repository.isHeard(next)) {
      return null;
    }
    final key = next.mediaKey;
    final waits = next.here != null && media.waitingNow(next.here!) != null;
    if (!waits && (key == null || media.stateOf(key) != LoadState.here)) {
      return null;
    }
    return next;
  }

  void _onRepository() {
    final message = _sound?.message;
    if (message == null) return;
    final deleted = repository.messagesFor(message.chatId).any(
          (other) => other.clientId == message.clientId && other.deleted,
        );
    if (deleted) unawaited(_leave(say: true));
  }

  Future<void> _say(Future<void> Function() ask) async {
    try {
      await ask();
    } catch (err) {
      debugPrint('the player did not answer (${err.runtimeType})');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
      unawaited(pause());
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    repository.removeListener(_onRepository);
    VoiceChannel.channel.setMethodCallHandler(null);
    unawaited(_leave());
    desk.dispose();
    _ticks.dispose();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }
}

/// What is current.
class _Sound {
  _Sound(this.id, this.chatId, this.lengthMs, {this.message, this.file});

  final String id;
  final String? chatId;
  Message? message;
  final File? file;
  int lengthMs;
  int positionMs = 0;

  /// Up to where it was known to have sounded.
  int last = 0;
  bool playing = false;
  bool loading = false;
  bool failed = false;

  (String?, String) get key => (chatId, id);
}

class _Ticks extends ChangeNotifier with QuietOnceOver {
  void say() => notifyListeners();
}

/// What the player holds at this moment.
@immutable
class VoiceNow {
  const VoiceNow({
    required this.id,
    this.chatId,
    this.playing = false,
    this.loading = false,
    this.failed = false,
    this.position = Duration.zero,
    this.length = Duration.zero,
  });

  /// The clientId of the message, or what was given to [VoicePlayer.playFile].
  final String id;
  final String? chatId;
  final bool playing;
  final bool loading;
  final bool failed;
  final Duration position;
  final Duration length;

  double get share => length.inMicroseconds == 0
      ? 0
      : (position.inMicroseconds / length.inMicroseconds).clamp(0.0, 1.0);
}
