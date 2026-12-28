import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../account_models.dart';
import '../../media_service.dart';
import '../../motion.dart';
import '../pages.dart';
import 'calls/calls_section.dart';
import 'chats/chats_section.dart';
import 'chats/conversation/conversation_page.dart';
import 'chats/list/search_page.dart';
import 'chats/people/channel_page.dart';
import 'chats/people/invite_page.dart';
import 'chats/people/new_chat_page.dart';
import 'chats/people/person_page.dart';
import 'chats/people/room_page.dart';
import 'explore/explore_section.dart';
import 'profile/profile_section.dart';
import 'profile/scan/scan_page.dart';
import 'profile/settings/devices_page.dart';
import 'profile/you/my_code_page.dart';
import 'section.dart';

/// The tabs, in the order they appear.
///
/// This list is the only place the app knows how many sections there are.
/// Adding one is a file under `ui/sections/` and a line here; reordering is
/// reordering this list. Neither the shell nor the bar counts or names them.
///
/// Chats is first because it is what the app is for, and because Back from
/// anywhere else in the strip goes to it (see `shell.dart`).
const sakinaSections = <SakinaSection>[ChatsSection(), ProfileSection()];

/// In the code, on no bar, opened by nothing. A section opens by moving from
/// here to [sakinaSections].
const closedSections = <SakinaSection>[CallsSection(), ExploreSection()];

/// Where every page of [SakinaPages] is.
class SakinaSectionPages extends SakinaPages {
  const SakinaSectionPages();

  /// The chats that are being read to be opened: a second press opens nothing.
  static final _reading = <String>{};

  @override
  Future<void> chat(
    BuildContext context,
    SectionScope scope,
    String chatId, {
    int? seq,
    bool searching = false,
    bool fresh = false,
    PickedMedia? arrived,
  }) async {
    final navigator = Navigator.of(context);
    final repository = scope.repository;
    final at = ConversationPage.startOf(repository, chatId, seq: seq);
    // What the phone has is in the page when it sets out. It is a moment, and
    // no longer: a page that waits for a slow disk would seem not to have been
    // pressed.
    if (!repository.isWarm(chatId, at: at)) {
      if (!_reading.add(chatId)) return;
      await repository
          .warm(chatId, at: at)
          .timeout(SakinaMotion.quick, onTimeout: () {});
      _reading.remove(chatId);
      if (!navigator.mounted) return;
    }
    final page = _ChatRoute(
      chatId,
      (_) => ConversationPage(
        scope: scope,
        chatId: chatId,
        seq: seq,
        searching: searching,
        arrived: arrived,
      ),
    );

    // The new page comes over whatever is there, and what lay between it and
    // the list is gone when it is in place: one movement. The shell, which is
    // under it by then, shows the chats without moving its strip.
    if (fresh) {
      final closed = navigator.pushAndRemoveUntil<void>(page, (route) => route.isFirst);
      scope.tab.value = sakinaSections.first.id;
      return closed;
    }

    // A chat is open once. Whoever writes to somebody from their page goes back
    // to the chat that page was opened from.
    final open = _ChatRoute.of(navigator, chatId);
    if (open == null) return navigator.push<void>(page);
    if (seq == null && !searching && arrived == null) {
      navigator.popUntil((route) => route == open);
      return;
    }
    var passed = false;
    return navigator.pushAndRemoveUntil<void>(page, (route) {
      if (passed) return true;
      passed = route == open;
      return false;
    });
  }

  @override
  Future<void> person(
    BuildContext context,
    SectionScope scope,
    String personId, {
    String? roomId,
  }) =>
      _open(
        context,
        (_) => PersonPage(scope: scope, personId: personId, roomId: roomId),
      );

  @override
  Future<void> room(BuildContext context, SectionScope scope, String chatId) =>
      _open(context, (_) => RoomPage(scope: scope, chatId: chatId));

  @override
  Future<void> channel(
    BuildContext context,
    SectionScope scope,
    ChannelCard card,
  ) =>
      _open(context, (_) => ChannelPage(scope: scope, card: card));

  @override
  Future<void> newChat(
    BuildContext context,
    SectionScope scope, {
    bool find = false,
    String words = '',
  }) =>
      _open(context, (_) => NewChatPage(scope: scope, find: find, words: words));

  @override
  Future<void> invite(BuildContext context, SectionScope scope) =>
      _open(context, (_) => InvitePage(scope: scope));

  @override
  Future<void> scan(BuildContext context, SectionScope scope) =>
      _open(context, (_) => ScanPage(scope: scope));

  @override
  ValueListenable<bool> get scans => ScanPage.scans;

  @override
  Future<void> myCode(BuildContext context, SectionScope scope) =>
      _open(context, (_) => MyCodePage(scope: scope));

  @override
  Future<void> devices(BuildContext context, SectionScope scope) =>
      _open(context, (_) => DevicesPage(scope: scope));

  @override
  Future<void> search(
    BuildContext context,
    SectionScope scope, {
    String? chatId,
  }) =>
      _open(context, (_) => SearchPage(scope: scope, chatId: chatId));

  static Future<void> _open(BuildContext context, WidgetBuilder page) =>
      Navigator.of(context).push<void>(SakinaPageRoute<void>(builder: page));
}

/// The page of a chat, which knows its own: a [Navigator] does not say what is
/// open in it.
class _ChatRoute extends SakinaPageRoute<void> {
  _ChatRoute(this.chatId, WidgetBuilder builder) : super(builder: builder);

  final String chatId;

  static final _all = <_ChatRoute>{};

  static _ChatRoute? of(NavigatorState navigator, String chatId) {
    for (final route in _all) {
      if (route.chatId == chatId &&
          route.isActive &&
          identical(route.navigator, navigator)) {
        return route;
      }
    }
    return null;
  }

  @override
  void install() {
    super.install();
    _all.add(this);
  }

  @override
  void dispose() {
    _all.remove(this);
    super.dispose();
  }
}
