import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/photo_store.dart';

/// A false server for the address and a false storage for the file.
class Storage {
  Storage() {
    client = MockClient.streaming((request, body) async {
      await body.drain<void>();
      if (request.url.path == '/v1/photos/url') {
        asks.add(request.url.query);
        if (addressStatus != 200) {
          return reply(addressStatus,
              utf8.encode('{"error":{"code":"not_found","message":"photo not found"}}'));
        }
        return reply(
          200,
          utf8.encode(jsonEncode({
            'key': request.url.queryParameters['key'],
            'size': request.url.queryParameters['size'],
            'url': 'https://files.test/f${asks.length}',
            'expires_in': 3600,
          })),
        );
      }
      downloads.add(request.url.toString());
      return file();
    });
  }

  late final http.Client client;
  final asks = <String>[];
  final downloads = <String>[];
  int addressStatus = 200;
  http.StreamedResponse Function() file = () => reply(200, List.filled(1000, 7));

  static http.StreamedResponse reply(int status, List<int> bytes, {int? length}) =>
      http.StreamedResponse(Stream.value(bytes), status, contentLength: length ?? bytes.length);
}

void main() {
  late Directory root;
  late Directory folder;
  late Storage storage;
  late DateTime now;
  late PhotoStore store;

  setUp(() {
    root = Directory.systemTemp.createTempSync('photos');
    folder = Directory('${root.path}/photos');
    storage = Storage();
    now = DateTime(2026, 12, 27, 12);
    store = PhotoStore(
      ApiClient(baseUrl: 'https://api.test', client: storage.client)..accessToken = 't',
      folder: () async => folder,
      now: () => now,
    );
  });

  tearDown(() => root.deleteSync(recursive: true));

  List<String> kept() => folder.existsSync()
      ? (folder.listSync().map((f) => f.uri.pathSegments.last).toList()..sort())
      : <String>[];

  /// A download that breaks after its first bytes.
  http.StreamedResponse broken() => http.StreamedResponse(
        () async* {
          yield List.filled(100, 7);
          throw const SocketException('gone');
        }(),
        200,
        contentLength: 1000,
      );

  test('is fetched once and kept by key and size', () async {
    final small = await store.file('photo/a', PhotoSize.small);
    expect(small!.readAsBytesSync(), List.filled(1000, 7));
    expect(storage.asks.single, 'key=photo%2Fa&size=small');
    await store.file('photo/a', PhotoSize.large);
    expect(kept(), ['photo_a_large.jpg', 'photo_a_small.jpg']);

    await store.file('photo/a', PhotoSize.small);
    expect(storage.asks, hasLength(2));
    expect(storage.downloads, hasLength(2));
  });

  test('two that ask at once share one download', () async {
    final both = await Future.wait([
      store.file('photo/a', PhotoSize.small),
      store.file('photo/a', PhotoSize.small),
    ]);
    expect(both[0]!.path, both[1]!.path);
    expect(storage.asks, hasLength(1));
    expect(storage.downloads, hasLength(1));
  });

  test('the address is asked for once an hour', () async {
    storage.file = broken;
    expect(await store.file('photo/a', PhotoSize.small), isNull);
    now = now.add(const Duration(minutes: 59));
    expect(await store.file('photo/a', PhotoSize.small), isNull);
    expect(storage.asks, hasLength(1));
    now = now.add(const Duration(minutes: 2));
    storage.file = () => Storage.reply(200, [1, 2, 3]);
    expect(await store.file('photo/a', PhotoSize.small), isNotNull);
    expect(storage.asks, hasLength(2));
    expect(storage.downloads.last, 'https://files.test/f2');
  });

  test('a download that breaks leaves no part of a file', () async {
    storage.file = broken;
    expect(await store.file('photo/a', PhotoSize.small), isNull);
    expect(kept(), isEmpty);
  });

  test('a download that ends early is not kept', () async {
    storage.file = () => Storage.reply(200, List.filled(100, 7), length: 1000);
    expect(await store.file('photo/a', PhotoSize.small), isNull);
    expect(kept(), isEmpty);
  });

  test('more than 200 KB is not kept', () async {
    storage.file = () => Storage.reply(200, List.filled(PhotoStore.maxBytes + 1, 7));
    expect(await store.file('photo/a', PhotoSize.large), isNull);
    expect(kept(), isEmpty);
    storage.file = () => Storage.reply(200, List.filled(PhotoStore.maxBytes, 7));
    expect(await store.file('photo/a', PhotoSize.large), isNotNull);
  });

  test('a refused address is asked for again', () async {
    storage.file = () => Storage.reply(403, [1]);
    expect(await store.file('photo/a', PhotoSize.small), isNull);
    storage.file = () => Storage.reply(200, [1, 2, 3]);
    expect(await store.file('photo/a', PhotoSize.small), isNotNull);
    expect(storage.asks, hasLength(2));
  });

  test('a photo that may not be seen is null', () async {
    storage.addressStatus = 404;
    expect(await store.file('photo/a', PhotoSize.small), isNull);
    expect(storage.downloads, isEmpty);
  });

  test('clear removes every file and address', () async {
    await store.file('photo/a', PhotoSize.small);
    await store.clear();
    expect(folder.existsSync(), isFalse);
    await store.file('photo/a', PhotoSize.small);
    expect(storage.asks, hasLength(2));
  });

  test('a download under way when the store is cleared leaves nothing', () async {
    final gate = Completer<void>();
    final started = Completer<void>();
    storage.file = () => http.StreamedResponse(
          () async* {
            started.complete();
            await gate.future;
            yield [1, 2, 3];
          }(),
          200,
          contentLength: 3,
        );
    final running = store.file('photo/a', PhotoSize.small);
    await started.future;
    await store.clear();
    gate.complete();
    expect(await running, isNull);
    expect(kept(), isEmpty);
  });

  test('forget drops both sizes of one key', () async {
    await store.file('photo/a', PhotoSize.small);
    await store.file('photo/a', PhotoSize.large);
    await store.file('photo/b', PhotoSize.small);
    await store.forget('photo/a');
    expect(kept(), ['photo_b_small.jpg']);
  });
}
