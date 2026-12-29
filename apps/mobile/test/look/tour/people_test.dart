// The pages about people, groups and channels, in every state.
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/sections/chats/people/add_people_page.dart';
import 'package:sakina/src/ui/sections/chats/people/channel_page.dart';
import 'package:sakina/src/ui/sections/chats/people/invite_page.dart';
import 'package:sakina/src/ui/sections/chats/people/media_section.dart';
import 'package:sakina/src/ui/sections/chats/people/members_page.dart';
import 'package:sakina/src/ui/sections/chats/people/new_chat_page.dart';
import 'package:sakina/src/ui/sections/chats/people/person_page.dart';
import 'package:sakina/src/ui/sections/chats/people/room_form_page.dart';
import 'package:sakina/src/ui/sections/chats/people/room_page.dart';

import '../../people/support.dart';
import '../../you/support.dart' show FakeCamera;
import 'phones.dart';

void main() {
  for (final phone in phones) {
    testWidgets('people, the first time, on ${phone.name}', (tester) async {
      FakeCamera();
      final bench = await openOn(tester, phone, newcomer: true);
      await bench.show(NewChatPage(scope: bench.scope));
      await look(bench, phone, 'new-chat.first');
      await bench.close();
    });

    testWidgets(
      'people on ${phone.name}',
      (tester) async {
        // Somebody nobody of this phone knows, with the first name of somebody
        // it does.
        final stranger = DemoPerson('farrukh2', 31, 'Фаррух Содиқов', username: 'farrukh');
        demoPeople.add(stranger);
        addTearDown(() => demoPeople.remove(stranger));

        FakeCamera();
        final bench = await openOn(tester, phone);
        Future<void> shot(String what) => look(bench, phone, what);
        final people = bench.scope.repository.people;
        final oila = demoChatIds['oila']!;
        final mahalla = demoChatIds['mahalla']!;
        final brigada = demoChatIds['brigada']!;
        final zarina = demoPerson('zarina').id;
        final farrukh = demoPerson('farrukh').id;

        // New chat.
        await bench.show(NewChatPage(scope: bench.scope));
        await bench.wait(const Duration(seconds: 2));
        await shot('new-chat.default');
        await type(bench, 'зар');
        await shot('new-chat.results');
        await type(bench, 'farrukh');
        await bench.wait(const Duration(seconds: 1));
        await shot('new-chat.results-handle');
        await type(bench, '@nobody_here');
        await bench.wait(const Duration(seconds: 1));
        await shot('new-chat.none-handle');
        await type(bench, 'Қурбон');
        await shot('new-chat.none');
        await type(bench, '');
        await bench.offline(true);
        await shot('new-chat.offline');
        await bench.offline(false);

        // Invite.
        await bench.show(InvitePage(scope: bench.scope));
        await bench.wait(const Duration(seconds: 2));
        await shot('invite.app');

        // A person.
        await bench.show(PersonPage(scope: bench.scope, personId: zarina));
        await shot('person.default');
        await bench.offline(true);
        await shot('person.offline');
        await bench.offline(false);
        // What was sent is on the phone once the chat was opened.
        final ocha = bench.scope.repository.people.chatWithKnown(demoPerson('ocha').id)!;
        bench.scope.repository.openChat(ocha.id).ignore();
        await bench.wait(const Duration(seconds: 1));
        bench.scope.repository.closeChat(ocha.id);
        await bench.show(PersonPage(scope: bench.scope, personId: demoPerson('ocha').id));
        await bench.wait(const Duration(seconds: 5));
        await shot('person.media');
        await bench.show(MediaPage(scope: bench.scope, chatId: ocha.id));
        await bench.wait(const Duration(seconds: 3));
        await shot('person.media-all');
        await bench.show(PersonPage(scope: bench.scope, personId: demoPerson('ocha').id));
        await bench.wait(const Duration(seconds: 1));
        await tester.tap(find
            .descendant(of: find.byType(PersonPage), matching: find.byType(SakinaFace))
            .first);
        await bench.wait(const Duration(seconds: 3));
        await shot('person.photo');
        await bench.show(PersonPage(scope: bench.scope, personId: stranger.id));
        await shot('person.stranger');
        await bench.done(people.block(stranger.id));
        await bench.wait(const Duration(milliseconds: 500));
        await shot('person.blocked');
        await bench.done(people.unblock(stranger.id));
        await bench.show(PersonPage(scope: bench.scope, personId: farrukh, roomId: oila));
        await shot('person.in-room');

        // Rooms: a member of one, an admin of one, the owner of two.
        await bench.show(RoomPage(scope: bench.scope, chatId: brigada));
        await shot('room.member');
        await bench.show(MembersPage(scope: bench.scope, chatId: brigada));
        await bench.wait(const Duration(seconds: 1));
        await shot('members.default');
        await bench.show(RoomPage(scope: bench.scope, chatId: oila));
        await shot('room.admin');
        await bench.offline(true);
        await shot('room.offline');
        await bench.offline(false);
        await bench.show(RoomPage(scope: bench.scope, chatId: mahalla));
        // Its photo has come.
        await bench.wait(const Duration(seconds: 5));
        await shot('room.channel');

        // Leaving.
        await bench.show(RoomPage(scope: bench.scope, chatId: oila));
        await press(bench, bench.words('people.room.leave'));
        await shot('leave.group');
        await press(bench, bench.words('kit.cancel'));
        await bench.show(RoomPage(scope: bench.scope, chatId: mahalla));
        await press(bench, bench.words('people.room.unsubscribe'));
        await shot('leave.channel');
        await press(bench, bench.words('kit.cancel'));

        // Reporting.
        await bench.show(RoomPage(scope: bench.scope, chatId: brigada));
        await press(bench, bench.words('people.report.do'));
        await shot('report.default');
        await press(bench, bench.words('people.report.fraud'));
        await shot('report.chosen');
        await bench.offline(true);
        await shot('report.offline');
        await bench.offline(false);
        await back(bench);

        // Adding people.
        await bench.show(AddPeoplePage(scope: bench.scope, chatId: brigada));
        await shot('add.default');
        await press(bench, demoPerson('zarina').name);
        await press(bench, demoPerson('madina').name);
        await shot('add.chosen');
        await bench.show(AddPeoplePage(scope: bench.scope, chatId: brigada, refused: [zarina]));
        await shot('add.refused');
        await bench.show(AddPeoplePage(scope: bench.scope, chatId: brigada));
        await press(bench, demoPerson('zarina').name);
        await shot('add.to-group');
        await bench.show(AddPeoplePage(scope: bench.scope));
        await press(bench, demoPerson('zarina').name);
        await press(bench, demoPerson('ocha').name);
        await shot('add.new-group');

        // A new group.
        await press(bench, bench.words('people.add.next'));
        await shot('create-group.default');
        await type(bench, 'Хонаводаи Раҳимовҳо ва ҳамсояҳо');
        await shot('create-group.filled');
        await bench.offline(true);
        await shot('create-group.offline');
        await bench.offline(false);

        // A new channel.
        await bench.show(RoomFormPage.newChannel(scope: bench.scope));
        await shot('create-channel.default');
        await type(bench, 'Боғи Гулистон', at: 0);
        await type(bench, 'Боғ, дарахт, об.', at: 1);
        await type(bench, 'bogi_gulis', at: 2, wait: const Duration(milliseconds: 100));
        await shot('create-channel.checking');
        await bench.wait(const Duration(seconds: 2));
        await shot('create-channel.filled');
        await type(bench, 'guliston_mahalla', at: 2);
        await bench.wait(const Duration(seconds: 2));
        await shot('create-channel.taken');
        await bench.offline(true);
        await shot('create-channel.offline');
        await bench.offline(false);

        // Owned by me.
        final group = (await bench.done(
          people.createGroup(title: 'Варзиш', people: [zarina, farrukh]),
        ))
            .chat;
        final channel = await bench.done(
          people.createChannel(
            title: 'Боғи Гулистон',
            description: 'Боғ, дарахт, об.',
            username: 'bogi_guliston',
          ),
        );
        await bench.wait(const Duration(seconds: 2));
        await bench.show(RoomPage(scope: bench.scope, chatId: group.id));
        await shot('room.owner');
        await press(bench, bench.words('people.room.rule.history'));
        await shot('room.new-members-see');
        await back(bench);
        await bench.show(RoomPage(scope: bench.scope, chatId: channel.id));
        await shot('room.own-channel');
        await bench.show(RoomFormPage.edit(scope: bench.scope, chatId: group.id));
        await shot('create-group.edit');
        await bench.show(RoomFormPage.edit(scope: bench.scope, chatId: channel.id));
        await shot('create-channel.edit');

        // A channel one is not in.
        const card = ChannelCard(
          id: '',
          username: 'zarina_kitob',
          title: 'Китобхонаи Зарина',
        );
        final found = await bench.done(people.find(card.username));
        final kitob = (found! as ChannelTarget).channel;
        await bench.show(ChannelPage(scope: bench.scope, card: kitob));
        await shot('channel.default');
        await bench.offline(true);
        await shot('channel.offline');
        await bench.offline(false);
        await press(bench, bench.words('people.channel.join'));
        await bench.wait(const Duration(seconds: 2));
        await shot('channel.joined');

        await bench.close();
      },
      timeout: const Timeout(Duration(minutes: 8)),
    );
  }
}
