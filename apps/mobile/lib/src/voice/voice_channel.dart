import 'package:flutter/services.dart';

/// The phone's half of voice messages, on 'sakina/voice': the microphone and
/// the loudspeaker. The other half is VoiceRecorder.kt and VoiceRecorder.swift.
///
/// The phone says on its own, by the same channel:
///
/// - `level` {peak}: the loudest of the last twentieth of a second, 0 to 1;
/// - `interrupted`: a call or another app took the microphone, or the app left
///   the screen. What was said is in the file and [stop] gives its length;
/// - `position` {id, ms}: how far the sound that plays has got;
/// - `finished` {id}: it played to its end;
/// - `paused` {id, ms}: the phone stopped it: a call, headphones taken out,
///   another app's sound, the app leaving the screen;
/// - `failed` {id}: the sound could not be played.
abstract final class VoiceChannel {
  static const channel = MethodChannel('sakina/voice');

  /// Whether the microphone may be used. Asks the person nothing.
  static Future<bool> permitted() async =>
      await channel.invokeMethod<bool>('permission') ?? false;

  /// The system's question, where it can still be asked. True when the
  /// microphone may be used from now on.
  static Future<bool> ask() async =>
      await channel.invokeMethod<bool>('askPermission') ?? false;

  /// Records into [path]: AAC in .m4a, one channel, 16 kHz, 16 kbit/s.
  static Future<void> start(String path) =>
      channel.invokeMethod<void>('start', {'path': path});

  /// Ends the recording and leaves the file. Its length in milliseconds, or
  /// null when the phone cannot say.
  static Future<int?> stop() => channel.invokeMethod<int>('stop');

  /// Ends the recording and removes the file.
  static Future<void> throwAway() => channel.invokeMethod<void>('throwAway');

  /// Plays [path] from [positionMs] on, in the place of what played before.
  /// [id] comes back with everything the phone says about it. The length of the
  /// sound, or null when the phone cannot say.
  static Future<int?> play({
    required int id,
    required String path,
    required int positionMs,
  }) =>
      channel.invokeMethod<int>('play', {'id': id, 'path': path, 'ms': positionMs});

  static Future<void> pause() => channel.invokeMethod<void>('pause');

  static Future<void> seek(int ms) =>
      channel.invokeMethod<void>('seek', {'ms': ms});

  static Future<void> stopPlaying() =>
      channel.invokeMethod<void>('stopPlaying');
}
