// A group or a channel one is in: what it is, what can be done with it, and
// who is there.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../icons.dart';
import '../../../identity.dart';
import '../../../moving.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../../row.dart';
import '../../section.dart';
import '../list/chat_menu.dart';
import 'add_people_page.dart';
import 'history_sheet.dart';
import 'leave_dialog.dart';
import 'media_section.dart';
import 'members_page.dart';
import 'people_parts.dart';
import 'photo_page.dart';
import 'report_sheet.dart';
import 'room_form_page.dart';

/// What somebody may do on the page of a room. A row is there only for those
/// the server lets use it.
class RoomRights {
  const RoomRights(this.chat);

  final ChatSummary chat;

  bool get _channel => chat.kind == 'channel';

  /// Its name, what it is about, its picture.
  bool get edits => chat.isAdmin;

  /// Every member brings people into a group, only those who run a channel.
  bool get adds => !_channel || chat.isAdmin;

  /// What new members of a group see is its owner's to decide.
  bool get opensHistory => !_channel && chat.role == 'owner';

  /// Nobody reports what is their own.
  bool get reports => chat.role != 'owner';

  /// The server lets no owner leave.
  bool get leaves => chat.role != 'owner';

  /// A reader of a channel is told who runs it and no more.
  bool get seesMembers => !_channel || chat.isAdmin;
}

class RoomPage extends StatefulWidget {
  const RoomPage({super.key, required this.scope, required this.chatId});

  final SectionScope scope;
  final String chatId;

  /// How many members stand on the page itself.
  static const shown = 8;

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> with AsksForMembers<RoomPage> {
  /// The room as it was last heard of, shown while the page goes.
  ChatSummary? _last;
  String? _role;
  bool _muting = false;

  /// What new members see is on its way to the server.
  bool _asking = false;
  bool _gone = false;

  SectionScope get _scope => widget.scope;
  String get _id => widget.chatId;

  @override
  SectionScope get membersScope => widget.scope;
  @override
  String get membersRoom => widget.chatId;

  @override
  void initState() {
    super.initState();
    _role = chatById(_scope, _id)?.role;
    _scope.repository.addListener(_heard);
  }

  @override
  void dispose() {
    _scope.repository.removeListener(_heard);
    super.dispose();
  }

  void _heard() {
    final chat = chatById(_scope, _id);
    if (chat == null) {
      // Left or removed: a page about nothing closes, also under another.
      if (_gone || !mounted) return;
      final route = RouteHere.of(context);
      if (route == null || !route.isActive) return;
      _gone = true;
      if (route.isCurrent) {
        unawaited(Navigator.of(context).maybePop());
      } else {
        Navigator.of(context).removeRoute(route);
      }
      return;
    }
    // Who is shown depends on who is looking.
    if (chat.role != _role) {
      _role = chat.role;
      unawaited(askForMembers());
    }
  }

  Future<void> _mute(bool muted) async {
    setState(() => _muting = true);
    try {
      await _scope.repository.changeSettings(_id, muted: muted);
    } on ApiException catch (err) {
      if (mounted) sayProblem(context, err);
    }
    if (mounted) setState(() => _muting = false);
  }

  Future<void> _history(ChatSummary chat) async {
    final now = chat.newMembersSeeHistory;
    final all = await askWhatNewMembersSee(context, now: now);
    if (all == null || all == now || !mounted) return;
    setState(() => _asking = true);
    try {
      await _scope.repository.people.changeRoom(_id, newMembersSeeHistory: all);
    } on ApiException catch (err) {
      if (mounted) sayProblem(context, err);
    }
    if (mounted) setState(() => _asking = false);
  }

  Future<void> _leave(ChatSummary chat) async {
    final navigator = Navigator.of(context);
    _gone = true;
    if (await askToLeave(context, _scope, chat)) {
      if (navigator.mounted) navigator.popUntil((route) => route.isFirst);
    } else {
      _gone = false;
    }
  }

  void _push(Widget page) =>
      Navigator.of(context).push<void>(SakinaPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => PeopleView(scope: _scope, builder: _page);

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    final chat = _last = chatById(_scope, _id) ?? _last;
    if (chat == null) return const SakinaPage(title: SakinaTitle(''), slivers: []);

    final repository = _scope.repository;
    final palette = SakinaPalette.of(context);
    final rights = RoomRights(chat);
    final channel = chat.kind == 'channel';
    final offline = isOffline(repository);
    final name = chat.title?.trim() ?? '';
    final size = '${l10n.t(channel ? 'people.kind.channel' : 'people.kind.group')}, '
        '${l10n.n(channel ? 'people.n.subscribers' : 'people.n.members', chat.memberCount)}';
    final about = chat.description?.trim() ?? '';
    final members = _members(context, chat, rights);

    return SakinaPage(
      title: SakinaTitle('', label: name),
      actions: [
        if (rights.edits && !offline)
          SakinaIconButton(
            icon: SakinaIcons.edit,
            label: l10n.t('people.room.edit'),
            onPressed: () =>
                _push(RoomFormPage.edit(scope: _scope, chatId: chat.id)),
          ),
        Builder(
          builder: (pressed) => SakinaIconButton(
            icon: isApple(pressed) ? SakinaIcons.moreApple : SakinaIcons.more,
            label: l10n.t('people.more'),
            onPressed: () => showChatMenu(pressed, _scope, chat),
          ),
        ),
      ],
      banner: offline ? ConnectionBanner(repository: repository) : null,
      slivers: [
        sliverOf([
          SakinaIdentity(
            face: SakinaFace.chat(scope: _scope, chat: chat, name: name, size: 96),
            name: name,
            sub: [
              if (chat.username case final String handle) '@$handle',
              size,
            ].join('\n'),
            onTap: chat.avatarKey == null
                ? null
                : () => openPhoto(context, _scope, name: name, photoKey: chat.avatarKey!),
          ),
          if (about.isNotEmpty)
            PeopleNote(about, style: SakinaType.body.copyWith(color: palette.ink)),
          if (rights.adds)
            PageButton(
              bottom: 0,
              label: l10n.t('people.room.add'),
              onPressed: offline
                  ? null
                  : () => _push(AddPeoplePage(scope: _scope, chatId: chat.id)),
            ),
          SakinaGroup(
            children: [
              SakinaSwitchRow(
                title: l10n.t('people.mute'),
                value: chat.muted,
                onChanged: offline || _muting ? null : _mute,
              ),
            ],
          ),
          if (!channel)
            SakinaGroup(
              children: [
                SakinaRow(
                  title: l10n.t('people.room.rule.history'),
                  value: l10n.t(chat.newMembersSeeHistory
                      ? 'people.room.history.all'
                      : 'people.room.history.new'),
                  goesOn: rights.opensHistory && !offline,
                  onTap: rights.opensHistory && !offline && !_asking
                      ? () => _history(chat)
                      : null,
                ),
              ],
            ),
          MediaSection(scope: _scope, chatId: chat.id),
          members,
          if (rights.reports || rights.leaves)
            SakinaGroup(
              children: [
                if (rights.reports)
                  SakinaRow(
                    title: l10n.t('people.report.do'),
                    enabled: !offline,
                    goesOn: !offline,
                    onTap: offline
                        ? null
                        : () => showReport(
                              context,
                              _scope,
                              target: ReportTarget.room(chat.id),
                              name: name,
                            ),
                  ),
                if (rights.leaves)
                  SakinaRow(
                    title: l10n.t(
                      channel ? 'people.room.unsubscribe' : 'people.room.leave',
                    ),
                    danger: true,
                    enabled: !offline,
                    onTap: offline ? null : () => _leave(chat),
                  ),
              ],
            ),
        ]),
      ],
    );
  }

  Widget _members(BuildContext context, ChatSummary chat, RoomRights rights) {
    final l10n = L10n.of(context);
    final room = _scope.repository.people.membersOf(chat.id);
    final channel = chat.kind == 'channel';
    var people = room?.people ?? const <ChatMember>[];
    if (!rights.seesMembers) {
      people = [for (final member in people) if (member.role != 'member') member];
    }
    final title = rights.seesMembers
        ? l10n.n(
            channel ? 'people.n.subscribers' : 'people.n.members',
            chat.memberCount,
          )
        : l10n.t('people.room.admins');
    if (people.isEmpty) {
      return switch (membersProblem) {
        final Object problem => SakinaGroup(
            title: title,
            children: [PeopleFailed(error: problem, onAgain: askForMembers, top: 0)],
          ),
        null => const SizedBox.shrink(),
      };
    }

    return SakinaGroup(
      title: title,
      foot: rights.seesMembers ? null : l10n.t('people.room.privacy'),
      children: [
        for (final member in people.take(RoomPage.shown))
          MemberRow(scope: _scope, member: member, roomId: chat.id),
        if (people.length > RoomPage.shown || (rights.seesMembers && !room!.all))
          SakinaRow(
            title: l10n.t('people.room.everyone'),
            goesOn: true,
            onTap: () => _push(MembersPage(scope: _scope, chatId: chat.id)),
          ),
      ],
    );
  }
}
