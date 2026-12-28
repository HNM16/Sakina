/// Everything the app asks about people, rooms and its own account, asked
/// through the repository and answered by the server of the trial app.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/demo/demo_server.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/photo_store.dart';
import 'package:sakina/src/settings.dart';

import '../bench.dart';

Matcher _refusal(String code) =>
    throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

String _id(String person) => demoPerson(person).id;
String _chat(String key) => demoChatIds[key]!;

/// A test over the whole app, closed at its end.
void _benchTest(String name, Future<void> Function(Bench bench) body,
    {bool newcomer = false}) {
  testWidgets(name, (tester) async {
    final bench = await Bench.open(tester, newcomer: newcomer);
    await body(bench);
    await bench.close();
  });
}

void main() {
  _benchTest('people: cards, names, links and the chat with somebody', (bench) async {
    final repository = bench.scope.repository;
    final people = repository.people;

    final card = await bench.done(people.load(_id('umed')));
    expect((card!.displayName, card.username), ('Умед Каримов', 'umed_k'));
    expect(people.cardOf(_id('umed')), isNotNull);
    expect(await bench.done(people.load(demoId(0x999))), isNull);

    final found = await bench.done(people.find('@madina_s'));
    expect((found! as PersonTarget).person.id, _id('madina'));
    final channel = await bench.done(people.find('zarina_kitob'));
    expect((channel! as ChannelTarget).channel.memberCount, 37);
    expect(await bench.done(people.find('nobody_here')), isNull);
    expect((await bench.done(people.nameStatus('umed_k'))).state, NameState.taken);
    expect((await bench.done(people.nameStatus('nekruz_r'))).state, NameState.yours);
    expect((await bench.done(people.nameStatus('nekruz_new'))).state, NameState.free);

    final token = await bench.done(repository.account.linkToken());
    final mine = await bench.done(people.openLink(token));
    expect((mine! as PersonTarget).person.id, demoMe);
    expect(await bench.done(people.openLink('another')), isNull);

    expect([for (final group in people.sharedGroups(_id('umed'))) group.id],
        contains(_chat('brigada')));
    expect(people.chatWithKnown(_id('madina')), isNull);
    final chat = await bench.done(people.chatWith(_id('madina')));
    expect(people.chatWithKnown(_id('madina'))!.id, chat.id);
    // By now she may have written: what is empty is what she has not.
    expect(repository.chats.map((c) => c.id), contains(chat.id));
  });

  _benchTest('people: blocking, reporting and lifting it', (bench) async {
    final repository = bench.scope.repository;
    final people = repository.people;
    ChatSummary shahlo() => repository.chats.singleWhere((c) => c.id == _chat('shahlo'));

    await bench.done(people.loadBlocked());
    expect(people.blocked, isEmpty);
    await bench.done(people.block(_id('shahlo')));
    expect(people.isBlocked(_id('shahlo')), isTrue);
    expect(repository.canWrite(shahlo()), isFalse);
    await bench.done(people.loadBlocked());
    expect([for (final one in people.blocked!) one.id], [_id('shahlo')]);
    expect(people.blocked!.single.displayName, 'Шаҳло Ғафурова');

    await bench.done(people.report(ReportDraft(
      reason: ReportReason.spam,
      target: ReportTarget.person(_id('shahlo')),
    )));

    await bench.done(people.unblock(_id('shahlo')));
    expect(people.isBlocked(_id('shahlo')), isFalse);
    expect(repository.canWrite(shahlo()), isTrue);
    await bench.done(people.loadBlocked());
    expect(people.blocked, isEmpty);
  });

  _benchTest('rooms: a group from its first moment to leaving it', (bench) async {
    final repository = bench.scope.repository;
    final people = repository.people;
    await bench.done(people.block(_id('jamshed')));

    final made = await bench.done(people.createGroup(
      title: '  Сафар  ',
      people: [_id('zarina'), _id('farrukh'), _id('jamshed')],
      photo: await bench.photo('kuh'),
    ));
    final id = made.chat.id;
    ChatSummary room() => repository.chats.singleWhere((c) => c.id == id);
    expect(made.refused, [_id('jamshed')]);
    expect((room().title, room().role, room().memberCount), ('Сафар', 'owner', 3));
    expect(room().avatarKey, isNotNull);
    final shown = await bench.done(bench.scope.photos.file(room().avatarKey!, PhotoSize.small));
    expect(shown!.existsSync(), isTrue);

    await bench.done(people.loadMembers(id));
    expect([for (final one in people.membersOf(id)!.people) (one.user.id, one.role)], [
      (demoMe, 'owner'),
      (_id('zarina'), 'member'),
      (_id('farrukh'), 'member'),
    ]);

    await bench.done(people.addPeople(id, [_id('umed')]));
    await bench.done(people.setAdmin(id, _id('zarina'), true));
    await bench.done(people.removePerson(id, _id('farrukh')));
    await bench.done(people.loadMembers(id));
    expect([for (final one in people.membersOf(id)!.people) (one.user.id, one.role)], [
      (demoMe, 'owner'),
      (_id('zarina'), 'admin'),
      (_id('umed'), 'member'),
    ]);
    expect(people.membersOf(id)!.all, isTrue);

    await bench.done(people.changeRoom(id, title: 'Кӯҳҳо', description: 'Рӯзи шанбе'));
    expect((room().title, room().description), ('Кӯҳҳо', 'Рӯзи шанбе'));
    await bench.done(people.setRoomPhoto(id, null));
    expect(room().avatarKey, isNull);
    await bench.done(people.setRoomPhoto(id, await bench.photo('lola')));
    expect(room().avatarKey, isNotNull);

    await bench.done(people.leave(id));
    expect(repository.chats.map((c) => c.id), isNot(contains(id)));
  });

  _benchTest('rooms: a channel of my own, and joining one by its name', (bench) async {
    final repository = bench.scope.repository;
    final people = repository.people;

    await expectLater(
      bench.done(people.createChannel(title: 'Хабарҳо', username: 'umed_k')),
      _refusal('conflict'),
    );
    final mine = await bench.done(people.createChannel(
      title: 'Хабарҳо',
      description: 'Ҳар рӯз',
      username: '@Khabarho_1',
    ));
    expect((mine.username, mine.role, mine.canPost), ('khabarho_1', 'owner', true));
    expect((await bench.done(people.nameStatus('khabarho_1', chatId: mine.id))).state,
        NameState.yours);

    final kitob = await bench.done(people.joinChannel('zarina_kitob'));
    expect((kitob.id, kitob.memberCount), (_chat('kitob'), 38));
    expect(repository.canWrite(kitob), isFalse);
    // A reader sees who runs a channel, and not who else reads it.
    await bench.done(people.loadMembers(kitob.id));
    final shown = people.membersOf(kitob.id)!;
    expect(shown.people.first.user.id, _id('zarina'));
    expect((shown.total, shown.all), (38, false));
    await bench.done(people.leave(kitob.id));
    expect(repository.chats.map((c) => c.id), isNot(contains(kitob.id)));
  });

  _benchTest('the account: what others see of it, and its photo', (bench) async {
    final account = bench.scope.repository.account;
    await bench.done(account.loadMe());
    expect(account.me!.user.displayName, 'Некруз Раҳимов');
    expect(account.me!.about, 'Дар Маскав, то баҳор');
    expect(account.newcomer, isFalse);

    await bench.done(account.change(name: 'Некруз', about: '', username: '@Nekruz_Nav'));
    expect(account.me!.user.displayName, 'Некруз');
    expect(account.me!.user.username, 'nekruz_nav');
    expect(account.me!.about, isNull);
    await expectLater(bench.done(account.change(username: 'umed_k')), _refusal('conflict'));
    expect(bench.scope.repository.nameOf(demoMe), 'Некруз');

    await bench.done(account.setPhoto(await bench.photo()));
    expect(account.me!.user.avatarKey, isNotNull);
    await bench.done(account.setPhoto(null));
    expect(account.me!.user.avatarKey, isNull);
  });

  _benchTest('the account: its phones, and signing them out', (bench) async {
    final account = bench.scope.repository.account;
    await bench.done(account.loadDevices());
    expect(account.devices, hasLength(3));
    final own = account.devices!.singleWhere((d) => d.isPhone(bench.scope.deviceId));
    final other = account.devices!.firstWhere((d) => d.id != own.id);

    // This phone came later than the other, so a code is asked for first.
    await expectLater(bench.done(account.signOutDevice(other.id)), _refusal('code_required'));
    final sent = await bench.done(account.askDeviceCode());
    await bench.done(account.signOutDevice(other.id, code: sent.devCode));
    expect(account.devices, hasLength(2));
    await bench.done(account.signOutOthers(code: demoCode));
    expect([for (final device in account.devices!) device.id], [own.id]);
  });

  _benchTest('the account: its invitation', (bench) async {
    final account = bench.scope.repository.account;
    await bench.done(account.loadInvite());
    expect(account.invite!.code, demoInvitation);
    expect(account.invite!.remainingUses, greaterThan(0));
    // The eight characters an invitation is made of: none that is mistaken for
    // another.
    expect(demoInvitation, matches(RegExp(r'^[A-HJKMNP-Z2-9]{8}$')));
  });

  _benchTest('a photo goes up piece by piece, and one taken back leaves nothing',
      (bench) async {
    final repository = bench.scope.repository;
    final chat = _chat('oila');
    await bench.done(repository.openChat(chat));
    int theirs() => repository.messagesFor(chat).where((m) => m.isMedia && m.senderId == demoMe).length;

    await bench.done(repository.sendAttachment(chat, await bench.photo()));
    final sent = repository.messagesFor(chat).lastWhere((m) => m.isMedia);
    final shares = <double>{};
    final progress = repository.progressOf(sent.clientId);
    progress.addListener(() {
      if (progress.value case final double share) shares.add(share);
    });
    await bench.wait(const Duration(seconds: 6));
    expect(shares.length, greaterThan(3));
    expect(progress.value, isNull);
    expect(repository.messagesFor(chat).singleWhere((m) => m.clientId == sent.clientId).seq,
        isNotNull);

    await bench.done(repository.sendAttachment(chat, await bench.photo('lola')));
    final second = repository.messagesFor(chat).lastWhere((m) => m.isMedia);
    await bench.wait(const Duration(milliseconds: 900));
    expect(repository.progressOf(second.clientId).value, isNotNull);
    await bench.done(repository.discard(chat, second.clientId));
    await bench.wait(const Duration(seconds: 6));
    expect(theirs(), 1);
  });

  _benchTest('the network goes in the middle, and comes back', (bench) async {
    final repository = bench.scope.repository;
    final chat = _chat('ocha');
    await bench.done(repository.openChat(chat));
    await bench.offline(true);
    expect(repository.line, LineState.noInternet);
    await bench.done(repository.sendText(chat, 'Салом, оча'));
    Message mine() => repository.messagesFor(chat).singleWhere((m) => m.text == 'Салом, оча');
    expect(mine().seq, isNull);
    await expectLater(
        bench.done(repository.people.load(_id('ocha'))), _refusal('network'));

    await bench.offline(false);
    await bench.wait(const Duration(seconds: 3));
    expect(repository.line, LineState.fine);
    expect(mine().seq, isNotNull);

    // A server that is reached and says nothing.
    bench.server.silent = true;
    var over = false;
    repository.people.load(_id('umed')).whenComplete(() => over = true).ignore();
    await bench.wait(const Duration(seconds: 5));
    expect(over, isFalse);
    bench.server.silent = false;
  });

  _benchTest('messages are changed and deleted, for oneself and for all', (bench) async {
    final repository = bench.scope.repository;
    final chat = _chat('ocha');
    await bench.done(repository.openChat(chat));
    await bench.wait(const Duration(seconds: 2));
    await bench.done(repository.sendText(chat, 'Пагоҳ меоям'));
    await bench.wait(const Duration(seconds: 1));
    Message at(int seq) => repository.messagesFor(chat).singleWhere((m) => m.seq == seq);
    final seq = repository.messagesFor(chat).singleWhere((m) => m.text == 'Пагоҳ меоям').seq!;

    await bench.done(repository.editText(chat, seq, 'Бегоҳ меоям'));
    expect(at(seq).text, 'Бегоҳ меоям');
    expect(at(seq).editedAt, isNotNull);
    await bench.done(repository.deleteMessage(chat, seq, forEveryone: true));
    expect(at(seq).deleted, isTrue);
    await bench.done(repository.deleteMessage(chat, 1, forEveryone: false));
    expect(at(1).deleted, isTrue);
  });

  _benchTest('the whole app counts what it uses of the mobile network, and nothing of Wi-Fi',
      (bench) async {
    final (repository, use, media) = (bench.scope.repository, bench.scope.use, bench.scope.media);
    final chat = _chat('ocha');
    await bench.done(repository.openChat(chat));
    await bench.wait(const Duration(seconds: 2));
    expect(use.total, 0);

    bench.network.heard('mobile');
    final photo = repository.messagesFor(chat).firstWhere((m) => m.mediaKind == 'image');
    final file = await bench.done(media.load(photo.mediaKey!, sort: LoadSort.photos));
    final came = file.lengthSync();
    expect(use.of(LoadSort.photos), came);
    // The question where the file is, and its answer.
    expect(use.words, greaterThan(0));

    final before = use.words;
    await bench.done(repository.sendText(chat, 'Салом'));
    await bench.wait(const Duration(seconds: 1));
    expect(use.words, greaterThan(before));

    final mine = await bench.photo();
    await bench.done(repository.sendAttachment(chat, mine));
    await bench.wait(const Duration(seconds: 15));
    expect(use.of(LoadSort.photos), came + mine.size);

    // The photo of one's own goes up in two sizes, and nothing shows it here.
    final (photos, words) = (use.of(LoadSort.photos), use.words);
    await bench.done(repository.account.setPhoto(await bench.photo('lola')));
    expect(use.of(LoadSort.photos) - photos, greaterThan(use.words - words));

    bench.network.heard('wifi');
    await bench.wait(const Duration(seconds: 2));
    final total = use.total;
    await bench.done(repository.sendText(chat, 'Ман дар хона'));
    await bench.done(repository.people.load(_id('umed')));
    await bench.wait(const Duration(seconds: 1));
    expect(use.total, total);
  });
}
