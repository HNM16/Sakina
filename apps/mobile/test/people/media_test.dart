// The newest photos and files on the page of a room, and the page with all.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/sections/chats/media/picture_tile.dart';
import 'package:sakina/src/ui/sections/chats/people/room_page.dart';

import '../data/support.dart' show answer, message;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

Json sent(int seq, String kind, String name) => {
      ...message(seq, chat: 'c1', from: zarina),
      'payload': {'type': 'media', 'kind': kind, 'name': name, 'key': 'k$seq', 'size': 2048},
    };

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);
  useTestDatabases();

  FakeServer world(List<Json> messages) {
    final server = FakeServer()..chats = [room('c1')];
    server.history['c1'] = messages;
    server.onRequest = (request) => request.url.path == '/v1/chats/c1/members'
        ? answer({'members': const <Object>[], 'total': 0})
        : null;
    return server;
  }

  Future<Sheet> open(WidgetTester tester, List<Json> messages) async {
    final page = await openPhone(tester, world(messages), size: const Size(400, 1600));
    // What a chat holds is on the phone once it was opened.
    page.it.repository.openChat('c1').ignore();
    await page.wait();
    page.it.repository.closeChat('c1');
    await page.open((scope) => RoomPage(scope: scope, chatId: 'c1'));
    return page;
  }

  dataTest('nothing was sent: no section', (tester) async {
    final page = await open(tester, []);
    expect(find.text(ru.t('people.person.media')), findsNothing);
    await page.close();
  });

  dataTest('three photos and the files, and a way to all of them', (tester) async {
    final page = await open(tester, [
      for (var seq = 1; seq <= 4; seq++) sent(seq, 'image', 'a$seq.jpg'),
      sent(5, 'file', 'рӯйхат.pdf'),
    ]);
    expect(find.byType(PictureTile), findsNWidgets(3));
    expect(find.text('рӯйхат.pdf'), findsOneWidget);
    // One thing to press each, and it says when it was sent.
    final photo = ru.t('kit.photo');
    expect(find.bySemanticsLabel(RegExp('^$photo, .+')), findsNWidgets(3));
    expect(find.bySemanticsLabel(photo), findsNothing);
    await page.tap(find.text('рӯйхат.pdf'));
    expect(page.pages.asked, ['chat c1']);
    await page.tap(find.text(ru.t('app.media_all')));
    expect(find.byType(PictureTile), findsNWidgets(4));
    await page.close();
  });
}
