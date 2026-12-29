// What the app uses of the mobile network: the bytes, the days, the limit, and
// what may load by itself.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/data_use.dart';
import 'package:sakina/src/local_store.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/network.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

/// Weighs everything that goes in and out, as a server does.
class _Scales extends http.BaseClient {
  _Scales(this.server);

  final FakeServer server;
  int words = 0;
  final files = <String, int>{};
  List<int> download = List.filled(5000, 7);

  static int _lines(Map<String, String> headers) =>
      headers.entries.fold(0, (sum, h) => sum + utf8.encode('${h.key}: ${h.value}\r\n').length);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.host == 'storage') {
      final body = await request.finalize().toBytes();
      final kind = request.url.pathSegments.last;
      final down = request.method == 'GET' ? download : const <int>[];
      files[kind] = (files[kind] ?? 0) + body.length + down.length;
      return http.StreamedResponse(Stream.value(down), 200);
    }
    final target = request.url.hasQuery ? '${request.url.path}?${request.url.query}' : request.url.path;
    final answered = await http.Response.fromStream(await server.client.send(request));
    words += utf8.encode('${request.method} $target HTTP/1.1\r\n\r\n').length +
        _lines(request.headers) +
        (request is http.Request ? request.bodyBytes.length : 0) +
        utf8.encode('HTTP/1.1 ${answered.statusCode} \r\n\r\n').length +
        _lines(answered.headers) +
        answered.bodyBytes.length;
    return http.StreamedResponse(Stream.value(answered.bodyBytes), answered.statusCode,
        headers: answered.headers);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  useTestDatabases();

  Future<(DataUse, SakinaSettings, PhoneNetwork, LocalStore)> open({
    NetworkKind kind = NetworkKind.mobile,
    DateTime Function()? now,
    Map<String, Object> saved = const {},
  }) async {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(saved);
    final settings = await SakinaSettings.open();
    final network = PhoneNetwork.silent(kind);
    final store = await LocalStore.open(name: newDatabase());
    final use = DataUse(store: store, settings: settings, network: network, now: now);
    await use.load();
    return (use, settings, network, store);
  }

  test('what is counted on a mobile network is what the server sent and got, by sort', () async {
    final (use, settings, network, store) = await open();
    final server = FakeServer()..chats = [chat('c1', lastSeq: 1, last: message(1))];
    server.onRequest = (request) {
      if (request.url.path == '/v1/media/url') {
        final kind = request.url.queryParameters['key']!.split('/')[2];
        return answer({'url': 'https://storage/$kind'});
      }
      if (request.url.path != '/v1/media/upload') return null;
      final mime = (jsonDecode(request.body) as Json)['mime'] as String;
      final kind = MediaService.kindFor(mime);
      return answer({
        'key': 'chat/c1/$kind/${server.requests.length}',
        'url': 'https://storage/$kind',
        'method': 'PUT',
        'headers': <String, String>{},
        'kind': kind,
        'max_size': 1 << 20,
      });
    };
    final scales = _Scales(server);
    final api = ApiClient(baseUrl: 'https://test', client: scales, onBytes: use.countWords)
      ..accessToken = 'access';
    final folder = await Directory.systemTemp.createTemp('sakina_use_');
    addTearDown(() => folder.delete(recursive: true));
    final media = MediaService(api,
        cacheFolder: () async => folder, store: store, settings: settings, onBytes: use.count);

    Future<void> everything() async {
      await api.listChats();
      final file = File(p.join(folder.path, 'up'))..writeAsBytesSync(List.filled(3000, 1));
      for (final mime in ['image/jpeg', 'video/mp4', 'application/pdf']) {
        await media.upload(
          chatId: 'c1',
          media: PickedMedia(file: file, name: 'номи файл', mime: mime, size: 3000),
        );
      }
      await media.load('chat/c1/image/${server.requests.length}', sort: LoadSort.photos);
      await media.load('chat/c1/file/${server.requests.length}', sort: LoadSort.voice);
    }

    await everything();
    expect(scales.files, {'image': 8000, 'video': 3000, 'file': 8000});
    expect({for (final sort in LoadSort.values) sort: use.of(sort)}, {
      LoadSort.photos: 8000,
      LoadSort.videos: 3000,
      LoadSort.files: 3000,
      LoadSort.voice: 5000,
    });
    expect(use.words, scales.words);
    expect(use.total, 19000 + scales.words);

    // On Wi-Fi nothing is counted.
    final before = use.total;
    network.heard('wifi');
    await everything();
    expect(use.total, before);

    // It is there at the next start.
    await use.write();
    final later = DataUse(store: store, settings: settings, network: network);
    await later.load();
    expect((later.of(LoadSort.voice), later.words, later.total), (5000, use.words, before));
  });

  testWidgets('every frame of the socket is counted, both ways', (tester) async {
    final server = FakeServer()..chats = [chat('c1')];
    var counted = 0;
    final socket =
        SocketClient(wsUrl: 'wss://test/ws', open: server.open, onBytes: (n) => counted += n);
    await socket.connect(token: 'access', deviceId: 'телефон');
    await settle(tester);
    final out = utf8.encode(jsonEncode(server.heard.single)).length;
    final back = utf8.encode(jsonEncode({
      't': 'ready',
      'd': {'user': user(me), 'server_time': 1754553600000, 'chats': server.chats},
    })).length;
    expect(counted, out + back);
    await socket.dispose();
  });

  test('a bundle is thirty days from the day it began, a month without one', () {
    ({DateTime since, DateTime until}) of(DateTime day, [DateTime? bundle]) =>
        DataUse.periodOf(day, bundle);
    expect(of(DateTime(2026, 12, 27)), (since: DateTime(2026, 12), until: DateTime(2027)));
    final bundle = DateTime(2026, 11, 10);
    expect(of(DateTime(2026, 11, 10), bundle), (since: bundle, until: DateTime(2026, 12, 10)));
    expect(of(DateTime(2026, 12, 9), bundle).since, bundle);
    expect(of(DateTime(2026, 12, 10), bundle),
        (since: DateTime(2026, 12, 10), until: DateTime(2027, 1, 9)));
    // One that begins in the future is in the thirty days before it.
    expect(of(DateTime(2026, 11, 9), bundle).until, bundle);
  });

  test('a new period begins at nothing, and an old one comes back with its days', () async {
    var today = DateTime(2026, 12, 31, 23, 50);
    final (use, settings, _, _) = await open(now: () => today);
    use.count(LoadSort.photos, 100);
    expect(use.total, 100);
    today = DateTime(2027, 1, 1, 0, 10);
    expect(use.total, 0);
    use.count(LoadSort.photos, 7);
    expect(use.total, 7);
    expect(use.since, DateTime(2027));

    // The bundle began before New Year, so both days are in it.
    await settings.setBundleStart(DateTime(2026, 12, 20));
    await use.load();
    expect(use.total, 107);
    expect(use.until, DateTime(2027, 1, 19));
  });

  test('the limit: what is left, when it is near and when it is over', () async {
    final (use, settings, _, _) = await open(now: () => DateTime(2026, 12, 10));
    use.count(LoadSort.photos, 500);
    expect((use.left, use.near, use.over), (null, false, false));
    await settings.setMonthLimit(1000);
    expect((use.left, use.near, use.over), (500, false, false));
    use.count(LoadSort.files, 399);
    expect((use.left, use.near), (101, false));
    use.count(LoadSort.files, 1);
    expect((use.left, use.near, use.over), (100, true, false));
    use.count(LoadSort.files, 500);
    expect((use.left, use.near, use.over), (0, true, true));
  });

  test('what may load by itself', () async {
    final (use, settings, network, _) =
        await open(kind: NetworkKind.wifi, now: () => DateTime(2026, 12, 10));
    Set<LoadSort> may() => {
          for (final sort in LoadSort.values)
            if (use.mayLoadByItself(sort)) sort,
        };
    const both = {LoadSort.photos, LoadSort.voice};
    expect(may(), both);
    // A network that was not named counts as a mobile one.
    for (final word in ['mobile', 'what']) {
      network.heard(word);
      expect(may(), {LoadSort.voice}, reason: 'the choice until somebody chooses');
      await settings.setAutoLoad(AutoLoad.voicesAndPhotos);
      expect(may(), both);
      await settings.setAutoLoad(AutoLoad.nothing);
      expect(may(), isEmpty);
      await settings.setAutoLoad(AutoLoad.voices);
    }
    network.heard('mobile');
    await settings.setMonthLimit(1000);
    expect(may(), {LoadSort.voice});
    use.count(LoadSort.photos, 900);
    expect(may(), isEmpty, reason: 'a tenth of the limit is left');
    await use.setAutoLoad(AutoLoad.voicesAndPhotos);
    expect(may(), both, reason: 'the person chose again');
    expect(settings.autoLoad, AutoLoad.voices, reason: 'and the first answer waits');
    expect(settings.autoLoadLow(DateTime(2027, 1)), isNull);
    network.heard('wifi');
    expect(may(), both);
    network.heard('none');
    expect(may(), isEmpty);
  });

  test('the settings are kept, and those of the phone outlive a sign-out', () async {
    final (_, settings, _, _) = await open();
    expect(settings.keepAtMost, 500 * 1024 * 1024);
    await settings.setAutoLoad(AutoLoad.voicesAndPhotos);
    await settings.setMonthLimit(5);
    await settings.setBundleStart(DateTime(2026, 12, 3, 14));
    await settings.setKeepAtMost(null);
    await settings.rememberSite('Example.tj');
    await settings.markAskedAboutAlerts();

    SharedPreferences.resetStatic();
    final again = await SakinaSettings.open();
    expect((again.autoLoad, again.monthLimit, again.bundleStart, again.keepAtMost),
        (AutoLoad.voicesAndPhotos, 5, DateTime(2026, 12, 3), null));
    expect((again.knowsSite('example.tj'), again.askedAboutAlerts), (true, true));

    await again.clear();
    expect((again.knowsSite('example.tj'), again.askedAboutAlerts), (false, false));
    expect((again.monthLimit, again.keepAtMost), (5, null));
  });
}
