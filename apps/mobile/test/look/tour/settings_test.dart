// The pages of the settings, in every state.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/demo/demo_server.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/ui/sections/profile/settings/about_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/alerts_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/blocked_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/data_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/devices_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/parts.dart';
import 'package:sakina/src/ui/sections/profile/settings/privacy_page.dart';
import 'package:sakina/src/ui/sections/profile/settings/storage_page.dart';

import '../../settings/support.dart';
import 'phones.dart';

class _Alerts extends SakinaAlerts {
  _Alerts(this.shown);
  AlertsState shown;
  @override
  AlertsState get state => shown;
  @override
  Future<AlertsState> ask() async => shown;
  @override
  Future<void> turnOn() async {}
  @override
  Future<void> turnOff() async {}
  @override
  Future<void> refresh() async {}
  @override
  String? takeOpened() => null;
}

const _mb = megabyte;

DateTime _day(int ago) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day - ago);
}

void main() {
  for (final phone in phones) {
    String w(String key) => words(phone.language, key);

    Future<void> shoot(Bench bench, String page, String state) =>
        look(bench, phone, '$page.$state');

    /// The foot of a page that does not fit.
    Future<void> down(Bench bench, String page, String state) async {
      final scrolls = find.byType(CustomScrollView).evaluate().isNotEmpty;
      if (!scrolls) return;
      final position = bench.tester
          .state<ScrollableState>(find
              .descendant(of: find.byType(CustomScrollView).last, matching: find.byType(Scrollable))
              .first)
          .position;
      if (position.maxScrollExtent <= 0) return;
      position.jumpTo(position.maxScrollExtent);
      await bench.wait(const Duration(milliseconds: 500));
      await shoot(bench, page, '$state-foot');
      position.jumpTo(0);
      await bench.wait(const Duration(milliseconds: 500));
    }

    Future<void> close(Bench bench) async {
      final navigator = bench.tester.state<NavigatorState>(find.byType(Navigator).first);
      navigator.pop();
      await bench.wait(const Duration(seconds: 1));
    }

    testWidgets('data on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      final use = bench.scope.use;
      final store = bench.scope.repository.store;
      Future<void> set(List<int> mb, {bool history = true}) async {
        final since = use.since;
        await bench.done(store.forgetUseBefore('9999-01-01'));
        await bench.done(use.load());
        if (history) {
          for (final ago in [1, 2]) {
            if (!_day(ago).isBefore(since)) {
              await bench.done(store.addUse(_day(ago).toIso8601String().substring(0, 10), {'voice': 1}));
            }
          }
        }
        bench.network.heard('mobile');
        use.count(LoadSort.photos, mb[0] * _mb);
        use.count(LoadSort.videos, mb[1] * _mb);
        use.count(LoadSort.voice, mb[2] * _mb);
        use.count(LoadSort.files, mb[3] * _mb);
        use.countWords(300 * 1024);
        await bench.done(use.write());
        bench.network.heard('wifi');
        await bench.show(DataPage(scope: bench.scope));
      }

      await bench.done(bench.scope.settings.setMonthLimit(200 * _mb));
      await set([11, 8, 9, 6]);
      await shoot(bench, 'data', 'default');
      await down(bench, 'data', 'default');

      await press(bench, w('you.limit'));
      await shoot(bench, 'data-limit', 'default');
      await close(bench);
      await press(bench, w('you.bundle'));
      await shoot(bench, 'data-bundle', 'default');
      await close(bench);

      await seedFiles(bench, {
        'a_image_1': (LoadSort.photos, 180 * 1024),
        'a_file_2': (LoadSort.voice, 90 * 1024),
      });
      await set([66, 45, 40, 30]);
      await shoot(bench, 'data', 'near');
      await down(bench, 'data', 'near');
      await set([80, 50, 42, 29]);
      await shoot(bench, 'data', 'over');
      await down(bench, 'data', 'over');
      await set([60, 40, 42, 29]);
      await shoot(bench, 'data', 'runs-out');
      await bench.done(bench.scope.settings.setMonthLimit(null));
      await set([11, 8, 9, 6]);
      await shoot(bench, 'data', 'unlimited');
      await bench.close();
    });

    testWidgets('storage on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      await seedFiles(bench, {
        'a_image_1': (LoadSort.photos, 107 * _mb),
        'a_video_2': (LoadSort.videos, 41 * _mb),
        'a_file_3': (LoadSort.files, 43 * _mb),
        'a_file_4': (LoadSort.voice, 21 * _mb),
      });
      await bench.show(StoragePage(scope: bench.scope));
      await shoot(bench, 'storage', 'default');
      await down(bench, 'storage', 'default');
      await press(bench, w('you.keep'));
      await shoot(bench, 'storage-limit', 'default');
      await close(bench);

      final button = find.text(words(phone.language, 'you.storage.free', {'size': L10n(Locale(phone.language)).size(191 * _mb)}));
      await reach(bench, button);
      await tester.pump();
      await tester.tap(button);
      await tester.pump(const Duration(milliseconds: 50));
      await shoot(bench, 'storage', 'clearing');
      await bench.wait(const Duration(seconds: 2));
      final position = tester
          .state<ScrollableState>(find
              .descendant(of: find.byType(CustomScrollView).last, matching: find.byType(Scrollable))
              .first)
          .position;
      position.jumpTo(0);
      await bench.wait(const Duration(milliseconds: 500));
      await shoot(bench, 'storage', 'cleared');
      await down(bench, 'storage', 'cleared');
      await bench.close();
    });

    testWidgets('alerts on ${phone.name}', (tester) async {
      final alerts = _Alerts(AlertsState.on);
      final bench = await openOn(tester, phone, alerts: alerts);
      for (final (state, name) in [
        (AlertsState.on, 'default'),
        (AlertsState.notAsked, 'not-asked'),
        (AlertsState.off, 'off'),
        (AlertsState.denied, 'denied'),
      ]) {
        alerts.shown = state;
        await bench.show(AlertsPage(scope: bench.scope));
        await shoot(bench, 'notifications', name);
      }
      await bench.close();
    });

    testWidgets('privacy and blocked on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      await bench.show(BlockedPage(scope: bench.scope));
      await shoot(bench, 'blocked', 'empty');
      final people = bench.scope.repository.people;
      await bench.done(people.block(demoPerson('umed').id));
      await bench.done(people.block(demoPerson('alisher').id));
      await bench.show(PrivacyPage(scope: bench.scope));
      await shoot(bench, 'privacy', 'default');
      await bench.show(BlockedPage(scope: bench.scope));
      await shoot(bench, 'blocked', 'default');
      await bench.close();
    });

    testWidgets('devices on ${phone.name}', (tester) async {
      var ahead = Duration.zero;
      final bench = await openOn(tester, phone, server: DemoServer(now: () => DateTime.now().add(ahead)));
      await bench.show(DevicesPage(scope: bench.scope));
      await shoot(bench, 'devices', 'default');
      await down(bench, 'devices', 'default');
      await press(bench, 'Samsung A15');
      await shoot(bench, 'device', 'one');
      await press(bench, w('you.device.end'));
      await bench.wait(const Duration(seconds: 1));
      await shoot(bench, 'device', 'code-required');
      await close(bench);
      await press(bench, w('you.devices.others'));
      await shoot(bench, 'device', 'others');
      await close(bench);
      await bench.offline(true);
      await shoot(bench, 'devices', 'offline');
      await press(bench, 'Samsung A15');
      await shoot(bench, 'device', 'offline');
      await close(bench);
      await bench.offline(false);
      ahead = const Duration(days: 2);
      await press(bench, w('you.devices.others'));
      await press(bench, w('you.device.end_all'));
      await bench.wait(const Duration(seconds: 2));
      await shoot(bench, 'devices', 'one');
      await bench.close();
    });

    testWidgets('about on ${phone.name}', (tester) async {
      final bench = await openOn(tester, phone);
      await bench.show(AboutPage(scope: bench.scope));
      await shoot(bench, 'about', 'default');
      await down(bench, 'about', 'default');
      await bench.close();
    });
  }
}
