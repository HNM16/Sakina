// What the pages of the app do in each frame of a movement: the pages
// themselves, over the trial server and the store, and not stand-ins for them.
// While something moves only its place or its strength changes.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/sections/chats/conversation/message_row.dart';
import 'package:sakina/src/ui/sections/chats/conversation/thread_states.dart';
import 'package:sakina/src/ui/sections/chats/list/chat_row.dart';
import 'package:sakina/src/ui/sections/chats/media/chips.dart';
import 'package:sakina/src/ui/tab_bar.dart';

import '../bench.dart';
import '../fakes.dart' show words;
import 'work.dart';

final _ru = words('ru');

/// What Flutter builds itself for every route on its way, giving back the page
/// that was made already, and a picture that has just been unpacked.
const _notOurs = {'ListenableBuilder', 'Image', 'ValueListenableBuilder<bool>'};

/// Nothing is built or laid out in [frames] and no page is faded, from the
/// third frame: the first two are before anything has moved.
void _onlyMoves(List<Frame> frames, {int from = 2, required int until}) {
  for (final frame in frames.skip(from)) {
    if (frame.at > until) break;
    final ours = {...frame.built}..removeWhere((name, _) => _notOurs.contains(name));
    final arrived = frame.built.containsKey('Image');
    expect(ours, isEmpty, reason: '$frame');
    expect(frame.layouts, lessThanOrEqualTo(arrived ? 10 : 0), reason: '$frame');
    expect(frame.faded, lessThan(.35), reason: '$frame');
  }
}

/// How often a widget of this kind was built in [frames].
int _built<T>(Iterable<Frame> frames) =>
    frames.fold(0, (sum, frame) => sum + (frame.built['$T'] ?? 0));

/// Opens the chat, and waits until its photo is here: it comes by itself, and
/// how far it is counts up beside whatever is watched.
Future<void> _openMother(Bench bench) async {
  await bench.tester.tap(find.widgetWithText(ListChatRow, 'Оча').first);
  await bench.wait(const Duration(seconds: 3));
  for (var i = 0; find.byType(MiddlePlate).evaluate().isNotEmpty; i++) {
    expect(i, lessThan(100), reason: 'the photo did not come');
    await bench.wait(const Duration(milliseconds: 100));
  }
}

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    group(platform.name, () {
      Finder chat(String name) => find.widgetWithText(ListChatRow, name).first;
      final back = find.byTooltip(_ru.t('kit.back')).hitTestable().first;

      Future<Bench> open(WidgetTester tester) =>
          Bench.open(tester, platform: platform, size: const Size(360, 780));

      testWidgets('a chat comes and goes', (tester) async {
        final bench = await open(tester);
        await tester.tap(chat('Оча'));
        final first = await watch(tester, count: 60);
        _onlyMoves(first, until: 300);
        await bench.wait(const Duration(seconds: 2));
        await tester.tap(back);
        _onlyMoves(await watch(tester, count: 60), until: 300);
        await bench.wait(const Duration(seconds: 1));

        // The second time what was said is in the page when it sets out.
        await tester.tap(chat('Оча'));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
        expect(find.byType(MessageRow, skipOffstage: false), findsWidgets);
        expect(find.byType(ThreadLoading, skipOffstage: false), findsNothing);
        _onlyMoves(await watch(tester, count: 60), until: 300);
        await bench.close();
      });

      testWidgets('a message is sent', (tester) async {
        final bench = await open(tester);
        await _openMother(bench);
        await tester.enterText(find.byType(TextField).first, 'Салом');
        await bench.wait(const Duration(milliseconds: 700));
        await tester.tap(find.byTooltip(_ru.t('kit.send')).first);
        final frames = await watch(tester, count: 140);
        expect(find.textContaining('Салом', findRichText: true), findsWidgets);
        // The header, the ground and the list under this page have nothing to
        // do with it, before the server has answered and after.
        expect(_built<SakinaPage>(frames), 0);
        // The message itself: put in, sent, delivered.
        expect(_built<MessageRow>(frames.skip(1)), lessThanOrEqualTo(4));
        final rising = frames.where((frame) => frame.at > 16 && frame.at < 200);
        for (final frame in rising) {
          expect(frame.builds, 0, reason: '$frame');
        }
        await bench.close();
      });

      testWidgets('the keyboard comes', (tester) async {
        final bench = await open(tester);
        await _openMother(bench);
        await tester.showKeyboard(find.byType(TextField).first);
        await bench.wait(const Duration(seconds: 1));
        final frames = await watch(tester, count: 12, before: (i) async {
          tester.view.viewInsets = FakeViewPadding(bottom: 25.0 * (i + 1));
        });
        final later = frames.skip(1);
        expect(_built<SakinaPage>(later), 0);
        expect(_built<MessageRow>(later), 0);
        expect(_built<TextField>(later), 0);
        for (final frame in later) {
          expect(frame.builds, lessThan(50), reason: '$frame');
          expect(frame.layouts, lessThan(40), reason: '$frame');
        }
        tester.view.viewInsets = FakeViewPadding.zero;
        await bench.close();
      });

      testWidgets('a menu and a question come and go', (tester) async {
        final bench = await open(tester);
        await _openMother(bench);
        await tester.enterText(find.byType(TextField).first, 'Салом');
        await tester.pump();
        await tester.tap(find.byTooltip(_ru.t('kit.send')).first);
        await bench.wait(const Duration(seconds: 6));
        FocusManager.instance.primaryFocus?.unfocus();
        await bench.wait(const Duration(seconds: 1));
        final said = find
            .byWidgetPredicate((widget) => widget is MessageRow && widget.facts.mine)
            .hitTestable()
            .last;
        await tester.longPress(said);
        _onlyMoves(await watch(tester, count: 40), until: 200);
        await bench.wait(const Duration(seconds: 1));
        await tester.tapAt(const Offset(10, 60));
        final away = await watch(tester, count: 40);
        _onlyMoves(away, until: 170);
        expect(_built<SakinaPage>(away), 0);
        expect(_built<MessageRow>(away), 0);
        await bench.wait(const Duration(seconds: 1));

        await tester.longPress(said);
        await bench.wait(const Duration(seconds: 1));
        await tester.tap(find.text(_ru.t('conversations.delete')).last);
        _onlyMoves(await watch(tester, count: 40), until: 120);
        await bench.wait(const Duration(seconds: 1));
        await tester.tapAt(const Offset(10, 60));
        final asked = await watch(tester, count: 40);
        _onlyMoves(asked, until: 110);
        expect(_built<SakinaPage>(asked), 0);
        expect(_built<MessageRow>(asked), 0);
        await bench.close();
      });

      testWidgets('the sections change, and their pages come and go',
          (tester) async {
        final bench = await open(tester);
        Finder tab(String key) =>
            find.descendant(of: find.byType(SakinaTabBar), matching: find.text(_ru.t(key)));
        await tester.tap(tab('kit.tab.profile'));
        _onlyMoves(await watch(tester, count: 60), until: 272);
        await bench.wait(const Duration(seconds: 2));

        for (final page in ['you.data', 'you.storage', 'you.appearance']) {
          await tester.tap(find.text(_ru.t(page)).hitTestable().first);
          _onlyMoves(await watch(tester, count: 60), until: 300);
          await bench.wait(const Duration(seconds: 1));
          await tester.tap(back);
          _onlyMoves(await watch(tester, count: 60), until: 300);
          await bench.wait(const Duration(seconds: 1));
        }

        await tester.tap(tab('kit.tab.chats'));
        _onlyMoves(await watch(tester, count: 60), until: 272);
        await bench.close();
      });

      testWidgets('another size of the text is there at once', (tester) async {
        final bench = await open(tester);
        await tester.tap(find.descendant(
            of: find.byType(SakinaTabBar), matching: find.text(_ru.t('kit.tab.profile'))));
        await bench.wait(const Duration(seconds: 2));
        await tester.tap(find.text(_ru.t('you.appearance')).hitTestable().first);
        await bench.wait(const Duration(seconds: 1));
        final line = find.byType(Slider);
        await tester.tapAt(tester.getCenter(line) + const Offset(60, 0));
        final frames = await watch(tester, count: 40);
        final whole = frames.where((frame) => frame.builds > 300);
        expect(whole.length, inInclusiveRange(1, 2), reason: whole.join('\n'));
        await bench.close();
      });

      testWidgets('a recording starts', (tester) async {
        final bench = await open(tester);
        await _openMother(bench);
        final finger = await tester.startGesture(
            tester.getCenter(find.byIcon(SakinaIcons.mic).hitTestable().first));
        final frames = await watch(tester, count: 100);
        expect(_built<SakinaPage>(frames), 0);
        expect(_built<MessageRow>(frames), 0);
        await finger.cancel();
        await bench.wait(const Duration(seconds: 1));
        await bench.close();
      });
    });
  }
}
