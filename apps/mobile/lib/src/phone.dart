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
