import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/phone.dart';

const _channel = MethodChannel('sakina/phone');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final asked = <MethodCall>[];

  void answer(Object? Function(MethodCall call) reply) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      asked.add(call);
      return reply(call);
    });
  }

  setUp(asked.clear);
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null);
  });

  test('with no native half every question has a quiet answer', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final about = await Phone.about();
    expect(about.platform, 'android');
    expect(about.name, 'Android');
    expect(about.attestationSource, isNull);
    expect(about.attestationValue, isNull);
    expect(await Phone.openFile(path: '/x', mime: 'text/plain'), isFalse);
    expect(await Phone.reduceTransparency(), isFalse);
    await Phone.keepOutOfBackups('/x');
  });

  test('a clean JPEG cannot be made up where there is no native half', () {
    expect(
      () => Phone.cleanJpeg(path: '/x', longestSide: 160, maxBytes: 15000),
      throwsA(isA<MissingPluginException>()),
    );
  });

  test('the attestation is named for the platform it came from', () async {
    answer((_) => {'name': 'Redmi A3', 'attestation': 'abc'});

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    var about = await Phone.about();
    expect(about.name, 'Redmi A3');
    expect(about.attestationSource, 'android_id');
    expect(about.attestationValue, 'abc');

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    about = await Phone.about();
    expect(about.platform, 'ios');
    expect(about.attestationSource, 'ios_vendor_id');
  });

  test('a long name is cut at forty whole characters', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    answer((_) => {'name': '${'x' * 39}\u{1F4F1}tail', 'attestation': ''});
    final about = await Phone.about();
    expect(about.name, '${'x' * 39}\u{1F4F1}');
    expect(about.name.runes.length, 40);
    expect(about.attestationSource, isNull);
  });

  test('about does not throw when the native side fails', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    answer((_) => throw PlatformException(code: 'broken'));
    expect((await Phone.about()).name, 'iPhone');
  });

  test('what only an iPhone does is not asked of Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    answer((_) => true);
    await Phone.keepOutOfBackups('/x');
    expect(await Phone.reduceTransparency(), isFalse);
    expect(asked, isEmpty);

    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await Phone.keepOutOfBackups('/x');
    expect(await Phone.reduceTransparency(), isTrue);
    expect(asked.map((c) => c.method),
        ['keepOutOfBackups', 'reduceTransparency']);
  });

  test('cleanJpeg passes what it was given and returns the bytes', () async {
    answer((_) => Uint8List.fromList([1, 2, 3]));
    final bytes = await Phone.cleanJpeg(
      path: '/p.heic',
      longestSide: 640,
      maxBytes: 150000,
    );
    expect(bytes, [1, 2, 3]);
    expect(asked.single.arguments,
        {'path': '/p.heic', 'longestSide': 640, 'maxBytes': 150000});
  });
}
