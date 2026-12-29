/// The photos of people and rooms, kept on the phone by key and size.
///
/// A new photo has a new key, so a file kept under a key never goes stale. The
/// address a file is fetched from works for an hour and is asked for again
/// after that. Nothing here writes a key's address to a log.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';

/// 160 and 640 pixels.
enum PhotoSize { small, large }

class PhotoStore {
  /// [folder] and [now] stand in for the cache folder and the clock in tests.
  PhotoStore(
    this._api, {
    Future<Directory> Function()? folder,
    DateTime Function()? now,
    this.onBytes,
  })
      : _folder = folder ?? _cacheFolder,
        _now = now ?? DateTime.now;

  final ApiClient _api;

  /// Told how many bytes of a photo came.
  final void Function(int count)? onBytes;
  final Future<Directory> Function() _folder;
  final DateTime Function() _now;

  /// More than either size may be.
  static const maxBytes = 200 * 1024;
  static const _addressLife = Duration(hours: 1);
  static const _patience = Duration(seconds: 30);

  final _addresses = <String, ({String url, DateTime until})>{};
  final _fetching = <String, Future<File?>>{};

  /// Goes up with [clear], so that a download begun before it leaves nothing.
  int _cleared = 0;

  static Future<Directory> _cacheFolder() async {
    final base = await getApplicationCacheDirectory();
    return Directory(p.join(base.path, 'photos'));
  }

  static String _fileName(String key, PhotoSize size) =>
      '${key.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_')}_${size.name}.jpg';

  /// The file of a photo, fetched once if it is not on the phone yet. Null when
  /// it cannot be had now, whatever the reason: draw the letter.
  Future<File?> file(String key, PhotoSize size) {
    final name = _fileName(key, size);
    // Two that ask at once share one download.
    final running = _fetching[name];
    if (running != null) return running;

    late final Future<File?> started;
    started = _fetch(key, size, name).whenComplete(() {
      // A block, so that nothing is given back to wait for.
      if (identical(_fetching[name], started)) _fetching.remove(name);
    });
    return _fetching[name] = started;
  }

  /// Drops a photo whose key is no longer anybody's.
  Future<void> forget(String key) async {
    for (final size in PhotoSize.values) {
      _addresses.remove(_fileName(key, size));
      try {
        final file = File(p.join((await _folder()).path, _fileName(key, size)));
        if (await file.exists()) await file.delete();
      } on FileSystemException {
        // Gone already.
      }
    }
  }

  /// Removes every photo and address.
  Future<void> clear() async {
    _cleared++;
    _addresses.clear();
    _fetching.clear();
    try {
      final folder = await _folder();
      if (await folder.exists()) await folder.delete(recursive: true);
    } on FileSystemException {
      // Nothing to remove.
    }
  }

  Future<File?> _fetch(String key, PhotoSize size, String name) async {
    final began = _cleared;
    File? part;
    try {
      final folder = await _folder();
      final file = File(p.join(folder.path, name));
      if (await file.exists() && await file.length() > 0) return file;

      final url = await _address(key, size, name);
      final bytes = await _download(url, name);
      if (bytes == null || began != _cleared) return null;

      // Under another name until it is whole.
      await folder.create(recursive: true);
      part = File('${file.path}.part');
      await part.writeAsBytes(bytes, flush: true);
      if (began != _cleared) {
        await part.delete();
        return null;
      }
      return await part.rename(file.path);
    } catch (_) {
      try {
        if (part != null && await part.exists()) await part.delete();
      } on FileSystemException {
        // Gone already.
      }
      return null;
    }
  }

  Future<String> _address(String key, PhotoSize size, String name) async {
    final kept = _addresses[name];
    if (kept != null && _now().isBefore(kept.until)) return kept.url;

    final res = await _api.call(
      'GET',
      '/v1/photos/url',
      query: {'key': key, 'size': size.name},
    );
    final url = res['url'] as String;
    final said = res['expires_in'];
    var life = _addressLife;
    if (said is num && said < life.inSeconds) life = Duration(seconds: said.toInt());
    _addresses[name] = (url: url, until: _now().add(life));
    return url;
  }

  /// The bytes, or null when they are refused, cut short or more than a photo
  /// may be.
  Future<Uint8List?> _download(String url, String name) async {
    final answer =
        await _api.client.send(http.Request('GET', Uri.parse(url))).timeout(_patience);
    if (answer.statusCode != 200) {
      // The address may be what is wrong: ask for another next time.
      _addresses.remove(name);
      await answer.stream.listen(null).cancel();
      return null;
    }
    final declared = answer.contentLength;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in answer.stream.timeout(_patience)) {
      bytes.add(chunk);
      onBytes?.call(chunk.length);
      // Leaving the loop ends the download.
      if (bytes.length > maxBytes) return null;
    }
    if (bytes.isEmpty || (declared != null && bytes.length != declared)) return null;
    return bytes.takeBytes();
  }
}
