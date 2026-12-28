// What the Android and iPhone folders must go on saying. Read from the files:
// nothing here needs an SDK, a Mac or a phone.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String read(String path) => File(path).readAsStringSync();

/// XML without its comments, so that a sentence about a setting does not count
/// as the setting.
String xml(String path) =>
    read(path).replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

/// Enough of a property list reader for ours.
Object plist(String path) {
  final tags = RegExp(
    r'<(dict|array)\s*/>|</?(dict|array)>|<(true|false)\s*/>|'
    r'<(key|string|integer)>(.*?)</\4>|<string\s*/>',
    dotAll: true,
  );
  final open = <Object>[];
  final keys = <String?>[];
  Object? root;

  void put(Object value) {
    if (open.isEmpty) {
      root = value;
      return;
    }
    final top = open.last;
    if (top is Map<String, Object>) {
      top[keys.last!] = value;
    } else {
      (top as List<Object>).add(value);
    }
  }

  for (final tag in tags.allMatches(xml(path))) {
    final text = tag[0]!;
    if (tag[1] != null) {
      put(tag[1] == 'dict' ? <String, Object>{} : <Object>[]);
    } else if (tag[2] != null) {
      if (text.startsWith('</')) {
        open.removeLast();
        keys.removeLast();
      } else {
        final Object made =
            tag[2] == 'dict' ? <String, Object>{} : <Object>[];
        put(made);
        open.add(made);
        keys.add(null);
      }
    } else if (tag[3] != null) {
      put(tag[3] == 'true');
    } else if (tag[4] == 'key') {
      keys[keys.length - 1] = tag[5];
    } else {
      put(tag[5] ?? '');
    }
  }
  return root!;
}

/// The source files of a platform folder, what a build writes left out.
Iterable<File> sources(String folder) => Directory(folder)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => !RegExp(
          r'/(build|\.gradle|\.kotlin|\.cxx|Pods|ephemeral|\.symlinks)/|'
          r'GeneratedPluginRegistrant|local\.properties|\.png$|\.jar$|'
          r'gradlew|\.iml$|Generated\.xcconfig|flutter_export_environment',
        ).hasMatch(f.path));

void main() {
  const main = 'android/app/src/main';
  const runner = 'ios/Runner';
  const languages = ['ru', 'tg', 'en'];

  test('the id is written in one place on each platform', () {
    List<String> holding(String folder) => [
          for (final file in sources(folder))
            if (file.readAsStringSync().contains('tj.sakina.app')) file.path,
        ];
    expect(holding('android'), ['android/app/build.gradle.kts']);
    expect(holding('ios'), ['ios/Flutter/Sakina.xcconfig']);
  });

  test('the trial build has its own id, chosen from the entry point', () {
    final gradle = read('android/app/build.gradle.kts');
    expect(gradle, contains('findProperty("target")'));
    expect(gradle, contains('"main_demo.dart"'));
    expect(gradle, contains(r'if (isDemo) "$sakinaId.demo" else sakinaId'));
  });

  test('the bundle and the APK of each processor have one version code', () {
    expect(read('android/gradle.properties'),
        contains('\nforce-version-code-ignoring-abi=true\n'));
    expect(read('android/app/build.gradle.kts'),
        contains('versionCode = flutter.versionCode\n'));
    expect(read('scripts/build-android.mjs'),
        contains('"build", "appbundle", "--release"'));
  });

  test('the most frames a second are asked for whenever the app comes back', () {
    final activity = Directory('$main/kotlin')
        .listSync(recursive: true)
        .whereType<File>()
        .singleWhere((f) => f.path.endsWith('MainActivity.kt'))
        .readAsStringSync();
    for (final moment in ['onCreate', 'onResume', 'onConfigurationChanged']) {
      expect(
        RegExp('override fun $moment\\([^)]*\\) \\{[^}]*preferHighestRefreshRate\\(\\)')
            .hasMatch(activity),
        isTrue,
        reason: moment,
      );
    }
  });

  test('each kind of build has its name in three languages', () {
    String name(String kind, String values) =>
        RegExp(r'<string name="app_name">(.*)</string>')
            .firstMatch(read('android/app/src/$kind/res/$values/strings.xml'))![1]!;
    const folders = ['values', 'values-tg', 'values-en'];
    expect([for (final f in folders) name('real', f)],
        ['Сакина', 'Сакина', 'Sakina']);
    expect([for (final f in folders) name('demo', f)],
        ['Сакина: проба', 'Сакина: санҷиш', 'Sakina: trial']);
  });

  test('the manifest asks for exactly these permissions, and says why', () {
    const why = {
      'INTERNET': 'messages',
      'ACCESS_NETWORK_STATE':
          'to say that there is no internet, to try at once when it is back, and '
              'to load nothing by itself on a mobile network',
      'POST_NOTIFICATIONS': 'alerts, once the person said yes to them',
      'RECORD_AUDIO': 'a voice message, while the person records it',
      'CAMERA': 'to read the code of another person. The photo itself is taken by '
          'the camera app of the phone; with this line here image_picker asks '
          'before it opens that',
      'WRITE_EXTERNAL_STORAGE':
          'to save a photo among the person’s own, on Android 9 and older alone',
    };
    final manifest = xml('$main/AndroidManifest.xml');
    final entries = RegExp(r'<uses-permission[^>]*/>', dotAll: true)
        .allMatches(manifest)
        .map((m) => m[0]!)
        .toList();
    String name(String entry) =>
        RegExp(r'android\.permission\.(\w+)').firstMatch(entry)![1]!;
    expect(
      entries.where((e) => !e.contains('tools:node="remove"')).map(name),
      unorderedEquals(why.keys),
    );
    expect(
      {
        for (final e in entries)
          if (RegExp(r'android:maxSdkVersion="(\d+)"').firstMatch(e) case final m?)
            name(e): m[1],
      },
      {'WRITE_EXTERNAL_STORAGE': '28'},
    );
    expect(
      entries.where((e) => e.contains('tools:node="remove"')).map(name),
      ['VIBRATE'],
    );
    // A permission for hardware would keep the app from phones without it.
    expect(
      {
        for (final m in RegExp(r'<uses-feature android:name="([^"]+)" android:required="false"/>')
            .allMatches(manifest))
          m[1],
      },
      {
        'android.hardware.camera',
        'android.hardware.camera.autofocus',
        'android.hardware.microphone',
      },
    );
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:enableOnBackInvokedCallback="true"'));
  });

  test('both halves answer to every name the app calls', () {
    Set<String> called(String file) => {
          for (final m in RegExp(r"(?:_ask(?:<[^(]*>)?|invokeMethod(?:<[^(]*>)?)\(\s*'(\w+)'")
              .allMatches(read(file)))
            m[1]!,
        };
    final activity = read('$main/kotlin/tj/sakina/MainActivity.kt');
    final iphone = read('$runner/PhoneChannel.swift');
    final asked = called('lib/src/phone.dart');
    expect(asked, containsAll(['share', 'openWeb', 'smallerPicture', 'saveToGallery']));
    for (final name in asked) {
      // Transparency is an iPhone's.
      if (name != 'reduceTransparency') {
        expect(activity, contains('"$name" ->'), reason: 'Android: $name');
      }
      // The colour of the launch picture is Android's to be told.
      if (name != 'launchIn') {
        expect(iphone, contains('case "$name":'), reason: 'iPhone: $name');
      }
    }
    for (final (channel, kotlin, swift) in [
      ('sakina/network', 'PhoneNetwork', 'PhoneNetwork'),
      ('sakina/voice', 'VoiceRecorder', 'VoiceRecorder'),
      ('sakina/scan', 'QrCamera', 'QrCamera'),
    ]) {
      expect(read('$main/kotlin/tj/sakina/$kotlin.kt'), contains('"$channel"'));
      expect(activity, contains('$kotlin('));
      expect(read('$runner/$swift.swift'), contains('"$channel"'));
      expect(read('$runner/AppDelegate.swift'), contains('$swift('));
    }
  });

  test('a release speaks only over encrypted connections; a debug build also '
      'to this machine', () {
    final release = xml('$main/res/xml/network_security_config.xml');
    expect(release, isNot(contains('cleartextTrafficPermitted="true"')));
    expect(release, isNot(contains('<domain')));
    final debug =
        xml('android/app/src/debug/res/xml/network_security_config.xml');
    expect(
      RegExp(r'<domain>(.*)</domain>').allMatches(debug).map((m) => m[1]),
      ['localhost', '127.0.0.1', '10.0.2.2'],
    );
  });

  test('nothing is backed up, to the cloud or to another phone', () {
    final rules = xml('$main/res/xml/data_extraction_rules.xml');
    for (final part in ['cloud-backup', 'device-transfer']) {
      final body = RegExp('<$part>(.*)</$part>', dotAll: true)
          .firstMatch(rules)![1]!;
      expect(body, isNot(contains('<include')));
      for (final domain in ['root', 'file', 'database', 'sharedpref']) {
        expect(body, contains('<exclude domain="$domain" path="."/>'));
      }
    }
  });

  test('only the media cache can be handed to another app', () {
    final paths = xml('$main/res/xml/file_paths.xml');
    expect(RegExp(r'<[a-z-]+-path[^>]*/>').allMatches(paths).map((m) => m[0]),
        ['<cache-path name="media" path="media/"/>']);
  });

  test('the iPhone project: iPhone only, iOS 15, three languages', () {
    final project = read('ios/Runner.xcodeproj/project.pbxproj');
    expect(project, contains('developmentRegion = ru;'));
    expect(project, isNot(contains('TARGETED_DEVICE_FAMILY = "1,2"')));
    expect(project, contains('IPHONEOS_DEPLOYMENT_TARGET = 15.0;'));
    for (final file in [
      'PrivacyInfo.xcprivacy in Resources',
      'InfoPlist.strings in Resources',
      'PhoneChannel.swift in Sources',
      'PhoneNetwork.swift in Sources',
      'VoiceRecorder.swift in Sources',
      'QrCamera.swift in Sources',
    ]) {
      // Named, and built.
      expect('/* $file */'.allMatches(project), hasLength(2), reason: file);
    }
    final info = plist('$runner/Info.plist') as Map<String, Object>;
    expect(info['CFBundleLocalizations'], languages);
    expect(info['CADisableMinimumFrameDurationOnPhone'], isTrue);
    expect(info['ITSAppUsesNonExemptEncryption'], isFalse);
    expect(info.containsKey('NSAppTransportSecurity'), isFalse);
  });

  test('the debug Info file differs only by local networking', () {
    final release = plist('$runner/Info.plist') as Map<String, Object>;
    final debug = plist('$runner/Info-Debug.plist') as Map<String, Object>;
    expect(debug.remove('NSAppTransportSecurity'),
        {'NSAllowsLocalNetworking': true});
    expect(debug, release);
  });

  test('each thing the iPhone asks for has its reason in three languages', () {
    const asked = [
      // file_picker can open the music on the phone.
      'NSAppleMusicUsageDescription',
      'NSCameraUsageDescription',
      'NSPhotoLibraryUsageDescription',
      // To save a photo of a chat among one's own.
      'NSPhotoLibraryAddUsageDescription',
      'NSMicrophoneUsageDescription',
    ];
    final info = plist('$runner/Info.plist') as Map<String, Object>;
    // The camera of the app takes photos, and its reason names nothing else.
    final films = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .any((f) => f.readAsStringSync().contains('pickVideo(fromCamera: true)'));
    for (final language in languages) {
      final strings = {
        for (final line in RegExp(r'^"(\w+)" = "(.+)";$', multiLine: true)
            .allMatches(read('$runner/$language.lproj/InfoPlist.strings')))
          line[1]!: line[2]!,
      };
      expect(strings.keys, unorderedEquals([...asked, 'CFBundleDisplayName']),
          reason: language);
      final video = RegExp('видео|video', caseSensitive: false);
      for (final key in ['NSCameraUsageDescription', 'NSMicrophoneUsageDescription']) {
        expect(strings[key]!.contains(video), films, reason: '$key in $language');
      }
      // Info.plist carries the Russian, the development language.
      if (language == 'ru') {
        for (final key in asked) {
          expect(info[key], strings[key]);
        }
      }
    }
  });

  test('the privacy manifest says what is collected, and that none of it '
      'tracks', () {
    final privacy =
        plist('$runner/PrivacyInfo.xcprivacy') as Map<String, Object>;
    expect(privacy['NSPrivacyTracking'], isFalse);
    final collected = (privacy['NSPrivacyCollectedDataTypes']! as List<Object>)
        .cast<Map<String, Object>>();
    expect(
      collected.map((c) => (c['NSPrivacyCollectedDataType']! as String)
          .replaceFirst('NSPrivacyCollectedDataType', '')),
      containsAll([
        'EmailAddress',
        'Name',
        'UserID',
        'DeviceID',
        'PhotosorVideos',
        'EmailsOrTextMessages',
        'OtherUserContent',
      ]),
    );
    expect(
      collected.every((c) => c['NSPrivacyCollectedDataTypeTracking'] == false),
      isTrue,
    );
    expect(privacy['NSPrivacyAccessedAPITypes'], isNotEmpty);
  });
}
