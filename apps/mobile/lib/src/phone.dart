import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the phone says about itself at sign-in.
class PhoneInfo {
  const PhoneInfo({
    required this.platform,
    required this.name,
    this.attestationSource,
    this.attestationValue,
  });

  /// 'android' or 'ios'.
  final String platform;

  /// Maker and model, for example 'Redmi A3'. At most 40 characters.
  final String name;

  /// 'android_id' or 'ios_vendor_id', and null when the phone gave none.
  final String? attestationSource;
  final String? attestationValue;
}

/// The few things only the Android or iPhone side can do. The other half is in
/// android/ and ios/, on the channel 'sakina/phone'.
///
/// On a machine with no native half (a test, the desktop harness) every method
/// but [cleanJpeg] answers with its quiet value.
abstract final class Phone {
  static const _channel = MethodChannel('sakina/phone');
  static const _longestName = 40;

  static bool get _isApple =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  /// Never throws.
  static Future<PhoneInfo> about() async {
    final platform = _isApple ? 'ios' : 'android';
    final answer = await _ask<Map<Object?, Object?>>('about');
    final name = answer?['name'];
    final attestation = answer?['attestation'];
    final hasAttestation = attestation is String && attestation.isNotEmpty;

    return PhoneInfo(
      platform: platform,
      name: _short(name is String ? name : '') ??
          (_isApple ? 'iPhone' : 'Android'),
      attestationSource:
          hasAttestation ? (_isApple ? 'ios_vendor_id' : 'android_id') : null,
      attestationValue: hasAttestation ? attestation : null,
    );
  }

  /// Marks a file or a folder as not for the phone's backups. iPhone only: on
  /// Android the manifest leaves the whole app out.
  static Future<void> keepOutOfBackups(String path) async {
    if (!_isApple) return;
    await _ask<void>('keepOutOfBackups', {'path': path});
  }

  /// Whether the person asked for less transparency. iPhone only.
  static Future<bool> reduceTransparency() async {
    if (!_isApple) return false;
    return await _ask<bool>('reduceTransparency') ?? false;
  }

  /// The phone's own sheet for sending a text on to another app.
  static Future<void> share(String text) => _ask<void>('share', {'text': text});

  /// Opens a web address in the phone's own browser. False when nothing opened
  /// it, and for anything that is not http or https.
  static Future<bool> openWeb(Uri address) async {
    if ((address.scheme != 'https' && address.scheme != 'http') || address.host.isEmpty) {
      return false;
    }
    return await _ask<bool>('openWeb', {'address': address.toString()}) ?? false;
  }

  /// Keeps the screen from going dark while a video plays.
  static Future<void> keepScreenOn(bool on) => _ask<void>('keepScreenOn', {'on': on});

  /// Has the phone draw the launch picture for [brightness], or for its own when
  /// that is null. Android 12 and later; an iPhone always goes by its own.
  static Future<void> launchIn(Brightness? brightness) async {
    if (_isApple) return;
    await _ask<void>('launchIn', {'brightness': brightness?.name});
  }

  /// This app's page in the phone's settings.
  static Future<void> openSettings() => _ask<void>('openSettings');

  /// Its page of notifications there.
  static Future<void> openAlertSettings() => _ask<void>('openAlertSettings');

  /// Puts a copy of a photo or a video among the person's own.
  ///
  /// Throws a [PlatformException] with the code 'denied' when the phone does
  /// not let the app, or 'failed' when it could not be written.
  static Future<void> saveToGallery(
    File file, {
    required String name,
    required String mime,
  }) =>
      _channel.invokeMethod<void>('saveToGallery', {
        'path': file.path,
        'name': name,
        'mime': mime,
      });

  /// Opens a downloaded file in another app. False when no app opens it.
  static Future<bool> openFile({
    required String path,
    required String mime,
  }) async {
    return await _ask<bool>('openFile', {'path': path, 'mime': mime}) ?? false;
  }

  /// The picture at [path] as a new JPEG: turned upright, no longer than
  /// [longestSide] on either side, no larger than [maxBytes], and carrying no
  /// metadata.
  ///
  /// Throws a [PlatformException] with the code 'unreadable' when the file is
  /// not a picture the phone can read, or 'too_large' when it cannot be made
  /// to fit, and a [MissingPluginException] where there is no native half.
  static Future<Uint8List> cleanJpeg({
    required String path,
    required int longestSide,
    required int maxBytes,
  }) async {
    final bytes = await _channel.invokeMethod<Uint8List>('cleanJpeg', {
      'path': path,
      'longestSide': longestSide,
      'maxBytes': maxBytes,
    });
    if (bytes == null) {
      throw PlatformException(code: 'unreadable');
    }
    return bytes;
  }

  /// The picture at [path] as a JPEG file of its own, made to be sent: turned
  /// upright, no longer than [longestSide] on either side, [quality] of 100, and
  /// carrying nothing about where, when or with what it was taken.
  ///
  /// Throws like [cleanJpeg].
  static Future<({String path, int width, int height})> smallerPicture({
    required String path,
    required int longestSide,
    required int quality,
  }) async {
    final made = await _channel.invokeMethod<Map<Object?, Object?>>('smallerPicture', {
      'path': path,
      'longestSide': longestSide,
      'quality': quality,
    });
    if (made == null) throw PlatformException(code: 'unreadable');
    return (
      path: made['path']! as String,
      width: made['width']! as int,
      height: made['height']! as int,
    );
  }

  /// How wide and how high a photo or a video is as it is seen, and how long a
  /// video is. Null for what the phone could not say.
  static Future<({int? width, int? height, int? durationMs})> measure(
    String path, {
    required bool video,
  }) async {
    final found =
        await _ask<Map<Object?, Object?>>('measure', {'path': path, 'video': video});
    int? number(String name) {
      final value = found?[name];
      return value is int && value > 0 ? value : null;
    }

    return (
      width: number('width'),
      height: number('height'),
      durationMs: number('durationMs'),
    );
  }

  static Future<T?> _ask<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } catch (err) {
      debugPrint('phone: $method was not answered (${err.runtimeType})');
      return null;
    }
  }

  /// The first [_longestName] whole characters, or null when nothing is left.
  static String? _short(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return null;
    final runes = clean.runes;
    if (runes.length <= _longestName) return clean;
    return String.fromCharCodes(runes.take(_longestName)).trim();
  }
}
