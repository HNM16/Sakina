import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';
import 'phone.dart';

/// Choosing, uploading and caching attachments.
///
/// The upload is three steps and the order is the point: ask the server where
/// to put it, PUT the bytes straight to storage, then send a message carrying
/// the key. The bytes never pass through the API, so a 40MB video on a slow
/// uplink does not occupy a request for two minutes.
///
/// Both directions go through the disk a piece at a time: a file is never held
/// in memory whole.
///
/// Downloads are cached on disk by key. Object keys are immutable — the same
/// key always names the same bytes — so there is no invalidation problem, and
/// on Tajik mobile data re-downloading a photo because someone scrolled past it
/// twice is real money.
///
/// Every failure that leaves this class on the way to or from storage is an
/// [ApiException]: 'network', 'upload_failed', 'download_failed' or
/// 'file_too_large'.
class MediaService {
  /// The two folders stand in for the phone's own in tests: [cacheFolder] for
  /// the one it may empty, [ownFolder] for the one it does not.
  MediaService(
    this._api, {
    Future<Directory> Function()? cacheFolder,
    Future<Directory> Function()? ownFolder,
  })  : _root = cacheFolder ?? getApplicationCacheDirectory,
        _own = ownFolder ?? cacheFolder ?? getApplicationSupportDirectory;

  final ApiClient _api;
  final Future<Directory> Function() _root;
  final Future<Directory> Function() _own;
  final _picker = ImagePicker();
  Directory? _cacheDir;
  Directory? _waitingDir;

  /// What was taken to wait in this run. Its message may not be written yet.
  final _taken = <String>{};

  /// Downloads in flight, so that two who ask for one key share one request.
  final _loading = <String, Future<File>>{};

  /// Files already handed out, so that one seen before is drawn at once.
  final _known = <String, File>{};

  /// Raised by [clearCache]. A download that started before it keeps nothing.
  int _cleared = 0;

  /// Anything larger than this gets a confirmation before it is sent.
  /// Deliberately low: `docs/UX.md` notes that data costs real money in this
  /// market, and a silent 30MB upload is a bill.
  static const int confirmAboveBytes = 5 * 1024 * 1024;

  /// The most a download takes when its message names no size.
  static const int unnamedDownloadLimit = 100 * 1024 * 1024;

  /// How long a transfer may stand still before it counts as lost. Not a limit
  /// on the whole of it: a large file on a slow line takes as long as it takes.
  static const stall = Duration(seconds: 60);

  /// Mirrors the server's allowlist in `packages/core/src/media.ts`. Kept in
  /// step by hand, like the rest of the protocol mirror — the server is the
  /// authority and will refuse anything this gets wrong, so the cost of drift
  /// is a clear error rather than a bad upload.
  static const _mimeByExtension = <String, String>{
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'heic': 'image/heic',
    'heif': 'image/heif',
    'avif': 'image/avif',
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
    'webm': 'video/webm',
    '3gp': 'video/3gpp',
    'mkv': 'video/x-matroska',
    'pdf': 'application/pdf',
    'doc': 'application/msword',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls': 'application/vnd.ms-excel',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'zip': 'application/zip',
    'txt': 'text/plain',
    'mp3': 'audio/mpeg',
    'm4a': 'audio/mp4',
    'ogg': 'audio/ogg',
  };

  static String mimeFor(String path) {
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    return _mimeByExtension[ext] ?? 'application/octet-stream';
  }

  // -------------------------------------------------------------------------
  // Choosing
  // -------------------------------------------------------------------------

  Future<PickedMedia?> pickImage({required bool fromCamera}) async {
    final file = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      // Downscaled on the way in rather than on the way out. The target device
      // is a cheap Android and the target network is metered; a 12MP original
      // helps nobody at the size it will be looked at.
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 82,
    );
    return file == null ? null : _describe(File(file.path), file.name);
  }

  Future<PickedMedia?> pickVideo({required bool fromCamera}) async {
    final file = await _picker.pickVideo(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxDuration: const Duration(minutes: 3),
    );
    return file == null ? null : _describe(File(file.path), file.name);
  }

  Future<PickedMedia?> pickFile() async {
    final result = await FilePicker.platform.pickFiles(withReadStream: false);
    final picked = result?.files.singleOrNull;
    final path = picked?.path;
    if (picked == null || path == null) return null;
    return _describe(File(path), picked.name);
  }

  Future<PickedMedia> _describe(File file, String name) async {
    return PickedMedia(
      file: file,
      name: name,
      mime: mimeFor(name),
      size: await file.length(),
    );
  }

  // -------------------------------------------------------------------------
  // Waiting to be taken to storage
  // -------------------------------------------------------------------------

  Future<Directory> _waitingFolder() async {
    final existing = _waitingDir;
    if (existing != null && existing.existsSync()) return existing;
    final dir = Directory(p.join((await _own()).path, 'outgoing'));
    await dir.create(recursive: true);
    await Phone.keepOutOfBackups(dir.path);
    return _waitingDir = dir;
  }

  /// Takes what was chosen into a folder of our own, where it waits as long as
  /// its message does, and gives the name it is found under. The phone's own
  /// pickers leave a copy in a folder that may be emptied at any time; that copy
  /// is moved, and anything else is copied.
  Future<String> keep(PickedMedia media, {required String id}) async {
    final name = _nameFor('$id${p.extension(media.name).toLowerCase()}');
    _taken.add(name);
    final path = p.join((await _waitingFolder()).path, name);
    final passing = [(await _root()).path, Directory.systemTemp.path];
    if (passing.any((folder) => p.isWithin(folder, media.file.path))) {
      try {
        await media.file.rename(path);
        return name;
      } on FileSystemException {
        // On another disk, so it is copied.
      }
    }
    await media.file.copy(path);
    return name;
  }

  /// The file that waits under [name], or null when it is not here.
  Future<File?> waiting(String name) async {
    final file = File(p.join((await _waitingFolder()).path, _nameFor(name)));
    return await file.exists() ? file : null;
  }

  /// [waiting] without waiting for the disk; null also when the folder was not
  /// looked at in this run.
  File? waitingNow(String name) {
    final folder = _waitingDir;
    if (folder == null) return null;
    final file = File(p.join(folder.path, _nameFor(name)));
    return file.existsSync() ? file : null;
  }

  /// The file under [name] is in storage as [key]: it is kept like one that was
  /// downloaded.
  Future<void> arrived(String name, {required String key}) async {
    final file = await waiting(name);
    if (file == null) return;
    try {
      final kept = _nameFor(key);
      _known[kept] = await file.rename(p.join((await _cache()).path, kept));
    } on FileSystemException {
      await letGo(name);
    }
  }

  Future<void> letGo(String name) async {
    try {
      await (await waiting(name))?.delete();
    } on FileSystemException catch (err) {
      debugPrint('a file that waited stayed (${err.runtimeType})');
    }
  }

  /// Removes every file whose message is not here any more: all but [names], and
  /// all of them when nothing is said.
  Future<void> letGoOfOthers([Set<String>? names]) async {
    final keep = {if (names != null) ...names.map(_nameFor).followedBy(_taken)};
    await for (final entry in (await _waitingFolder()).list(followLinks: false)) {
      if (!keep.contains(p.basename(entry.path))) {
        await letGo(p.basename(entry.path));
      }
    }
  }

  /// What a file is called until the server has said it.
  static String kindFor(String mime) => switch (mime.split('/').first) {
        'image' => 'image',
        'video' => 'video',
        _ => 'file',
      };

  // -------------------------------------------------------------------------
  // Uploading
  // -------------------------------------------------------------------------

  /// Uploads the file and returns the message payload to send.
  ///
  /// The server refuses a type or a size before any bytes move, so a refusal
  /// costs one small request rather than an upload. [onProgress] goes from 0 to
  /// 1 as the file is read on its way out. When [givenUp] completes the transfer
  /// stops.
  Future<Map<String, dynamic>> upload({
    required String chatId,
    required PickedMedia media,
    String? caption,
    void Function(double progress)? onProgress,
    Future<void>? givenUp,
  }) async {
    final ticket = await _api.requestUpload(
      chatId: chatId,
      name: media.name,
      mime: media.mime,
      size: media.size,
    );
    if (ticket.maxSize > 0 && media.size > ticket.maxSize) {
      throw const ApiException('file_too_large', 'larger than the server takes');
    }

    onProgress?.call(0);

    final watch = _Stall(stall);
    var sent = 0;
    final request = _FileUpload(
      Uri.parse(ticket.url),
      file: media.file,
      length: media.size,
      abortTrigger:
          givenUp == null ? watch.expired : Future.any([watch.expired, givenUp]),
      onBytes: (count) {
        sent += count;
        watch.moved();
        if (media.size > 0) {
          onProgress?.call((sent / media.size).clamp(0.0, 1.0));
        }
      },
    )..headers.addAll(ticket.headers);

    try {
      final response = await watch.guard(_api.client.send(request));
      await watch.guard(response.stream.drain<void>());
      if (response.statusCode >= 300) {
        throw ApiException(
          'upload_failed',
          'storage rejected the upload',
          status: response.statusCode,
        );
      }
    } on ApiException {
      rethrow;
    } on FileSystemException catch (err) {
      throw ApiException('upload_failed', 'could not read the file (${err.runtimeType})');
    } catch (err) {
      throw ApiException('network', 'upload did not finish (${err.runtimeType})');
    } finally {
      watch.stop();
    }
    onProgress?.call(1);

    return <String, dynamic>{
      'type': 'media',
      // The server's classification, not ours.
      'kind': ticket.kind,
      'key': ticket.key,
      'mime': media.mime,
      'size': media.size,
      // Only meaningful for documents, but harmless to carry: it is what the
      // recipient sees in the bubble and what the file is saved as.
      'name': media.name,
      if (caption != null && caption.isNotEmpty) 'caption': caption,
    };
  }

  // -------------------------------------------------------------------------
  // Reading back
  // -------------------------------------------------------------------------

  Future<Directory> _cache() async {
    final existing = _cacheDir;
    if (existing != null && await existing.exists()) return existing;
    final base = await _root();
    final dir = Directory(p.join(base.path, 'media'));
    await dir.create(recursive: true);
    await Phone.keepOutOfBackups(dir.path);
    _cacheDir = dir;
    return dir;
  }

  /// The cache filename for a key: the key with everything but letters, digits,
  /// dots, dashes and underscores flattened, so it is always a plain name
  /// inside the folder.
  static String _nameFor(String key) {
    final safe = key.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return safe.startsWith('.') ? '_$safe' : safe;
  }

  /// The local file for a key, downloading it once if it is not already there.
  ///
  /// [size] is what the message says the file weighs; a download that grows past
  /// it (or past [unnamedDownloadLimit] when nothing is named) stops and leaves
  /// nothing behind.
  Future<File> localFile({
    required String chatId,
    required String key,
    int? size,
  }) {
    final name = _nameFor(key);
    return _loading[name] ??=
        _download(chatId: chatId, key: key, name: name, size: size)
            // A block, so that nothing is returned for `whenComplete` to wait
            // on: what `remove` gives back is this very future.
            .whenComplete(() {
      _loading.remove(name);
    });
  }

  Future<File> _download({
    required String chatId,
    required String key,
    required String name,
    int? size,
  }) async {
    final cleared = _cleared;
    final File file;
    try {
      file = File(p.join((await _cache()).path, name));
      if (await file.exists() && await file.length() > 0) {
        return _known[name] = file;
      }
    } on FileSystemException catch (err) {
      throw ApiException('download_failed', 'no place to keep it (${err.runtimeType})');
    }

    final limit = size != null && size > 0 ? size : unnamedDownloadLimit;

    // Written to a temporary name and renamed, so a download interrupted
    // half-way cannot leave a truncated file that looks complete on the next
    // open. Rename is atomic within a directory.
    final temp = File('${file.path}.part');
    final watch = _Stall(stall);
    IOSink? sink;
    var done = false;
    try {
      final url = await _api.mediaUrl(chatId: chatId, key: key);
      final request = http.AbortableRequest('GET', Uri.parse(url),
          abortTrigger: watch.expired);
      final response = await watch.guard(_api.client.send(request));
      if (response.statusCode >= 300) {
        throw ApiException(
          'download_failed',
          'could not fetch the attachment',
          status: response.statusCode,
        );
      }
      if ((response.contentLength ?? 0) > limit) {
        throw const ApiException('file_too_large', 'larger than it should be');
      }

      sink = temp.openWrite();
      var received = 0;
      // `addStream` pauses the network while the disk catches up, so the bytes
      // never pile up in memory.
      await watch.guard(sink.addStream(response.stream.map((chunk) {
        watch.moved();
        received += chunk.length;
        if (received > limit) {
          throw const ApiException('file_too_large', 'larger than it should be');
        }
        return chunk;
      })));
      await sink.close();
      sink = null;

      if (cleared != _cleared) {
        throw const ApiException('download_failed', 'the folder was emptied');
      }
      await temp.rename(file.path);
      done = true;
      return _known[name] = file;
    } on ApiException {
      rethrow;
    } on FileSystemException catch (err) {
      throw ApiException('download_failed', 'could not keep the file (${err.runtimeType})');
    } on FormatException catch (err) {
      throw ApiException('download_failed', 'no address to fetch (${err.runtimeType})');
    } on TypeError catch (err) {
      throw ApiException('download_failed', 'no address to fetch (${err.runtimeType})');
    } catch (err) {
      throw ApiException('network', 'download did not finish (${err.runtimeType})');
    } finally {
      watch.stop();
      if (!done) {
        try {
          await sink?.close();
        } catch (_) {
          // The reason is already on its way to the caller.
        }
        try {
          if (await temp.exists()) await temp.delete();
        } on FileSystemException catch (err) {
          debugPrint('a part of a download stayed (${err.runtimeType})');
        }
      }
    }
  }

  /// Empties the folder of downloaded files. What waits to be sent stays, and
  /// from here on only for as long as its message does.
  Future<void> clearCache() async {
    _cleared += 1;
    _known.clear();
    _taken.clear();
    final dir = await _cache();
    await for (final entry in dir.list(followLinks: false)) {
      try {
        await entry.delete(recursive: true);
      } on FileSystemException catch (err) {
        debugPrint('a downloaded file stayed (${err.runtimeType})');
      }
    }
  }

  /// What the downloaded files weigh together, in bytes.
  Future<int> cacheBytes() async {
    var total = 0;
    try {
      final dir = await _cache();
      await for (final entry in dir.list(followLinks: false)) {
        if (entry is File) total += await entry.length();
      }
    } catch (err) {
      debugPrint('could not weigh the downloads (${err.runtimeType})');
    }
    return total;
  }

  /// The file for [key] when it was already handed out in this run, without
  /// waiting for the disk.
  File? known(String key) {
    final file = _known[_nameFor(key)];
    return file != null && file.existsSync() ? file : null;
  }

  /// Whether a key is already on disk. Used to decide between showing an image
  /// straight away and showing a placeholder while it downloads.
  Future<bool> isCached(String key) async {
    try {
      final file = File(p.join((await _cache()).path, _nameFor(key)));
      return await file.exists() && await file.length() > 0;
    } catch (_) {
      return false;
    }
  }
}

/// A PUT whose body is read from the file as the network takes it.
class _FileUpload extends http.BaseRequest with http.Abortable {
  _FileUpload(
    Uri url, {
    required this.file,
    required int length,
    required this.onBytes,
    this.abortTrigger,
  }) : super('PUT', url) {
    contentLength = length;
  }

  final File file;
  final void Function(int count) onBytes;

  @override
  final Future<void>? abortTrigger;

  @override
  http.ByteStream finalize() {
    super.finalize();
    return http.ByteStream(file.openRead().map((chunk) {
      onBytes(chunk.length);
      return chunk;
    }));
  }
}

/// Gives up on a transfer that has stopped moving.
class _Stall {
  _Stall(this.after) {
    moved();
  }

  final Duration after;
  final _expired = Completer<void>();
  Timer? _timer;

  /// Completes when nothing has moved for [after].
  Future<void> get expired => _expired.future;

  void moved() {
    if (_expired.isCompleted) return;
    _timer?.cancel();
    _timer = Timer(after, _expired.complete);
  }

  /// [work], or a 'network' failure once nothing has moved for [after].
  Future<T> guard<T>(Future<T> work) => Future.any<T>([
        work,
        expired.then<T>(
          (_) => throw const ApiException('network', 'the transfer stood still'),
        ),
      ]);

  void stop() => _timer?.cancel();
}

@immutable
class PickedMedia {
  const PickedMedia({
    required this.file,
    required this.name,
    required this.mime,
    required this.size,
  });

  final File file;
  final String name;
  final String mime;
  final int size;

  bool get isLarge => size > MediaService.confirmAboveBytes;
}

extension _SingleOrNull<T> on List<T> {
  /// `singleOrNull` lives in package:collection, which is not a dependency —
  /// and adding a package for one getter is not the trade this project makes.
  T? get singleOrNull => length == 1 ? this[0] : null;
}
