import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/chorkhona_refresh.dart';
import 'package:sakina/src/ui/motion_primitives.dart';
import 'package:sakina/src/ui/sections/chats/list/chats_page.dart';
import 'package:sakina/src/ui/sections/profile/you/profile_page.dart';
import 'package:sakina/src/ui/sheet.dart';
import 'package:sakina/src/ui/shell.dart';
import 'package:sakina/src/ui/skeletons.dart';
import 'package:sakina/src/ui/tab_bar.dart';

import 'support.dart';

// What the app does when the phone asks for less movement, in either of the
// two ways a phone says so.

const _over = ValueKey('over');
const _content = ValueKey('content');

Widget _pages({VoidCallback? onTap}) => Scaffold(
      body: Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 40),
            TextButton(
              onPressed: () => Navigator.of(context).push(SakinaPageRoute<void>(
                builder: (_) => Scaffold(
                  key: _over,
                  appBar: AppBar(),
                  body: Center(
                    child: TextButton(onPressed: onTap ?? () {}, child: const Text('press')),
                  ),
                ),
              )),
              child: const Text('open'),
            ),
            TextButton(
              onPressed: () => showSakinaSheet<void>(
                context,
                builder: (_) => const SizedBox(key: _content, height: 300, width: 9),
              ),
              child: const Text('sheet'),
            ),
          ],
        ),
      ),
    );

void main() {
  for (final how in Asked.values) {
    group(how.name, () {
      testWidgets('everything below the app hears of it', (tester) async {
        lessMovement(tester, how);
        late bool still;
        await tester.pumpWidget(app(Builder(builder: (context) {
          still = MediaQuery.disableAnimationsOf(context) &&
              SakinaMotion.reduced(context);
          return const SizedBox();
        })));
        expect(still, isTrue);
      });

      testWidgets('and when it is turned on or off while the app is open',
          (tester) async {
        final seen = <bool>[];
        await tester.pumpWidget(app(Builder(builder: (context) {
          seen.add(MediaQuery.disableAnimationsOf(context));
          return const SizedBox();
        })));
        expect(seen.last, isFalse);
        lessMovement(tester, how);
        await tester.pump();
        expect(seen.last, isTrue);
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
        await tester.pump();
        expect(seen.last, isFalse);
      });

      testWidgets('a page is there and gone', (tester) async {
        screen(tester, 360);
        lessMovement(tester, how);
        var taps = 0;
        await tester.pumpWidget(app(_pages(onTap: () => taps += 1)));
        await tester.tap(find.text('open'));
        void inPlace() {
          for (final element in find.byKey(_over).evaluate()) {
            final x = (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dx;
            expect(x, 0);
          }
        }

        await tester.pump();
        await tester.pump();
        expect(find.byKey(_over), findsOneWidget);
        inPlace();
        for (var i = 0; i < 12; i += 1) {
          await tester.pump(ms(16));
          inPlace();
        }
        // Taps wait as long as ever.
        await tester.tap(find.text('press'), warnIfMissed: false);
        expect(taps, 0);
        await tester.pump(ms(180));
        await tester.tap(find.text('press'));
        expect(taps, 1);

        // A finger moves nothing on its way,
        final finger = await tester.startGesture(const Offset(5, 400));
        for (var i = 0; i < 6; i += 1) {
          await finger.moveBy(const Offset(30, 0));
          await tester.pump();
          inPlace();
        }
        // and past a third the page is gone at once.
        await finger.up();
        await tester.pump();
        await tester.pump(ms(1));
        expect(find.byKey(_over), findsNothing);
      });

      testWidgets('a sheet is there and gone', (tester) async {
        screen(tester, 360);
        lessMovement(tester, how);
        await tester.pumpWidget(app(_pages()));
        await tester.tap(find.text('sheet'));
        await tester.pump();
        await tester.pump();
        final bottom = tester.getBottomLeft(find.byKey(_content)).dy;
        for (var i = 0; i < 25; i += 1) {
          await tester.pump(ms(16));
          expect(tester.getBottomLeft(find.byKey(_content)).dy, bottom);
        }
        expect(bottom, lessThanOrEqualTo(780));
        await tester.tapAt(const Offset(180, 60));
        await tester.pump();
        await tester.pump(ms(1));
        expect(find.byKey(_content), findsNothing);
      });

      testWidgets('a section is there at once', (tester) async {
        screen(tester, 360);
        lessMovement(tester, how);
        final repository = FakeRepository([for (var i = 0; i < 40; i += 1) chat(i)]);
        addTearDown(repository.dispose);
        await tester.pumpWidget(app(SakinaShell(scope: scope(repository))));
        await tester.pumpAndSettle();
        await tester.tap(find.descendant(
          of: find.byType(SakinaTabBar),
          matching: find.text('Профиль'),
        ));
        await tester.pump();
        expect(tester.getTopLeft(find.byType(ProfilePage)).dx, 0);
        expect(
          tester.getTopLeft(find.byType(ChatsPage, skipOffstage: false)).dx,
          -360,
        );
        expect(tester.binding.transientCallbackCount, 0);
      });

      testWidgets('what waits stands still and says so in words', (tester) async {
        lessMovement(tester, how);
        for (final (what, words) in [
          (const TurningMark(), 'Загрузка'),
          (const TurningMark(size: 20), 'Загрузка'),
          (const TurningMark(label: 'Отправка'), 'Отправка'),
          (const ChatListSkeleton(), 'Загрузка'),
          (const MessageListSkeleton(), 'Загрузка'),
        ]) {
          await tester.pumpWidget(app(Scaffold(body: what)));
          await tester.pump(ms(50));
          expect(find.text(words), findsOneWidget, reason: '$what');
          expect(tester.binding.transientCallbackCount, 0, reason: '$what');
          await tester.pumpWidget(const SizedBox());
        }
      });

      testWidgets('a message on its way does not move', (tester) async {
        lessMovement(tester, how);
        await tester.pumpWidget(app(const Scaffold(
          body: SakinaStamp(time: '09:02', tick: TickState.sending, mine: true),
        )));
        await tester.pump(ms(50));
        expect(tester.binding.transientCallbackCount, 0);
      });

      testWidgets('a list that is read again says so', (tester) async {
        screen(tester, 320);
        lessMovement(tester, how);
        var done = false;
        await tester.pumpWidget(app(
          Scaffold(
            body: CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                ChorkhonaRefresh(
                  onRefresh: () async {
                    await Future<void>.delayed(ms(2000));
                    done = true;
                  },
                ),
                SliverList.builder(
                  itemCount: 30,
                  itemBuilder: (_, i) => SizedBox(height: 60, child: Text('$i')),
                ),
              ],
            ),
          ),
          textSize: 1.5,
        ));
        final finger = await tester.startGesture(const Offset(160, 200));
        for (var i = 0; i < 10; i += 1) {
          await finger.moveBy(const Offset(0, 50));
          await tester.pump(ms(16));
        }
        await finger.up();
        await tester.pump();
        // The list goes back to where the mark stands first.
        for (var i = 0; i < 60; i += 1) {
          await tester.pump(ms(16));
        }
        expect(find.text('Загрузка'), findsOneWidget);
        expect(done, isFalse);
        await tester.pump(ms(1200));
        await tester.pumpAndSettle();
        expect(done, isTrue);
        expect(find.text('Загрузка'), findsNothing);
      });
    });
  }
}
