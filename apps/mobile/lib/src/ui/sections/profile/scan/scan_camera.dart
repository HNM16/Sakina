// The camera that reads codes, on 'sakina/scan'. The Android half is
// android/app/src/main/kotlin/tj/sakina/QrCamera.kt, the iPhone half
// ios/Runner/QrCamera.swift.
//
// Questions: 'permission' answers 'granted', 'no' or 'none' (no camera);
// 'ask' asks the person and answers true or false; 'start' answers
// {texture, width, height, turns}; 'stop'; 'turns' answers how far the picture
// is to be turned now; 'bright' {on} turns the screen up and back. The phone
// calls 'code' with every text it reads.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the phone allows of its camera.
enum CameraAccess {
  granted,

  /// Not yet, or not any more.
  notGranted,

  /// The phone has no camera, or this build cannot read codes.
  none,
}

/// The picture of the running camera: a texture, and how it is to be shown.
@immutable
class CameraPicture {
  const CameraPicture({
    required this.texture,
    required this.width,
    required this.height,
    this.turns = 0,
  });

  final int texture;
  final double width;
  final double height;

  /// Quarter turns clockwise, when the phone is held on its side.
  final int turns;

  CameraPicture turned(int turns) => CameraPicture(
        texture: texture,
        width: width,
        height: height,
        turns: turns,
      );
}

abstract final class ScanCamera {
  static const channel = MethodChannel('sakina/scan');

  static Future<T?> _ask<T>(String method, [Object? arguments]) async {
    try {
      return await channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException catch (err) {
      debugPrint('the camera did not answer $method (${err.code})');
      return null;
    }
  }

  static Future<CameraAccess> access() async =>
      switch (await _ask<String>('permission')) {
        'granted' => CameraAccess.granted,
        'no' => CameraAccess.notGranted,
        _ => CameraAccess.none,
      };

  /// Asks the person. True: the camera may be used.
  static Future<bool> ask() async => await _ask<bool>('ask') ?? false;

  /// Null: it could not be started.
  static Future<CameraPicture?> start() async {
    final answer = await _ask<Map<Object?, Object?>>('start');
    final texture = answer?['texture'];
    final width = answer?['width'];
    final height = answer?['height'];
    if (texture is! int || width is! num || height is! num) return null;
    return CameraPicture(
      texture: texture,
      width: width.toDouble(),
      height: height.toDouble(),
      turns: (answer?['turns'] as num?)?.toInt() ?? 0,
    );
  }

  static Future<void> stop() => _ask<void>('stop');

  static Future<int?> turns() => _ask<int>('turns');

  static Future<void> bright(bool on) => _ask<void>('bright', {'on': on});

  static void Function(String)? _listening;

  /// Gives every code that is read to [onCode] until [unlisten] is called with
  /// the same function.
  static void listen(void Function(String text) onCode) {
    _listening = onCode;
    channel.setMethodCallHandler((call) async {
      final text = call.arguments;
      if (call.method == 'code' && text is String) _listening?.call(text);
    });
  }

  static void unlisten(void Function(String text) onCode) {
    if (_listening != onCode) return;
    _listening = null;
    channel.setMethodCallHandler(null);
  }
}
