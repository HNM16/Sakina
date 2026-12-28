import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/settings.dart';

import '../fakes.dart';

const megabyte = 1024 * 1024;

/// Answers the server's part and leaves the storage part to [storage].
class Storage extends http.BaseClient {
  Storage(this.storage);

  final Future<http.StreamedResponse> Function(http.BaseRequest request) storage;
  int stored = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    if (request.url.host == 'storage') {
      stored += 1;
      return storage(request);
    }
    final body = request.url.path.endsWith('/upload')
        ? {
            'key': 'chat/c1/file/k.bin',
            'url': 'http://storage/put',
            'method': 'PUT',
            'headers': <String, String>{},
            'kind': 'file',
            'max_size': 100 * megabyte,
          }
        : {'url': 'http://storage/get'};
    final answered = answer(body);
    return Future.value(http.StreamedResponse(
        Stream.value(answered.bodyBytes), answered.statusCode));
  }
}

/// [count] pieces of one megabyte, each made when it is asked for.
Stream<List<int>> pieces(int count, void Function() made) async* {
  for (var i = 0; i < count; i += 1) {
    made();
    yield Uint8List(megabyte);
  }
}

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sakina_media_');
  });
  tearDown(() => root.delete(recursive: true));

  MediaService service(Storage storage) => MediaService(
        ApiClient(baseUrl: 'http://test', client: storage)
          ..accessToken = 'access',
        cacheFolder: () async => root,
      );

  List<String> kept() => root
      .listSync(recursive: true)
      .whereType<File>()
      .map((f) => f.path.split('/').last)
      .toList();

  Matcher fails(String code) =>
      throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

  test('a file of 30 MB is sent a piece at a time', () async {
    final file = File('${root.path}/big.bin');
    final handle = await file.open(mode: FileMode.write);
    await handle.truncate(30 * megabyte);
    await handle.close();

    var progress = 0.0;
    var progressAtFirstPiece = 1.0;
    var sent = 0;
    var largest = 0;
    final media = service(Storage((request) async {
      final body = StreamIterator(request.finalize());
      expect(await body.moveNext(), isTrue);
      // The rest of the file waits to be asked for.
      await Future<void>.delayed(const Duration(milliseconds: 100));
      progressAtFirstPiece = progress;
      do {
        sent += body.current.length;
        largest = math.max(largest, body.current.length);
      } while (await body.moveNext());
      return http.StreamedResponse(const Stream.empty(), 200);
    }));

    final payload = await media.upload(
      chatId: 'c1',
      media: PickedMedia(
          file: file,
          name: 'big.bin',
          mime: 'application/octet-stream',
          size: 30 * megabyte),
      onProgress: (value) => progress = value,
    );

    expect(sent, 30 * megabyte);
    expect(largest, lessThanOrEqualTo(megabyte));
    expect(progressAtFirstPiece, lessThan(0.1));
    expect(progress, 1);
    expect(payload['key'], 'chat/c1/file/k.bin');
  });

  test('a refused upload is upload_failed, a lost one network', () async {
    final file = File('${root.path}/small.bin')..writeAsBytesSync([1, 2, 3]);
    final picked = PickedMedia(
        file: file, name: 'small.bin', mime: 'text/plain', size: 3);
    final refused = service(Storage((request) async {
      await request.finalize().drain<void>();
      return http.StreamedResponse(const Stream.empty(), 403);
    }));
    await expectLater(
        refused.upload(chatId: 'c1', media: picked), fails('upload_failed'));

    final lost = service(
        Storage((request) async => throw http.ClientException('gone')));
    await expectLater(
        lost.upload(chatId: 'c1', media: picked), fails('network'));
  });

  for (final (name, size, limit) in [
    ('past the size its message names', 3 * megabyte, 3),
    ('past 100 MB when no size is named', null, 100),
  ]) {
    test('a download that grows $name stops and leaves nothing', () async {
      var made = 0;
      final media = service(Storage((request) async =>
          http.StreamedResponse(pieces(1000, () => made += 1), 200)));

      await expectLater(
        media.localFile(chatId: 'c1', key: 'chat/c1/file/a.bin', size: size),
        fails('file_too_large'),
      );
      expect(made, lessThanOrEqualTo(limit + 3));
      expect(kept(), isEmpty);
    });
  }

  test('a download that stops half way leaves nothing', () async {
    final media = service(Storage((request) async => http.StreamedResponse(
          () async* {
            yield Uint8List(1000);
            throw http.ClientException('gone');
          }(),
          200,
        )));

    await expectLater(
        media.localFile(chatId: 'c1', key: 'chat/c1/file/a.bin', size: 5000),
        fails('network'));
    expect(kept(), isEmpty);
  });

  test('a refused download is download_failed', () async {
    final media = service(Storage(
        (request) async => http.StreamedResponse(const Stream.empty(), 404)));

    await expectLater(media.localFile(chatId: 'c1', key: 'chat/c1/file/a.bin'),
        fails('download_failed'));
    expect(kept(), isEmpty);
  });

  test('a failure says what kind it is, in a few words of our own', () async {
    final file = File('${root.path}/small.bin')..writeAsBytesSync([1, 2, 3]);
    PickedMedia picked(File file) => PickedMedia(
        file: file, name: 'small.bin', mime: 'text/plain', size: 3);
    final lost = service(Storage((request) async =>
        throw http.ClientException('gone', request.url)));
    final reading = service(Storage((request) async {
      await request.finalize().drain<void>();
      return http.StreamedResponse(const Stream.empty(), 200);
    }));

    for (final attempt in <Future<void> Function()>[
      () => lost.upload(chatId: 'c1', media: picked(file)),
      () => lost.localFile(chatId: 'c1', key: 'chat/c1/file/a.bin', size: 3),
      () => reading.upload(
          chatId: 'c1', media: picked(File('${root.path}/not there.bin'))),
    ]) {
      await expectLater(
        attempt(),
        throwsA(isA<ApiException>().having((e) => '$e', 'what it says',
            isNot(anyOf(contains('storage/'), contains(root.path))))),
      );
    }
  });

  test('one key asked for twice at once is loaded once, under its name',
      () async {
    final storage = Storage((request) async =>
        http.StreamedResponse(Stream.value(Uint8List(10)), 200));
    final media = service(storage);

    final both = await Future.wait([
      media.localFile(chatId: 'c1', key: 'chat/c1/file/a.pdf', size: 10),
      media.localFile(chatId: 'c1', key: 'chat/c1/file/a.pdf', size: 10),
    ]);
    await media.localFile(chatId: 'c1', key: 'chat/c1/file/a.pdf', size: 10);

    expect(storage.stored, 1);
    expect(both.first.path, both.last.path);
    expect(kept(), ['chat_c1_file_a.pdf']);
    expect((await media.onPhone())[LoadSort.files], 10);

    await media.clearCache();
    expect(kept(), isEmpty);
    expect(media.known('chat/c1/file/a.pdf'), isNull);
    expect((await media.onPhone())[LoadSort.files], 0);
  });
}
