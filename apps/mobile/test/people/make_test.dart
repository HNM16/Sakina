// Making a group and a channel, and changing one: what was typed is kept, and
// nothing is made twice.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/sections/chats/people/add_people_page.dart';
import 'package:sakina/src/ui/sections/chats/people/make_group_page.dart';
import 'package:sakina/src/ui/sections/chats/people/room_form_page.dart';

import '../data/support.dart' show answer, refusal;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

/// Somebody with a chat with me, so that they can be chosen.
List<Json> known() => [
      direct('c2', zarina, 'Зарина'),
      direct('c3', bobo, 'Бобоҷон'),
    ];

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);
  useTestDatabases();

  Finder field(int at) => find.byType(EditableText).at(at);

  SakinaButton button(WidgetTester tester, String key) =>
      tester.widget<SakinaButton>(find.widgetWithText(SakinaButton, ru.t(key)));

  Future<void> type(Sheet page, int at, String text) async {
    await page.tester.enterText(field(at), text);
    await page.wait();
  }

  /// From the page of choosing to the page of the name, with Зарина and
  /// Бобоҷон chosen and a name typed.
  Future<Sheet> toCreate(WidgetTester tester, FakeServer server) async {
    final page = await openPhone(tester, server);
    await page.open((scope) => AddPeoplePage(scope: scope));
    expect(button(tester, 'people.add.next').onPressed, isNull);
    await page.tap(find.text('Зарина'));
    await page.tap(find.text('Бобоҷон'));
    await page.tap(find.text(ru.t('people.add.next')));
    expect(button(tester, 'people.make.name_first').onPressed, isNull);
    await type(page, 0, 'Ном');
    return page;
  }

  Json made(String id, {String kind = 'group'}) =>
      {...room(id, kind: kind, title: 'Ном', role: 'owner'), 'members': const <Object>[]};

  dataTest('a group with a refused person is made, and says who', (tester) async {
    final server = FakeServer()..chats = known();
    server.onRequest = (request) =>
        request.method == 'POST' && request.url.path == '/v1/chats'
            ? answer({...made('g1'), 'refused': [zarina]})
            : null;
    final page = await toCreate(tester, server);
    await page.tap(find.text(ru.t('people.group.create')));

    expect(server.asked('POST', '/v1/chats'), hasLength(1));
    expect(page.pages.asked, ['chat g1 fresh']);
    expect(find.text(ru.t('app.add_refused', {'name': 'Зарина'})), findsOneWidget);
    await page.close();
  });

  dataTest('a cross takes somebody out, and the rest stay chosen', (tester) async {
    final server = FakeServer()..chats = known();
    final page = await toCreate(tester, server);
    await page.tap(find.byTooltip(ru.t('people.group.drop', {'name': 'Зарина'})));
    expect(find.text('Зарина'), findsNothing);
    expect(find.text('Бобоҷон'), findsOneWidget);
    await page.tap(find.byTooltip(ru.t('people.group.drop', {'name': 'Бобоҷон'})));
    // The server makes no group of one.
    expect(button(tester, 'people.group.create').onPressed, isNull);
    await page.close();
  });

  group('a group whose answer was lost', () {
    late FakeServer server;
    late List<Json> chats;
    late bool lost;

    setUp(() {
      chats = known();
      lost = true;
      server = FakeServer()..chats = known();
      server.onRequest = (request) {
        if (request.url.path != '/v1/chats') return null;
        if (request.method == 'GET') return answer({'chats': chats});
        chats = [...chats, made('g${chats.length}')];
        if (lost) {
          lost = false;
          throw http.ClientException('no road');
        }
        return answer(chats.last);
      };
    });

    List<String> asked() => [
          for (final r in server.requests)
            if (r.url.path == '/v1/chats') r.method,
        ];

    dataTest('is found by the second try, and not made twice', (tester) async {
      final page = await toCreate(tester, server);
      server.requests.clear();
      await page.tap(find.text(ru.t('people.group.create')));
      expect(page.pages.asked, isEmpty);
      expect(find.text(ru.problem(const ApiException('network', ''))), findsOneWidget);
      expect(button(tester, 'people.group.create').onPressed, isNotNull);

      await page.tap(find.text(ru.t('people.group.create')));
      expect(page.pages.asked, ['chat g2 fresh']);
      expect(asked(), ['POST', 'GET']);
      await page.close();
    });

    dataTest('is made when it was not there', (tester) async {
      final page = await toCreate(tester, server);
      server.requests.clear();
      await page.tap(find.text(ru.t('people.group.create')));
      chats.removeLast();
      await page.tap(find.text(ru.t('people.group.create')));
      expect(page.pages.asked, ['chat g2 fresh']);
      expect(asked(), ['POST', 'GET', 'POST']);
      await page.close();
    });

    dataTest('is one request when the answer came', (tester) async {
      lost = false;
      final page = await toCreate(tester, server);
      server.requests.clear();
      await page.tap(find.text(ru.t('people.group.create')));
      expect(page.pages.asked, ['chat g2 fresh']);
      expect(asked(), ['POST']);
      await page.close();
    });
  });

  group('a new channel', () {
    /// Free by the check, and [taken] when it comes to making it.
    FakeServer world({bool taken = false}) {
      final server = FakeServer()..chats = known();
      server.onRequest = (request) {
        if (request.url.path.endsWith('/status')) {
          final name = request.url.path.split('/')[3];
          return answer({'username': name, 'status': name == 'busy_1' ? 'taken' : 'free'});
        }
        if (request.method == 'POST' && request.url.path == '/v1/chats') {
          return taken
              ? answer({
                  'error': {'code': 'conflict', 'message': '@bogi_1 is already taken'},
                }, 409)
              : answer(made('k1', kind: 'channel'));
        }
        return null;
      };
      return server;
    }

    int checks(FakeServer server) =>
        server.requests.where((r) => r.url.path.endsWith('/status')).length;

    Future<Sheet> open(WidgetTester tester, FakeServer server) async {
      final page = await openPhone(tester, server, size: const Size(400, 1000));
      await page.open((scope) => RoomFormPage.newChannel(scope: scope));
      return page;
    }

    dataTest('the @name is checked once, a moment after the last letter', (tester) async {
      final server = world();
      final page = await open(tester, server);
      var typed = '';
      for (final letter in 'bogi_1'.split('')) {
        typed += letter;
        await tester.enterText(field(2), typed);
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(checks(server), 0);
      await page.wait();
      expect(checks(server), 1);
      expect(find.text(ru.t('you.username.free', {'name': 'bogi_1'})), findsOneWidget);
      await page.close();
    });

    dataTest('what cannot be a name is said without asking', (tester) async {
      final server = world();
      final page = await open(tester, server);
      for (final (typed, key) in [
        ('боғ', 'you.username.letters'),
        ('1bogi', 'you.username.start'),
        ('bog', 'people.channel.link_short'),
        ('', 'app.channel_name_hint'),
      ]) {
        await type(page, 2, typed);
        expect(find.text(ru.t(key)), findsOneWidget, reason: typed);
      }
      expect(checks(server), 0);
      await page.close();
    });

    dataTest('a taken @name keeps the form as it was', (tester) async {
      final server = world(taken: true);
      final page = await open(tester, server);
      await type(page, 0, 'Боғ');
      await type(page, 1, 'Дарахт');
      await type(page, 2, 'bogi_1');
      await page.tap(find.text(ru.t('people.channel.create')));

      expect(find.byType(RoomFormPage), findsOneWidget);
      expect(find.textContaining('@bogi_1 уже занято. Добавьте город или год'), findsOneWidget);
      for (final (at, text) in [(0, 'Боғ'), (1, 'Дарахт'), (2, 'bogi_1')]) {
        expect(tester.widget<EditableText>(field(at)).controller.text, text);
      }
      expect(button(tester, 'people.channel.create').onPressed, isNull);
      expect(page.pages.asked, isEmpty);
      await page.close();
    });

    dataTest('made: the chat opens', (tester) async {
      final server = world();
      final page = await open(tester, server);
      await type(page, 0, 'Ном');
      await page.tap(find.text(ru.t('people.channel.create')));
      expect(page.pages.asked, ['chat k1 fresh']);
      await page.close();
    });

    dataTest('with no network it says so, and the button comes back', (tester) async {
      final server = world();
      final page = await open(tester, server);
      await type(page, 0, 'Ном');
      server.unreachable = true;
      await page.tap(find.text(ru.t('people.channel.create')));
      expect(find.text(ru.problem(const ApiException('network', ''))), findsOneWidget);
      expect(button(tester, 'people.channel.create').busy, isFalse);
      expect(button(tester, 'people.channel.create').onPressed, isNotNull);
      await page.close();
    });
  });

  group('changing a room', () {
    FakeServer world({bool refuses = false, String role = 'owner'}) {
      final server = FakeServer()
        ..chats = [
          room('c1', kind: 'channel', title: 'Боғ', role: role, username: 'bogi_1', about: 'Об'),
        ];
      server.onRequest = (request) {
        if (request.method == 'PATCH') {
          return refuses
              ? refusal(403, 'forbidden')
              : answer(room('c1', kind: 'channel', title: 'Боғи нав', role: role));
        }
        return null;
      };
      return server;
    }

    Future<Sheet> open(WidgetTester tester, FakeServer server) async {
      final page = await openPhone(tester, server, size: const Size(400, 1000));
      await page.open((scope) => RoomFormPage.edit(scope: scope, chatId: 'c1'));
      return page;
    }

    dataTest('saves what was changed and no more', (tester) async {
      final server = world();
      final page = await open(tester, server);
      expect(button(tester, 'people.save').onPressed, isNull);
      await type(page, 0, 'Боғи нав');
      await page.tap(find.text(ru.t('people.save')));
      expect(server.asked('PATCH', '/v1/chats/c1').single.body, '{"title":"Боғи нав"}');
      expect(find.byType(RoomFormPage), findsNothing);
      expect(find.text(ru.t('you.edit.unsaved')), findsNothing);
      await page.close();
    });

    dataTest('a save that failed keeps everything that was typed', (tester) async {
      final page = await open(tester, world(refuses: true));
      await type(page, 0, 'Боғи нав');
      await page.tap(find.text(ru.t('people.save')));
      expect(find.byType(RoomFormPage), findsOneWidget);
      expect(tester.widget<EditableText>(field(0)).controller.text, 'Боғи нав');
      expect(
        find.text(ru.problem(const ApiException('forbidden', '', status: 403))),
        findsOneWidget,
      );
      await page.close();
    });

    dataTest('left unsaved: said, and the way back brings the page as it was', (tester) async {
      final page = await open(tester, world());
      await type(page, 0, 'Боғи нав');
      await page.tap(find.byTooltip(ru.t('kit.back')));
      expect(find.byType(RoomFormPage), findsNothing);
      expect(find.text(ru.t('you.edit.unsaved')), findsOneWidget);
      await page.tap(find.text(ru.t('kit.undo')));
      expect(tester.widget<EditableText>(field(0)).controller.text, 'Боғи нав');
      expect(button(tester, 'people.save').onPressed, isNotNull);
      await page.close();
    });

    dataTest('only the owner changes the @name', (tester) async {
      final page = await open(tester, world(role: 'admin'));
      expect(tester.widget<EditableText>(field(2)).readOnly, isTrue);
      await page.close();
    });
  });

  dataTest('a photo for a new group is chosen, and taken away again', (tester) async {
    final file = File('${Directory.systemTemp.path}/sakina_people_photo.png');
    final gallery = Gallery()
      ..picked = PickedMedia(file: file, name: 'a.png', mime: 'image/png', size: 1);
    final page = await openPhone(tester, FakeServer(), gallery: gallery);
    await page.open((scope) => MakeGroupPage(scope: scope, draft: GroupDraft()));
    File? shown() => tester
        .widgetList<SakinaFace>(find.byType(SakinaFace))
        .map((face) => face.file)
        .nonNulls
        .firstOrNull;

    await page.tap(find.bySemanticsLabel(ru.t('you.edit.pick')));
    expect(find.text(ru.t('you.edit.remove')), findsNothing);
    await page.tap(find.text(ru.t('from_gallery')));
    expect(shown()?.path, file.path);

    await page.tap(find.bySemanticsLabel(ru.t('you.edit.another')));
    await page.tap(find.text(ru.t('you.edit.remove')));
    expect(shown(), isNull);
    await page.close();
  });

  dataTest('the way back from the form is named in Tajik', (tester) async {
    final tg = words('tg');
    final page = await openPhone(tester, FakeServer(), language: 'tg');
    await page.open((scope) => MakeGroupPage(scope: scope, draft: GroupDraft()));
    expect(find.byTooltip(tg.t('kit.back')), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
    expect(find.byIcon(SakinaIcons.back), findsOneWidget);
    await page.close();
  });
}
