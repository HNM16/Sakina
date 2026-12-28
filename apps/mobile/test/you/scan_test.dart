import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/sections/chats/people/channel_page.dart';
import 'package:sakina/src/ui/sections/chats/people/new_chat_page.dart';
import 'package:sakina/src/ui/sections/chats/people/person_page.dart';
import 'package:sakina/src/ui/sections/profile/scan/scan_page.dart';
import 'package:sakina/src/ui/sections/profile/you/my_code_page.dart';

import 'support.dart';

final _what = find.text(ru.t('app.scan_person'));

Future<(Bench, FakeCamera)> _open(
  WidgetTester tester, {
  String access = 'granted',
  bool grants = true,
  TargetPlatform platform = TargetPlatform.android,
  Size size = const Size(375, 780),
}) async {
  final camera = FakeCamera(access: access, grants: grants);
  final bench = await Bench.open(tester, platform: platform, size: size);
  await bench.show(ScanPage(scope: bench.scope));
  return (bench, camera);
}

Future<void> _see(Bench bench, FakeCamera camera, String code) async {
  await camera.see(code);
  await bench.wait(const Duration(seconds: 3));
}

Future<void> _life(Bench bench, List<AppLifecycleState> states) async {
  for (final state in states) {
    bench.tester.binding.handleAppLifecycleStateChanged(state);
  }
  await bench.wait(const Duration(milliseconds: 500));
}

const _away = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const _again = [
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

void main() {
  testWidgets('a person\'s code opens their page in the place of the scanner',
      (tester) async {
    final (bench, camera) = await _open(tester);
    expect(camera.running, isTrue);
    expect(_what, findsOneWidget);

    await _see(bench, camera, 'sakina:umed_k');
    expect(find.byType(PersonPage), findsOneWidget);
    expect(find.byType(ScanPage, skipOffstage: false), findsNothing);
    expect(camera.running, isFalse);

    await back(bench);
    expect(find.byType(PersonPage), findsNothing);
    expect(find.byType(ScanPage, skipOffstage: false), findsNothing);
    await bench.close();
  });

  testWidgets('a channel\'s code opens the channel', (tester) async {
    final (bench, camera) = await _open(tester);
    await _see(bench, camera, 'sakina:zarina_kitob');
    expect(find.byType(ChannelPage), findsOneWidget);
    expect(camera.running, isFalse);
    await bench.close();
  });

  testWidgets('a code that is not ours is said, and it goes on looking',
      (tester) async {
    final (bench, camera) = await _open(tester);
    await _see(bench, camera, 'https://example.com/umed_k');
    expect(find.text(ru.t('app.scan_other')), findsOneWidget);
    expect(camera.running, isTrue);
    expect(find.byType(ScanPage), findsOneWidget);

    // And the next one is read.
    await _see(bench, camera, 'sakina:umed_k');
    expect(find.byType(PersonPage), findsOneWidget);
    await bench.close();
  });

  testWidgets('nobody behind a code', (tester) async {
    final (bench, camera) = await _open(tester);
    await _see(bench, camera, 'sakina:nobody_here');
    expect(find.text(ru.t('app.scan_nobody')), findsOneWidget);
    expect(camera.running, isTrue);
    expect(find.byType(ScanPage), findsOneWidget);
    await bench.close();
  });

  testWidgets('one\'s own code opens nothing and says so', (tester) async {
    final (bench, camera) = await _open(tester);
    await _see(bench, camera, 'sakina:nekruz_r');
    expect(find.text(ru.t('app.scan_own')), findsOneWidget);
    expect(find.byType(PersonPage), findsNothing);
    expect(camera.running, isTrue);
    await bench.close();
  });

  testWidgets('one\'s own code is known without asking anybody',
      (tester) async {
    final (bench, camera) = await _open(tester);
    await bench.done(bench.scope.repository.account.loadMe());
    await bench.offline(true);
    await _see(bench, camera, 'sakina:nekruz_r');
    expect(find.text(ru.t('app.scan_own')), findsOneWidget);
    await bench.close();
  });

  testWidgets('without a network it says so, and does not ask again at once',
      (tester) async {
    final (bench, camera) = await _open(tester);
    await bench.offline(true);
    await camera.see('sakina:umed_k');
    await bench.wait(const Duration(seconds: 1));
    final said = find.text(ru.t('app.problem_network'));
    expect(said, findsOneWidget);
    expect(camera.running, isTrue);

    // The same code is still in front of the camera: nothing is asked, so
    // the network coming back changes nothing yet.
    bench.server.offline = false;
    await camera.see('sakina:umed_k');
    await bench.wait(const Duration(milliseconds: 500));
    expect(find.byType(PersonPage), findsNothing);
    expect(said, findsOneWidget);

    await bench.wait(const Duration(seconds: 3));
    await _see(bench, camera, 'sakina:umed_k');
    expect(find.byType(PersonPage), findsOneWidget);
    await bench.close();
  });

  testWidgets('a camera that was not allowed: the way to the settings, and back',
      (tester) async {
    final (bench, camera) = await _open(tester, access: 'no', grants: false);
    expect(camera.calls, containsAllInOrder(['permission', 'ask']));
    expect(camera.starts, 0);
    expect(find.text(ru.t('people.scan.denied_title')), findsOneWidget);
    expect(find.text(ru.t('people.scan.denied_body')), findsOneWidget);

    await tester.tap(find.text(ru.t('people.scan.settings')));
    await bench.wait(const Duration(milliseconds: 500));
    expect(bench.phone.map((call) => call.method), contains('openSettings'));

    // Allowed there, and back.
    await _life(bench, _away);
    camera.access = 'granted';
    await _life(bench, _again);
    expect(camera.running, isTrue);
    expect(_what, findsOneWidget);
    expect(camera.calls.where((call) => call == 'ask'), hasLength(1));
    await bench.close();
  });

  testWidgets('a camera that was not allowed: a person can be found by name',
      (tester) async {
    final (bench, _) = await _open(tester, access: 'no', grants: false);
    await tester.tap(find.text(ru.t('people.scan.by_name')));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(NewChatPage), findsOneWidget);
    await bench.close();
  });

  testWidgets('allowed when asked, the camera starts', (tester) async {
    final (bench, camera) = await _open(tester, access: 'no');
    expect(camera.running, isTrue);
    expect(find.text(ru.t('people.scan.denied_title')), findsNothing);
    await bench.close();
  });

  testWidgets('the camera stops in every way of leaving', (tester) async {
    final (bench, camera) = await _open(tester);

    // The app goes to the back.
    await _life(bench, _away);
    expect(camera.running, isFalse);
    await _life(bench, _again);
    expect(camera.running, isTrue);

    // Another page lies over it.
    await tester.tap(find.text(ru.t('people.scan.mine')));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(MyCodePage), findsOneWidget);
    expect(camera.running, isFalse);
    await back(bench);
    expect(camera.running, isTrue);

    // A dialog lies over it.
    final context = tester.element(find.byType(ScanPage));
    showDialog<void>(context: context, builder: (_) => const SizedBox()).ignore();
    await bench.wait(const Duration(seconds: 1));
    expect(camera.running, isFalse);
    Navigator.of(context).pop();
    await bench.wait(const Duration(seconds: 1));
    expect(camera.running, isTrue);

    // It is closed.
    await tester.tap(find.bySemanticsLabel(ru.t('kit.close')));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(ScanPage), findsNothing);
    expect(camera.running, isFalse);
    await bench.close();
  });

  testWidgets('what is read while it is covered is left alone', (tester) async {
    final (bench, camera) = await _open(tester);
    await _life(bench, _away);
    await _see(bench, camera, 'sakina:umed_k');
    await _life(bench, _again);
    expect(find.byType(PersonPage, skipOffstage: false), findsNothing);
    expect(_what, findsOneWidget);
    await bench.close();
  });

  testWidgets('the window stays where it is, whatever is said under it', (tester) async {
    final (bench, camera) =
        await _open(tester, platform: TargetPlatform.iOS, size: const Size(320, 700));
    final asked = tester.getRect(_what);
    await _see(bench, camera, 'https://example.com/umed_k');
    final other = tester.getRect(find.text(ru.t('app.scan_other')));
    expect(other.height, isNot(asked.height));
    expect(other.top, asked.top);
    await bench.close();
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final size in [
      const Size(320, 640),
      const Size(780, 360),
      const Size(834, 1112),
    ]) {
      testWidgets('it holds on ${platform.name} at $size', (tester) async {
        final camera = FakeCamera();
        final bench = await Bench.open(tester,
            platform: platform, size: size, language: 'tg', text: 1.5);
        await bench.show(ScanPage(scope: bench.scope));
        expect(camera.running, isTrue);
        expect(tester.takeException(), isNull);
        await bench.close();
      });
    }
  }
}
