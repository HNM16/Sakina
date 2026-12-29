// The files on the phone: how far one is, what is here by sort, what is freed,
// and a photo that came after Android had closed the app.
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

class _Storage extends http.BaseClient {
  int asked = 0;

  /// The bytes of a file by its key. Null answers 404.
  FutureOr<List<int>?> Function(String key) file = (_) => List.filled(100, 1);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.host != 'storage') {
      final key = request.url.queryParameters['key']!;
      final said = answer({'url': '${Uri.https('storage', '/get', {'key': key})}'});
      return http.StreamedResponse(Stream.value(said.bodyBytes), 200);
    }
    asked += 1;
    final trigger = (request as http.Abortable).abortTrigger!;
    final bytes = await Future.any<List<int>?>([
      Future.sync(() => file(request.url.queryParameters['key']!)),
      trigger.then((_) => throw http.RequestAbortedException()),
    ]);
    return http.StreamedResponse(
        bytes == null ? const Stream.empty() : Stream.value(bytes), bytes == null ? 404 : 200);
  }
}

const _pickerChannel = MethodChannel('plugins.flutter.io/image_picker');

/// The phone's half of the picker.
class _Picker {
  /// The file somebody chooses now, and the one that came too late.
  String? chosen;
  String? late;
  Map<Object?, Object?>? asked;

  /// Android closes the app under the camera: the answer never comes.
  bool closesTheApp = false;

  Future<Object?> answer(MethodCall call) async {
    if (call.method == 'retrieve') {
      return late == null ? null : {'type': 'image', 'path': late};
    }
    asked = call.arguments as Map<Object?, Object?>;
    if (closesTheApp) await Completer<void>().future;
    return chosen;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTestDatabases();
  late Directory folder;
  late _Storage storage;
  late LocalStore store;
  late SakinaSettings settings;
  late MediaService media;

  MediaService service() => MediaService(
        ApiClient(baseUrl: 'https://test', client: storage)..accessToken = 'access',
        cacheFolder: () async => Directory(p.join(folder.path, 'cache')).create(),
        ownFolder: () async => Directory(p.join(folder.path, 'own')).create(),
        store: store,
        settings: settings,
      );

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('sakina_media_store_');
    storage = _Storage();
    store = await LocalStore.open(name: newDatabase());
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues({});
    settings = await SakinaSettings.open();
    media = service();
  });
  tearDown(() async {
    media.dispose();
    await store.close();
    await folder.delete(recursive: true);
  });

  Future<void> load(String key, LoadSort sort) => media.load(key, sort: sort, bytes: 100);
  Matcher fails(String code) =>
      throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

  test('how far a file is, and that somebody stopped it', () async {
    const key = 'chat/c1/image/a.jpg';
    final states = <LoadState>[];
    media.loading.addListener(() {
      final state = media.stateOf(key);
      if (states.lastOrNull != state) states.add(state);
    });
    expect(media.stateOf(key), LoadState.absent);

    storage.file = (_) => null;
    await expectLater(load(key, LoadSort.photos), fails('download_failed'));
    expect(media.stateOf(key), LoadState.failed);

    storage.file = (_) => Completer<List<int>>().future;
    final waited = expectLater(load(key, LoadSort.photos), fails('stopped'));
    expect(media.stateOf(key), LoadState.loading);
    await pumpEventQueue();
    await media.stopLoading(key);
    await waited;
    expect(media.stateOf(key), LoadState.absent, reason: 'nothing went wrong with it');

    storage.file = (_) => List.filled(100, 1);
    // Two who ask for it at once share it.
    final asked = storage.asked;
    await Future.wait([load(key, LoadSort.photos), load(key, LoadSort.photos)]);
    expect(storage.asked, asked + 1);
    expect(media.stateOf(key), LoadState.here);
    expect(states, [
      LoadState.loading,
      LoadState.failed,
      LoadState.loading,
      LoadState.absent,
      LoadState.loading,
      LoadState.here,
    ]);
    // The app remembers it at its next start.
    media.dispose();
    media = service()..stateOf(key);
    await media.onPhone();
    expect(media.stateOf(key), LoadState.here);
  });

  test('what is here by sort, and what is freed', () async {
    await load('chat/c1/image/a.jpg', LoadSort.photos);
    await load('chat/c1/image/b.jpg', LoadSort.photos);
    await load('chat/c1/video/c.mp4', LoadSort.videos);
    await load('chat/c1/file/d.m4a', LoadSort.voice);
    final waits = File(p.join(folder.path, 'waits.jpg'))..writeAsBytesSync([1, 2]);
    final name = await media.keep(
      PickedMedia(file: waits, name: 'waits.jpg', mime: 'image/jpeg', size: 2),
      id: 'm',
    );
    const all = {LoadSort.photos: 200, LoadSort.videos: 100, LoadSort.files: 0, LoadSort.voice: 100};
    expect(await media.onPhone(), all);
    media.dispose();
    media = service();
    expect(await media.onPhone(), all);

    expect(await media.freeUp({LoadSort.photos, LoadSort.files}), 200);
    expect(await media.onPhone(), {...all, LoadSort.photos: 0});
    expect(await media.isCached('chat/c1/image/a.jpg'), isFalse);
    expect(await media.freeUp(LoadSort.values.toSet()), 200);
    expect((await media.onPhone()).values.toSet(), {0});
    // What waits to be sent is not among them and stays.
    expect(await media.waiting(name), isNotNull);
  });

  test('when there is too much, what was used longest ago goes first', () async {
    await settings.setKeepAtMost(250);
    final now = DateTime.now();
    for (final (name, hours) in [('chat_c1_image_old.jpg', 3), ('chat_c1_image_older.jpg', 5)]) {
      final file = File(p.join(folder.path, 'cache', 'media', name))..parent.createSync(recursive: true);
      file.writeAsBytesSync(List.filled(100, 1));
      await store.putFiles([
        (name: name, sort: LoadSort.photos, size: 100, usedAt: now.subtract(Duration(hours: hours))),
      ]);
    }
    media.dispose();
    media = service();
    final cache = await media.onPhone();
    expect(cache[LoadSort.photos], 200, reason: 'the folder of the test is the one of the app');

    await load('chat/c1/image/new.jpg', LoadSort.photos);
    expect(await media.onPhone(), containsPair(LoadSort.photos, 200));
    expect([for (final file in await store.loadFiles()) file.name], 
        unorderedEquals(['chat_c1_image_old.jpg', 'chat_c1_image_new.jpg']));

    // Looked at again, the old one is the newest.
    final asked = storage.asked;
    await load('chat/c1/image/old.jpg', LoadSort.photos);
    expect(storage.asked, asked);
    await settings.setKeepAtMost(100);
    await pumpEventQueue(times: 200);
    await media.onPhone();
    expect([for (final file in await store.loadFiles()) file.name], ['chat_c1_image_old.jpg']);

    await settings.setKeepAtMost(null);
    await load('chat/c1/image/x.jpg', LoadSort.photos);
    await load('chat/c1/image/y.jpg', LoadSort.photos);
    expect(await media.onPhone(), containsPair(LoadSort.photos, 300));
  });

  test('the limits of the server are known before anything is sent', () {
    const megabyte = 1024 * 1024;
    expect(media.sizeLimit('image/jpeg'), 12 * megabyte);
    expect(media.sizeLimit('video/mp4'), 64 * megabyte);
    expect(media.sizeLimit('application/pdf'), 100 * megabyte);
  });

  group('A photo', () {
    late _Picker picker;
    setUp(() {
      picker = _Picker();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pickerChannel, picker.answer);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
    });
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_pickerChannel, null);
    });

    test('is taken as it is, without asking the phone where it was made', () async {
      picker.chosen = (File(p.join(folder.path, 'акс.png'))..writeAsBytesSync([1, 2, 3])).path;
      final picked = await media.pickImage(fromCamera: false, chatId: 'c1');
      expect((picked!.name, picked.mime, picked.size), ('акс.png', 'image/png', 3));
      expect(picker.asked!['maxWidth'], isNull);
      expect(picker.asked!['imageQuality'], isNull);
      expect(picker.asked!['requestFullMetadata'], isFalse);
      // It came, so nothing is late.
      expect(await media.takeLostPhoto(), isNull);
    });

    test('that came after the app was closed is for the chat it was taken in, once', () async {
      final file = File(p.join(folder.path, 'late.jpg'))..writeAsBytesSync([1, 2, 3]);
      picker.late = file.path;
      expect(await media.takeLostPhoto(), isNull, reason: 'nobody opened the camera from a chat');

      picker.closesTheApp = true;
      unawaited(media.pickImage(fromCamera: true, chatId: 'c1'));
      while (picker.asked == null) {
        await pumpEventQueue();
      }
      final next = service();
      addTearDown(next.dispose);
      final late = await next.takeLostPhoto();
      expect((late!.chatId, late.photo.size), ('c1', 3));
      expect(await next.takeLostPhoto(), isNull);
    });

    test('is made smaller by the phone, and one it cannot read says so', () async {
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel('sakina/phone');
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final file = File(p.join(folder.path, 'big.heic'))..writeAsBytesSync(List.filled(900, 1));
      final made = File(p.join(folder.path, 'made'))..writeAsBytesSync([1, 2, 3, 4]);
      MethodCall? call;
      messenger.setMockMethodCallHandler(channel, (asked) async {
        call = asked;
        return {'path': made.path, 'width': 2048, 'height': 1536};
      });
      final photo = PickedMedia(file: file, name: 'big.heic', mime: 'image/heic', size: 900);
      final smaller = await media.smaller(photo);
      expect(call!.method, 'smallerPicture');
      expect(call!.arguments, {'path': file.path, 'longestSide': 2048, 'quality': 82});
      expect((smaller.name, smaller.mime, smaller.size, smaller.width, smaller.height),
          ('big.jpg', 'image/jpeg', 4, 2048, 1536));

      messenger.setMockMethodCallHandler(
          channel, (_) async => throw PlatformException(code: 'unreadable'));
      await expectLater(media.smaller(photo), fails('upload_failed'));
      // A moving picture would stand still.
      final moving = PickedMedia(file: file, name: 'a.gif', mime: 'image/gif', size: 900);
      expect(await media.smaller(moving), same(moving));
    });
  });
}
