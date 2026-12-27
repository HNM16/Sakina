import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/ui/motion_primitives.dart';
import 'package:sakina/src/ui/sections/chats/chat_screen.dart';
import 'package:sakina/src/ui/sections/chats/swipe_to_reply.dart';

import 'support.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

Future<void> open(
  WidgetTester tester,
  FakeRepository repository, {
  FakeMedia? media,
}) async {
  phone(tester, const Size(400, 800));
  await tester.pumpWidget(frame(ChatScreen(
    repository: repository,
    chatId: 'c1',
    media: media ?? FakeMedia(),
  )));
  await settle(tester);
}

Finder said(String words) => find.textContaining(words, findRichText: true);

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);

  group('what stands in a chat about sending', () {
    testWidgets('words that could not be kept are back in the field, with the answer',
        (tester) async {
      final repository = FakeRepository(messages: [text('як')])..full = true;
      await open(tester, repository);
      await tester.drag(said('як'), const Offset(-90, 0));
      await settle(tester);
      expect(find.byTooltip(ru.t('app.close_reply')), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'ҷавоб');
      await tester.pump();
      await tester.tap(find.byTooltip(ru.t('kit.send')));
      await settle(tester);

      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'ҷавоб');
      expect(find.byTooltip(ru.t('app.close_reply')), findsOneWidget);
      // Over the conversation, not over the words.
      expect(tester.getRect(find.text(ru.t('app.not_kept'))).bottom,
          lessThan(tester.getRect(find.byType(TextField)).top));

      repository.full = false;
      await tester.tap(find.byTooltip(ru.t('kit.send')));
      await settle(tester);
      expect(repository.sent.single['text'], 'ҷавоб');
      expect(repository.sent.single['reply_to_seq'], isNotNull);
    });

    testWidgets('a lost connection and a new version are said there too',
        (tester) async {
      final repository = FakeRepository(messages: [text('як')]);
      await open(tester, repository);
      expect(find.text(ru.t('offline')), findsNothing);
      repository.connection = SocketStatus.disconnected;
      await settle(tester);
      expect(find.text(ru.t('offline')), findsOneWidget);
      repository.connection = SocketStatus.connecting;
      await settle(tester);
      expect(find.text(ru.t('connecting')), findsOneWidget);
      repository
        ..mustUpdate = true
        ..connection = SocketStatus.mustUpdate;
      await settle(tester);
      expect(find.text(ru.t('connecting')), findsNothing);
      expect(find.text(ru.t('arrival.update.title')), findsOneWidget);
      expect(find.text(ru.t('arrival.update.body')), findsOneWidget);
    });

    testWidgets('a message that was refused says why under it', (tester) async {
      const refusal = ApiException('payload_too_large', '');
      final failed = text('дароз', from: 'me', state: MessageState.failed);
      final repository = FakeRepository(messages: [failed])
        ..refusals[failed.clientId] = refusal;
      await open(tester, repository);
      expect(find.textContaining(ru.problem(refusal)), findsOneWidget);
      expect(find.textContaining(ru.t('app.not_sent_again')), findsOneWidget);
    });
  });

  group('2 the author in a group', () {
    testWidgets('stands above the first message of each run', (tester) async {
      await open(
        tester,
        FakeRepository(messages: [
          text('як', at: noon),
          text('ду', at: noon.add(const Duration(minutes: 2))),
          text('се', from: 'u2', at: noon.add(const Duration(minutes: 3))),
          text('чор', at: noon.add(const Duration(minutes: 4))),
          text('панҷ', at: noon.add(const Duration(minutes: 20))),
          text('аз ман', from: 'me', at: noon.add(const Duration(minutes: 21))),
        ]),
      );

      // Above «як», above «чор» after somebody else, and above «панҷ» after
      // more than five minutes.
      expect(find.text(nozanin.displayName), findsNWidgets(3));
      expect(find.text(farrukh.displayName), findsOneWidget);
      expect(find.text(ru.t('conversations.you')), findsNothing);
    });

    testWidgets('is not written in a direct chat or a channel', (tester) async {
      for (final kind in ['direct', 'channel']) {
        await open(
          tester,
          FakeRepository(
            chats: [chat(kind: kind, title: 'Ном', memberCount: 2)],
            messages: [text('Салом')],
          ),
        );
        expect(find.text(nozanin.displayName), findsNothing, reason: kind);
      }
    });

    testWidgets('who has no name is called by @name, else in words',
        (tester) async {
      final repository = FakeRepository(
        chats: [
          chat(members: const [
            me,
            PublicUser(id: 'u1', displayName: '', username: 'nozanin'),
            PublicUser(id: 'u2', displayName: ''),
          ])
        ],
        messages: [
          text('як'),
          text('ду', from: 'u2'),
          text('се', from: 'gone'),
        ],
      )
        ..names['u1'] = ''
        ..names['u2'] = '';
      await open(tester, repository);

      expect(find.text('@nozanin'), findsOneWidget);
      expect(find.text(ru.t('profile_unnamed')), findsOneWidget);
      expect(find.text(ru.t('someone')), findsOneWidget);
    });
  });

  testWidgets('4 a service line names who did what to whom', (tester) async {
    await open(
      tester,
      FakeRepository(messages: [
        service('member_added', {'first': 'u2', 'count': '1'}),
        service('member_removed', {'user_id': 'u2'}, by: 'u2'),
        service('member_removed', {'user_id': 'me'}),
        service('member_added', {'first': 'x', 'count': '3'}),
        service('title_changed', {'title': 'Хонавода'}),
        service('chat_created', {'title': 'Оила'}),
      ]),
    );

    for (final line in [
      ru.t('conversations.sys_added',
          {'by': nozanin.displayName, 'who': farrukh.displayName}),
      ru.t('conversations.sys_left', {'who': farrukh.displayName}),
      ru.t('conversations.sys_removed_me', {'by': nozanin.displayName}),
      ru.t('conversations.sys_added_many', {'n': 3}),
      ru.t('conversations.sys_renamed', {'title': 'Хонавода'}),
      ru.t('app.sys_group_created', {'by': nozanin.displayName}),
    ]) {
      expect(find.text(line), findsOneWidget, reason: line);
    }
  });

  testWidgets('28 a service line has the full width and stands in the middle',
      (tester) async {
    await open(
      tester,
      FakeRepository(messages: [
        service('member_removed', {'user_id': 'u2'}, by: 'u2'),
      ]),
    );

    final line = find.text(
        ru.t('conversations.sys_left', {'who': farrukh.displayName}));
    expect(tester.getCenter(line).dx, moreOrLessEquals(200, epsilon: 1));
  });

  group('the menu of a message', () {
    testWidgets('says whose it is, what it says, when and whether it went',
        (tester) async {
      final repository = FakeRepository(messages: [
        text('Салом', at: DateTime(2026, 3, 8, 9, 5)),
        text('Ва алейкум', from: 'me', at: DateTime(2026, 3, 8, 9, 7)),
        text('Ҳозир меоям', from: 'me', clientId: 'w', state: MessageState.pending),
      ]);
      await open(tester, repository);
      Finder menu(String words) => find.descendant(
          of: find.ancestor(
              of: find.byType(ListTile).first, matching: find.byType(SafeArea)),
          matching: find.text(words));

      await tester.longPress(said('Салом'));
      await settle(tester);
      expect(menu(nozanin.displayName), findsOneWidget);
      expect(menu('Салом'), findsOneWidget);
      expect(menu('08.03.2026, 09:05'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      await tester.longPress(said('Ва алейкум'));
      await settle(tester);
      expect(menu(ru.t('conversations.your_message')), findsOneWidget);
      expect(menu('08.03.2026, 09:07. ${ru.t('kit.tick.sent')}'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester);

      repository.connection = SocketStatus.disconnected;
      await settle(tester);
      await tester.longPress(said('Ҳозир меоям'));
      await settle(tester);
      expect(
        find.textContaining(ru.t('conversations.waits_network')),
        findsOneWidget,
      );
    });

    testWidgets('is a sheet: named for a screen reader, no wider than a page, '
        'and only put somewhere else on its way', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, FakeRepository(messages: [text('Салом')]));
      tester.view.physicalSize = const Size(834, 1112);
      await settle(tester);

      final press = await tester.startGesture(tester.getCenter(said('Салом')));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await tester.pump();
      final built = await builds(() async {
        for (var frame = 0; frame < 20; frame += 1) {
          await tester.pump(const Duration(milliseconds: 8));
          expect(find.byType(BackdropFilter), findsNothing);
        }
      });
      await press.up();
      expect(built[ListTile], isNull);
      expect(built[Text], isNull);
      expect(built[ChatBubble], isNull);

      await settle(tester);
      expect(tester.getSize(find.byType(ListTile).first).width,
          lessThanOrEqualTo(600));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });
  });

  group('a message pulled', () {
    testWidgets('to the left is answered', (tester) async {
      await open(tester, FakeRepository(messages: [text('Салом')]));
      final at = tester.getTopLeft(said('Салом')).dx;
      final finger = await tester.startGesture(tester.getCenter(said('Салом')));
      await finger.moveBy(const Offset(-30, 0));
      await finger.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect(tester.getTopLeft(said('Салом')).dx, lessThan(at - 40));
      await finger.up();
      await settle(tester);
      expect(find.byType(ReplyPreview), findsOneWidget);
      expect(tester.getTopLeft(said('Салом').first).dx, at);
    });

    testWidgets('to the right stays where it is', (tester) async {
      await open(tester, FakeRepository(messages: [text('Салом')]));
      final at = tester.getTopLeft(said('Салом')).dx;
      final finger = await tester.startGesture(tester.getCenter(said('Салом')));
      await finger.moveBy(const Offset(30, 0));
      await finger.moveBy(const Offset(90, 0));
      await tester.pump();
      expect(tester.getTopLeft(said('Салом')).dx, at);
      await finger.up();
      await settle(tester);
      expect(find.byType(ReplyPreview), findsNothing);
    });
  });

  group('8 a message that did not go', () {
    Message failed() => text('Салом',
        from: 'me', state: MessageState.failed, clientId: 'f1');

    testWidgets('says so under the bubble, and a tap sends it again',
        (tester) async {
      final repository = FakeRepository(messages: [failed()]);
      await open(tester, repository);

      final line = find.text(ru.t('app.not_sent_again'));
      expect(line, findsOneWidget);
      final press = find.ancestor(of: line, matching: find.byType(InkWell));
      expect(tester.getSize(press.first).height, greaterThanOrEqualTo(48));

      await tester.tap(line);
      await settle(tester);
      expect(repository.retried, ['f1']);
    });

    testWidgets('offers to send again and to delete, and deleted it is gone',
        (tester) async {
      final repository = FakeRepository(messages: [failed()]);
      await open(tester, repository);

      await tester.longPress(said('Салом'));
      await settle(tester);
      expect(find.text(ru.t('kit.retry')), findsOneWidget);
      expect(find.text(ru.t('kit.reply')), findsNothing);

      await tester.tap(find.text(ru.t('conversations.delete')));
      await settle(tester);
      expect(repository.discarded, ['f1']);
      expect(said('Салом'), findsNothing);
    });
  });

  group('21 the menu offers what works for the message pressed', () {
    testWidgets('a photo with no words cannot be copied', (tester) async {
      await open(tester, FakeRepository(messages: [attachment('image')]));

      await tester.longPress(find.byIcon(Icons.image_outlined));
      await settle(tester);
      expect(find.text(ru.t('kit.reply')), findsOneWidget);
      expect(find.text(ru.t('conversations.copy')), findsNothing);
    });

    testWidgets('a service line has no menu', (tester) async {
      await open(
        tester,
        FakeRepository(messages: [
          service('member_removed', {'user_id': 'u2'}, by: 'u2'),
        ]),
      );

      final line = find.text(
          ru.t('conversations.sys_left', {'who': farrukh.displayName}));
      await tester.longPress(line);
      await settle(tester);
      expect(find.text(ru.t('conversations.copy')), findsNothing);
      expect(find.text(ru.t('kit.reply')), findsNothing);
    });
  });

  testWidgets('23 an attachment carries the answered message', (tester) async {
    final repository = FakeRepository(messages: [text('Салом', seq: 7)]);
    final media = FakeMedia()
      ..picked = PickedMedia(
          file: File('/nowhere/x'),
          name: 'акс.jpg',
          mime: 'image/jpeg',
          size: 1000);
    await open(tester, repository, media: media);

    await tester.longPress(said('Салом'));
    await settle(tester);
    await tester.tap(find.text(ru.t('kit.reply')));
    await settle(tester);
    expect(find.byIcon(Icons.close), findsOneWidget);

    await tester.tap(find.byTooltip(ru.t('kit.attach')));
    await settle(tester);
    await tester.tap(find.text(ru.t('from_gallery')));
    await settle(tester);

    expect(repository.sent.single['reply_to_seq'], 7);
    expect(find.byIcon(Icons.close), findsNothing);
  });

  testWidgets('29 the way out of a reply is named in the reader\'s language',
      (tester) async {
    await open(tester, FakeRepository(messages: [text('Салом', seq: 7)]));
    await tester.longPress(said('Салом'));
    await settle(tester);
    await tester.tap(find.text(ru.t('kit.reply')));
    await settle(tester);

    expect(find.byTooltip(ru.t('app.close_reply')), findsOneWidget);
  });

  group('24 a screen reader hears each message as one thing', () {
    testWidgets('author, words, time and whether it was read', (tester) async {
      final handle = tester.ensureSemantics();
      await open(
        tester,
        FakeRepository(
          chats: [chat(othersReadUpToSeq: 2)],
          messages: [
            text('аз вай', at: noon),
            text('хонда шуд', from: 'me', seq: 2, at: noon),
            text('равон шуд', from: 'me', seq: 3, at: noon),
          ],
        ),
      );

      Finder one(List<String> parts) => find.bySemanticsLabel(RegExp(
          parts.map(RegExp.escape).join('.*'),
          dotAll: true));

      expect(one([nozanin.displayName, 'аз вай', '12:00']), findsOneWidget);
      expect(one([ru.t('conversations.you'), 'хонда шуд', '12:00', ru.t('kit.tick.read')]),
          findsOneWidget);
      expect(one([ru.t('conversations.you'), 'равон шуд', ru.t('kit.tick.sent')]),
          findsOneWidget);
      handle.dispose();
    });

    testWidgets('a photo as a photo from somebody', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester, FakeRepository(messages: [attachment('image')]));

      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(
            ru.t('app.photo_from', {'name': nozanin.displayName})))),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('26 the history that did not come', () {
    testWidgets('says so and offers to ask again', (tester) async {
      final repository = FakeRepository()..history = HistoryState.failed;
      await open(tester, repository);

      expect(find.text(ru.t('conversations.load_failed_title')), findsOneWidget);
      await tester.tap(find.text(ru.t('kit.retry')));
      await settle(tester);
      expect(repository.historyRetries, 1);
    });

    testWidgets('says so above what is already on the phone', (tester) async {
      final repository = FakeRepository(messages: [text('Салом')])
        ..history = HistoryState.failed;
      await open(tester, repository);

      expect(find.text(ru.t('conversations.load_failed_title')), findsOneWidget);
      expect(said('Салом'), findsOneWidget);
    });
  });

  testWidgets('27 members are counted in the words the number takes',
      (tester) async {
    for (final (kind, count, key) in [
      ('group', 3, 'people.n.members'),
      ('group', 21, 'people.n.members'),
      ('channel', 5, 'people.n.subscribers'),
    ]) {
      await open(tester,
          FakeRepository(chats: [chat(kind: kind, memberCount: count)]));
      expect(find.text(ru.n(key, count)), findsOneWidget, reason: '$kind $count');
    }
  });

  group('the light', () {
    testWidgets('crosses a message seen waiting here, and no other',
        (tester) async {
      final repository = FakeRepository(messages: [
        text('пештар', from: 'me', clientId: 'old'),
        text('нав', from: 'me', clientId: 'new', state: MessageState.pending),
      ]);
      await open(tester, repository);
      List<bool> passed() => [
            for (final id in ['old', 'new'])
              tester
                  .widget<LightPass>(find.descendant(
                    of: find.byKey(ValueKey(id)),
                    matching: find.byType(LightPass),
                  ))
                  .passed,
          ];
      expect(passed(), [false, false]);

      repository.messages = [
        text('пештар', from: 'me', clientId: 'old'),
        text('нав', from: 'me', clientId: 'new'),
      ];
      await settle(tester);
      expect(passed(), [false, true]);
    });
  });

  testWidgets('a deleted message draws nothing, and its quote says so',
      (tester) async {
    await open(
      tester,
      FakeRepository(messages: [
        text('пинҳон', seq: 1, deleted: true),
        text('ҷавоб', seq: 2, replyTo: 1),
      ]),
    );

    expect(said('пинҳон'), findsNothing);
    expect(find.text(ru.t('conversations.original_gone')), findsOneWidget);
  });

  testWidgets('read is said again when a newer message arrives',
      (tester) async {
    final repository = FakeRepository(messages: [text('як', seq: 1)]);
    await open(tester, repository);
    repository.messages = [text('як', seq: 1), text('ду', seq: 2)];
    await settle(tester);

    expect(repository.read, [1, 2]);
  });
}
