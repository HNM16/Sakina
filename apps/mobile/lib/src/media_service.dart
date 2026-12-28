import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'api_client.dart';
import 'local_store.dart';
import 'phone.dart';
import 'settings.dart';
import 'still.dart';

/// Where a file of a message is: not on this phone, on its way, here, or not
/// brought when it was last asked for.
enum LoadState { absent, loading, here, failed }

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
/// [ApiException]: 'network', 'upload_failed', 'download_failed',
/// 'file_too_large', or 'stopped' when somebody stopped it.
///
/// What was downloaded is written down with its sort, its size and when it was
/// last used, so that the storage page can say what is here and the oldest can
/// go when there is too much of it.
class MediaService {
  /// The two folders stand in for the phone's own in tests: [cacheFolder] for
  /// the one it may empty, [ownFolder] for the one it does not.
  MediaService(
    this._api, {
    Future<Directory> Function()? cacheFolder,
    Future<Directory> Function()? ownFolder,
    this.store,
    this.settings,
    this.onBytes,
  })  : _root = cacheFolder ?? getApplicationCacheDirectory,
        _own = ownFolder ?? cacheFolder ?? getApplicationSupportDirectory {
    settings?.addListener(_onSettings);
  }

  final ApiClient _api;

  /// Where the files that are here are written down. Without it they are known
  /// for this run alone.
  final LocalStore? store;

  /// How much may stay on the phone.
  final SakinaSettings? settings;

  /// Told how many bytes of a file went out or came in, as they do.
  final void Function(LoadSort sort, int count)? onBytes;
  final Future<Directory> Function() _root;
  final Future<Directory> Function() _own;
  final _picker = ImagePicker();
  Directory? _cacheDir;
  Directory? _waitingDir;

  /// What was taken to wait in this run. Its message may not be written yet.
  final _taken = <String>{};

  /// Downloads in flight, so that two who ask for one key share one request.
  final _downloads = <String, Future<File>>{};

  /// The transfers down that can be stopped.
  final _watches = <String, _Stall>{};

  /// What did not come when it was last asked for in this run.
  final _failed = <String>{};

  /// Every downloaded file that is here, by its name in the folder.
  final _files = <String, KeptFile>{};
  Future<void>? _filesRead;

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

  /// The server's limits, by the kind it will call a file.
  static const _limits = {
    'image': 12 * 1024 * 1024,
    'video': 64 * 1024 * 1024,
    'file': 100 * 1024 * 1024,
  };

  /// How many bytes a file of this type may weigh.
  int sizeLimit(String mime) => _limits[kindFor(mime)]!;

  /// The longest side of a photo that is made smaller, and its quality of 100.
  static const smallerSide = 2048;
  static const smallerQuality = 82;

  static String mimeFor(String path) {
    final ext = p.extension(path).replaceFirst('.', '').toLowerCase();
    return _mimeByExtension[ext] ?? 'application/octet-stream';
  }

  // -------------------------------------------------------------------------
  // Choosing
  // -------------------------------------------------------------------------

  /// A photo as it is on the phone; see [smaller] for the one to send.
  ///
  /// [chatId] is where it is going. Android may close the app while the camera
  /// is open and give the photo to the next start: [takeLostPhoto] then knows
  /// the chat.
  Future<PickedMedia?> pickImage({required bool fromCamera, String? chatId}) => _picked(
        chatId,
        () => _picker.pickImage(
          source: fromCamera ? ImageSource.camera : ImageSource.gallery,
          // The place it was taken is taken out of it here, by [smaller]; the
          // phone need not be asked for more than the picture.
          requestFullMetadata: false,
        ),
      );

  /// A photo or a video, whichever the person picks among their own. [chatId] as
  /// for [pickImage].
  Future<PickedMedia?> pickPhotoOrVideo({String? chatId}) => _picked(
        chatId,
        () => _picker.pickMedia(requestFullMetadata: false),
      );

  Future<PickedMedia?> pickVideo({required bool fromCamera, String? chatId}) => _picked(
        chatId,
        () => _picker.pickVideo(
          source: fromCamera ? ImageSource.camera : ImageSource.gallery,
          maxDuration: const Duration(minutes: 3),
        ),
      );

  Future<PickedMedia?> _picked(String? chatId, Future<XFile?> Function() pick) async {
    if (chatId != null) await _remember(chatId);
    try {
      final file = await pick();
      return file == null ? null : await _describe(File(file.path), file.name);
    } finally {
      if (chatId != null) await _remember(null);
    }
  }

  static const _pickingFor = 'picking_for';

  Future<void> _remember(String? chatId) async {
    try {
      await store?.keep(_pickingFor, {'chat': chatId}, DateTime.now());
    } catch (err) {
      debugPrint('the chat of a photo was not kept (${err.runtimeType})');
    }
  }

  /// The photo or video that was chosen just before Android closed the app, and
  /// the chat it was chosen for. Once, and null when there is none.
  Future<({String chatId, PickedMedia photo})?> takeLostPhoto() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      final kept = await store?.kept(_pickingFor);
      final chatId = kept?.json is Map ? (kept!.json! as Map)['chat'] : null;
      if (chatId is! String) return null;
      await _remember(null);
      final file = (await _picker.retrieveLostData()).file;
      if (file == null) return null;
      return (chatId: chatId, photo: await _describe(File(file.path), file.name));
    } catch (err) {
      debugPrint('a photo that came late was not read (${err.runtimeType})');
      return null;
    }
  }

  /// The picture made ready to send: no longer than [smallerSide] on a side,
  /// turned upright, and without the place it was taken. A moving picture stays
  /// as it is.
  ///
  /// 'upload_failed' with `photo: unreadable` for a file the phone cannot read.
  Future<PickedMedia> smaller(PickedMedia photo) async {
    if (kindFor(photo.mime) != 'image' || photo.mime == 'image/gif') return photo;
    try {
      final made = await Phone.smallerPicture(
        path: photo.file.path,
        longestSide: smallerSide,
        quality: smallerQuality,
      );
      final file = File(made.path);
      return PickedMedia(
        file: file,
        name: '${p.basenameWithoutExtension(photo.name)}.jpg',
        mime: 'image/jpeg',
        size: await file.length(),
        width: made.width,
        height: made.height,
      );
    } on MissingPluginException {
      // Only where there is no phone round the app: a test.
      return photo;
    } on PlatformException {
      throw const ApiException('upload_failed', 'the picture could not be read',
          details: {'photo': 'unreadable'});
    }
  }

  Future<PickedMedia?> pickFile() async {
    final result = await FilePicker.platform.pickFiles(withReadStream: false);
    final picked = result?.files.singleOrNull;
    final path = picked?.path;
    if (picked == null || path == null) return null;
    return _describe(File(path), picked.name);
  }

  Future<PickedMedia> _describe(File file, String name) async {
    final mime = mimeFor(name);
    final kind = kindFor(mime);
    final seen = kind == 'file' ? null : await Phone.measure(file.path, video: kind == 'video');
    return PickedMedia(
      file: file,
      name: name,
      mime: mime,
      size: await file.length(),
      width: seen?.width,
      height: seen?.height,
      durationMs: seen?.durationMs,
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
  /// is moved, and anything else is copied; with [copy] that one is too.
  Future<String> keep(PickedMedia media, {required String id, bool copy = false}) async {
    final name = _nameFor('$id${p.extension(media.name).toLowerCase()}');
    _taken.add(name);
    final path = p.join((await _waitingFolder()).path, name);
    final passing = [(await _root()).path, Directory.systemTemp.path];
    if (!copy && passing.any((folder) => p.isWithin(folder, media.file.path))) {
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
  Future<void> arrived(String name, {required String key, LoadSort? sort}) async {
    final file = await waiting(name);
    if (file == null) return;
    try {
      final kept = _nameFor(key);
      final size = await file.length();
      await file.rename(p.join((await _cache()).path, kept));
      await _written(kept, sort ?? _sortOf(kept), size);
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
    LoadSort? sort,
  }) async {
    final counted = sort ?? _sortFor(kindFor(media.mime));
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
    unawaited(givenUp?.then((_) => watch.stopNow()));
    var sent = 0;
    final request = _FileUpload(
      Uri.parse(ticket.url),
      file: media.file,
      length: media.size,
      abortTrigger: watch.expired,
      onBytes: (count) {
        onBytes?.call(counted, count);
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
      throw watch.why('upload did not finish (${err.runtimeType})');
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

  static LoadSort _sortFor(String kind) => switch (kind) {
        'image' => LoadSort.photos,
        'video' => LoadSort.videos,
        _ => LoadSort.files,
      };

  /// The sort of a file nobody named: the kind stands in its key,
  /// `chat/<chat>/<kind>/<file>`.
  static LoadSort _sortOf(String name) =>
      _sortFor(RegExp('_(image|video|file)_').firstMatch(name)?[1] ?? 'file');

  static String _chatOf(String key) {
    final parts = key.split('/');
    if (parts.length < 4 || parts.first != 'chat') {
      throw const ApiException('download_failed', 'a key of another kind');
    }
    return parts[1];
  }

  /// The file of a message, brought once if it is not here. Those who ask for
  /// one that is on its way wait for the same one.
  ///
  /// [bytes] is what the message says it weighs. [stateOf] says how far it is,
  /// and [loading] when that changed.
  Future<File> load(String key, {required LoadSort sort, int? bytes}) async =>
      localFile(chatId: _chatOf(key), key: key, size: bytes, sort: sort);

  LoadState stateOf(String key) {
    final name = _nameFor(key);
    if (_downloads.containsKey(name)) return LoadState.loading;
    if (_files.containsKey(name)) return LoadState.here;
    // What earlier runs left is known a moment after the first question.
    if (_filesRead == null) unawaited(_readFiles().then((_) => _say()));
    return _failed.contains(name) ? LoadState.failed : LoadState.absent;
  }

  /// Heard when a file has come, was asked for, did not come or was removed.
  Listenable get loading => _noise;
  final _noise = _Noise();
  void _say() => _noise.say();

  /// How many bytes of a file that is on its way here have come.
  ValueListenable<int> receivedOf(String key) => _receivedOf(_nameFor(key));

  final _received = <String, ValueNotifier<int>>{};
  ValueNotifier<int> _receivedOf(String name) => _received[name] ??= StillValue(0);

  /// Stops a file on its way here. Whoever waits for it gets 'stopped'.
  Future<void> stopLoading(String key) async {
    final name = _nameFor(key);
    final running = _downloads[name];
    if (running == null) return;
    _stopped.add(name);
    _watches[name]?.stopNow();
    await running.then<void>((_) {}, onError: (Object _) {});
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
    LoadSort? sort,
  }) {
    final name = _nameFor(key);
    final running = _downloads[name];
    if (running != null) return running;
    final started = _downloads[name] =
        _download(chatId: chatId, key: key, name: name, size: size, sort: sort ?? _sortOf(name))
            // A block, so that nothing is returned for `whenComplete` to wait
            // on: what `remove` gives back is this very future.
            .whenComplete(() {
      _downloads.remove(name);
      _stopped.remove(name);
      _say();
    });
    return started;
  }

  final _stopped = <String>{};

  Future<File> _download({
    required String chatId,
    required String key,
    required String name,
    required LoadSort sort,
    int? size,
  }) async {
    final cleared = _cleared;
    final File file;
    try {
      file = File(p.join((await _cache()).path, name));
      if (await file.exists()) {
        final weight = await file.length();
        if (weight > 0) {
          await _used(name, sort, weight);
          return file;
        }
      }
    } on FileSystemException catch (err) {
      throw ApiException('download_failed', 'no place to keep it (${err.runtimeType})');
    }

    final limit = size != null && size > 0 ? size : unnamedDownloadLimit;

    // Written to a temporary name and renamed, so a download interrupted
    // half-way cannot leave a truncated file that looks complete on the next
    // open. Rename is atomic within a directory.
    final temp = File('${file.path}.part');
    final watch = _watches[name] = _Stall(stall);
    if (_stopped.contains(name)) watch.stopNow();
    _failed.remove(name);
    _say();
    IOSink? sink;
    var done = false;
    try {
      final url = await watch.guard(_api.mediaUrl(chatId: chatId, key: key));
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
      final came = _receivedOf(name)..value = 0;
      // `addStream` pauses the network while the disk catches up, so the bytes
      // never pile up in memory.
      await watch.guard(sink.addStream(response.stream.map((chunk) {
        watch.moved();
        onBytes?.call(sort, chunk.length);
        received += chunk.length;
        came.value = received;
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
      await _written(name, sort, received);
      return file;
    } on ApiException {
      rethrow;
    } on FileSystemException catch (err) {
      throw ApiException('download_failed', 'could not keep the file (${err.runtimeType})');
    } on FormatException catch (err) {
      throw ApiException('download_failed', 'no address to fetch (${err.runtimeType})');
    } on TypeError catch (err) {
      throw ApiException('download_failed', 'no address to fetch (${err.runtimeType})');
    } catch (err) {
      throw watch.why('download did not finish (${err.runtimeType})');
    } finally {
      watch.stop();
      _watches.remove(name);
      if (!done) {
        if (!_stopped.contains(name)) _failed.add(name);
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
    _failed.clear();
    _taken.clear();
    final names = _files.keys.toList();
    _files.clear();
    final dir = await _cache();
    await for (final entry in dir.list(followLinks: false)) {
      try {
        await entry.delete(recursive: true);
      } on FileSystemException catch (err) {
        debugPrint('a downloaded file stayed (${err.runtimeType})');
      }
    }
    await _forget(names);
    _say();
  }

  // -------------------------------------------------------------------------
  // What is here
  // -------------------------------------------------------------------------

  /// Compares what is written down with what is in the folder: a file of an
  /// earlier version is written down, and one the phone has removed is not here.
  Future<void> _readFiles() => _filesRead ??= _readFilesOnce();

  Future<void> _readFilesOnce() async {
    try {
      final written = {
        for (final file in await store?.loadFiles() ?? const <KeptFile>[]) file.name: file,
      };
      final fresh = <KeptFile>[];
      await for (final entry in (await _cache()).list(followLinks: false)) {
        if (entry is! File) continue;
        final name = p.basename(entry.path);
        if (name.endsWith('.part')) {
          // Left by a run that was cut short.
          if (!_downloads.containsKey(p.basenameWithoutExtension(entry.path))) {
            await entry.delete();
          }
          continue;
        }
        if (_files.containsKey(name)) {
          written.remove(name);
          continue;
        }
        final known = written.remove(name);
        if (known != null) {
          _files[name] = known;
          continue;
        }
        final stat = await entry.stat();
        final file = (name: name, sort: _sortOf(name), size: stat.size, usedAt: stat.modified);
        _files[name] = file;
        fresh.add(file);
      }
      if (fresh.isNotEmpty) await store?.putFiles(fresh);
      if (written.isNotEmpty) await _forget(written.keys);
    } catch (err) {
      debugPrint('the downloads were not looked through (${err.runtimeType})');
    }
  }

  Future<void> _write(KeptFile file) async {
    _files[file.name] = file;
    try {
      await store?.putFiles([file]);
    } catch (err) {
      debugPrint('a download was not written down (${err.runtimeType})');
    }
  }

  Future<void> _forget(Iterable<String> names) async {
    try {
      await store?.removeFiles(names);
    } catch (err) {
      debugPrint('a removed download stayed written down (${err.runtimeType})');
    }
  }

  /// A new file is here.
  Future<void> _written(String name, LoadSort sort, int size) async {
    _failed.remove(name);
    await _write((name: name, sort: sort, size: size, usedAt: DateTime.now()));
    await _keepAtMost(butNot: name);
    _say();
  }

  /// Somebody looks at a file that was here. Written down once an hour.
  Future<void> _used(String name, LoadSort sort, int size) async {
    final now = DateTime.now();
    final held = _files[name];
    if (held != null && now.difference(held.usedAt) < const Duration(hours: 1)) return;
    await _write((name: name, sort: held?.sort ?? sort, size: size, usedAt: now));
  }

  void _onSettings() => unawaited(_keepAtMost());

  /// Removes the files that were used longest ago until the rest is no more
  /// than the person allows. [butNot] was just asked for.
  Future<void> _keepAtMost({String? butNot}) async {
    final most = settings?.keepAtMost;
    if (most == null) return;
    await _readFiles();
    var total = _files.values.fold(0, (sum, file) => sum + file.size);
    if (total <= most) return;
    final oldest = _files.values.toList()..sort((a, b) => a.usedAt.compareTo(b.usedAt));
    final going = <String>[];
    for (final file in oldest) {
      if (total <= most) break;
      if (file.name == butNot) continue;
      going.add(file.name);
      total -= file.size;
    }
    await _delete(going);
  }

  /// Removes downloads, and gives how many bytes that freed.
  Future<int> _delete(List<String> names) async {
    if (names.isEmpty) return 0;
    final folder = (await _cache()).path;
    final gone = <String>[];
    var freed = 0;
    for (final name in names) {
      final file = File(p.join(folder, name));
      try {
        if (await file.exists()) await file.delete();
        freed += _files.remove(name)?.size ?? 0;
        gone.add(name);
      } on FileSystemException catch (err) {
        debugPrint('a downloaded file stayed (${err.runtimeType})');
      }
    }
    await _forget(gone);
    _say();
    return freed;
  }

  /// How many bytes of downloads are on the phone, by sort. What waits to be
  /// sent is not among them.
  Future<Map<LoadSort, int>> onPhone() async {
    await _readFiles();
    final sums = {for (final sort in LoadSort.values) sort: 0};
    for (final file in _files.values) {
      sums[file.sort] = sums[file.sort]! + file.size;
    }
    return sums;
  }

  /// Removes the downloads of these sorts and gives how many bytes that freed.
  /// They can be had again from the server. What waits to be sent stays.
  Future<int> freeUp(Set<LoadSort> sorts) async {
    await _readFiles();
    return _delete([
      for (final file in _files.values)
        if (sorts.contains(file.sort)) file.name,
    ]);
  }

  void dispose() {
    settings?.removeListener(_onSettings);
    _noise.dispose();
  }

  /// The file for [key] when it is known to be here, without waiting for the
  /// disk.
  File? known(String key) {
    final name = _nameFor(key);
    final folder = _cacheDir;
    if (folder == null || !_files.containsKey(name)) return null;
    final file = File(p.join(folder.path, name));
    return file.existsSync() ? file : null;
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

  bool _stoppedNow = false;

  /// Somebody stopped it.
  void stopNow() {
    _stoppedNow = true;
    _timer?.cancel();
    if (!_expired.isCompleted) _expired.complete();
  }

  /// Why a transfer did not come to its end.
  ApiException why(String otherwise) => _stoppedNow
      ? const ApiException('stopped', 'somebody stopped it')
      : ApiException('network', otherwise);

  /// [work], or a 'network' failure once nothing has moved for [after].
  Future<T> guard<T>(Future<T> work) => Future.any<T>([
        // First, so that an end that was asked for is called that.
        expired.then<T>((_) => throw why('the transfer stood still')),
        work,
      ]);

  void stop() => _timer?.cancel();
}

class _Noise extends ChangeNotifier with SaysWhenStill {
  bool _disposed = false;

  void say() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

@immutable
class PickedMedia {
  const PickedMedia({
    required this.file,
    required this.name,
    required this.mime,
    required this.size,
    this.width,
    this.height,
    this.durationMs,
  });

  final File file;
  final String name;
  final String mime;
  final int size;

  /// Of a photo or a video as it is seen, when the phone could say.
  final int? width;
  final int? height;

  /// Of a video.
  final int? durationMs;

  bool get isLarge => size > MediaService.confirmAboveBytes;
}
