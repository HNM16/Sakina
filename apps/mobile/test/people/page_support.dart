/// One page about people over a real repository and a server that writes down
/// what it was asked.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/network.dart';
import 'package:sakina/src/photo_store.dart';
import 'package:sakina/src/ui/page_route.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/ui/sections/sections.dart';
import 'package:sakina/src/voice/voice_player.dart';

import '../data/support.dart' as data;
import '../fakes.dart'
    show FakeMedia, FakeSettings, FakeUse, frame, phone, silentApi;

export '../data/support.dart'
    show FakeServer, Json, TestPhone, dataTest, settle, useTestDatabases, user;

const me = data.me;
const zarina = 'zarina';
const bobo = 'bobo';

/// Where a page asked to go, in place of going there.
class Gone extends SakinaSectionPages {
  Gone();

  final asked = <String>[];

  @override
  final ValueNotifier<bool> scans = ValueNotifier(true);

  @override
  Future<void> chat(
    BuildContext context,
    SectionScope scope,
    String chatId, {
    int? seq,
    bool searching = false,
    bool fresh = false,
    PickedMedia? arrived,
  }) async =>
      asked.add('chat $chatId${fresh ? ' fresh' : ''}${searching ? ' searching' : ''}');

  @override
  Future<void> person(
    BuildContext context,
    SectionScope scope,
    String personId, {
    String? roomId,
  }) async =>
      asked.add('person $personId${roomId == null ? '' : ' in $roomId'}');

  @override
  Future<void> channel(BuildContext context, SectionScope scope, ChannelCard card) async =>
      asked.add('channel ${card.username}');

  @override
  Future<void> invite(BuildContext context, SectionScope scope) async =>
      asked.add('invite');

  @override
  Future<void> scan(BuildContext context, SectionScope scope) async => asked.add('scan');
}

/// A chat as the server lists it.
data.Json room(
  String id, {
  String kind = 'group',
  String title = 'Оила',
  String role = 'member',
  int count = 3,
  String? username,
  String? about,
  String? avatarKey,
  List<data.Json>? members,
}) =>
    {
      ...data.chat(
        id,
        kind: kind,
        title: title,
        members: members ?? [data.user(me), data.user(zarina, name: 'Зарина')],
      ),
      'role': role,
      'member_count': count,
      'username': username,
      'description': about,
      'avatar_key': avatarKey,
      'can_post': kind != 'channel' || role != 'member',
    };

/// The direct chat with somebody.
data.Json direct(String id, String other, String name, {String? username}) => data.chat(
      id,
      members: [data.user(me), data.user(other, name: name, username: username)],
      lastSeq: 1,
      last: data.message(1, chat: id, from: other, text: 'Салом'),
    );

data.Json member(String id, String role, {String? name, String? username}) =>
    {...data.user(id, name: name, username: username), 'role': role};

/// A gallery that hands over what [picked] holds, made smaller as it is.
class Gallery extends FakeMedia {
  @override
  Future<PickedMedia> smaller(PickedMedia photo) async => photo;
}

class Sheet {
  Sheet(this.tester, this.server, this.it, this.scope, this.pages);

  final WidgetTester tester;
  final data.FakeServer server;
  final data.TestPhone it;
  final SectionScope scope;
  final Gone pages;

  /// Lets what is under way happen, and [time] go by.
  Future<void> wait([Duration time = const Duration(seconds: 1)]) async {
    await data.settle(tester, time);
    await data.settle(tester, const Duration(seconds: 1));
  }

  Future<void> open(Widget Function(SectionScope scope) page) async {
    Navigator.of(tester.element(find.byKey(const ValueKey('under'))))
        .push<void>(SakinaPageRoute(builder: (_) => page(scope)))
        .ignore();
    await wait();
  }

  Future<void> tap(Finder what) async {
    await tester.ensureVisible(what);
    await tester.pump();
    await tester.tap(what);
    await wait();
  }

  /// Something the server says of its own accord.
  Future<void> hear(String kind, data.Json what) async {
    server.wire.say(kind, what);
    await wait();
  }

  /// Lets every notice go, so that no timer is left.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    await data.settle(tester, const Duration(seconds: 30));
  }
}

/// A signed-in phone with [server] behind it, and nothing open yet.
Future<Sheet> openPhone(
  WidgetTester tester,
  data.FakeServer server, {
  String language = 'ru',
  Size size = const Size(400, 900),
  double text = 1,
  TargetPlatform platform = TargetPlatform.android,
  Gallery? gallery,
}) async {
  phone(tester, size);
  final it = await data.TestPhone.start(tester, server);
  final media = gallery ?? Gallery();
  final pages = Gone();
  final scope = SectionScope(
    repository: it.repository,
    media: media,
    photos: PhotoStore(silentApi()),
    pages: pages,
    tab: ValueNotifier('chats'),
    settings: FakeSettings(),
    network: PhoneNetwork.silent(NetworkKind.wifi),
    use: FakeUse(),
    alerts: NoAlerts(),
    voices: VoicePlayer(repository: it.repository, media: media),
    deviceId: 'device',
    selfName: 'Некруз',
    language: language,
    onLanguageChanged: (_) async {},
    themeId: null,
    onThemeChanged: (_) async {},
    onTextSizeChanged: (_) async {},
    onSignOut: () async {},
  );
  await tester.pumpWidget(
    frame(
      const Scaffold(key: ValueKey('under'), body: SizedBox()),
      language: language,
      textScale: text,
      platform: platform,
      brightness: Brightness.light,
    ),
  );
  final page = Sheet(tester, server, it, scope, pages);
  await page.wait();
  return page;
}
