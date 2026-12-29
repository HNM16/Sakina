// Somebody: who they are, and what can be done about them.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../icons.dart';
import '../../../identity.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../row.dart';
import '../../../skeletons.dart';
import '../../section.dart';
import '../list/chat_menu.dart';
import 'media_section.dart';
import 'people_parts.dart';
import 'photo_page.dart';
import 'report_sheet.dart';

class PersonPage extends StatefulWidget {
  const PersonPage({
    super.key,
    required this.scope,
    required this.personId,
    this.roomId,
  });

  final SectionScope scope;

  /// Whose page it is.
  final String personId;

  /// The group or channel it was opened from.
  final String? roomId;

  @override
  State<PersonPage> createState() => _PersonPageState();
}

class _PersonPageState extends State<PersonPage> {
  bool _loading = true;
  Object? _error;
  bool _busy = false;
  bool _writing = false;

  SectionScope get _scope => widget.scope;
  String get _id => widget.personId;

  @override
  void initState() {
    super.initState();
    _load();
    final room = widget.roomId;
    if (room != null) {
      loadAllMembers(_scope, room).catchError((Object err) {
        debugPrint('the members did not come');
      });
    }
  }

  Future<void> _load() async {
    try {
      final card = await _scope.repository.people.load(_id);
      if (card == null) _error = const ApiException('not_found', 'no such person', status: 404);
    } on ApiException catch (err) {
      _error = err;
    }
    takeWhenStill(() => _loading = false);
  }

  /// One thing at a time is asked of the server.
  Future<void> _ask(Future<void> Function() act) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await act();
    } on ApiException catch (err) {
      if (mounted) sayProblem(context, err);
    }
    if (mounted) setState(() => _busy = false);
  }

  /// A notice with a way back, and a sentence if the way back does not work.
  void _said(String text, Future<void> Function() undo) {
    final navigator = Navigator.of(context);
    final l10n = L10n.of(context);
    showSakinaSnack(
      navigator.context,
      text,
      action: l10n.t('kit.undo'),
      onAction: () => undo().catchError((Object err) {
        if (navigator.mounted) showSakinaSnack(navigator.context, l10n.problem(err));
      }),
    );
  }

  Future<void> _block(String name) => _ask(() async {
        final people = _scope.repository.people;
        await people.block(_id);
        if (!mounted) return;
        _said(L10n.of(context).t('people.person.blocked_snack'), () => people.unblock(_id));
      });

  Future<void> _unblock() => _ask(() async {
        await _scope.repository.people.unblock(_id);
        if (mounted) {
          showSakinaSnack(context, L10n.of(context).t('people.person.unblocked_snack'));
        }
      });

  Future<void> _admin(String room, String name, bool make) => _ask(() async {
        final people = _scope.repository.people;
        await people.setAdmin(room, _id, make);
        if (!mounted) return;
        _said(
          L10n.of(context).t(
            make ? 'people.person.now_admin' : 'people.person.not_admin',
            {'name': name},
          ),
          () => people.setAdmin(room, _id, !make),
        );
      });

  Future<void> _remove(String room, String name) => _ask(() async {
        final people = _scope.repository.people;
        final navigator = Navigator.of(context);
        final l10n = L10n.of(context);
        await people.removePerson(room, _id);
        if (!mounted) return;
        // A page that closes itself closes first and speaks after.
        navigator.pop();
        showSakinaSnack(
          navigator.context,
          l10n.t('people.person.removed', {'name': name}),
          action: l10n.t('kit.undo'),
          onAction: () => people.addPeople(room, [_id]).then(
            (refused) {
              if (refused.isNotEmpty && navigator.mounted) {
                showSakinaSnack(navigator.context, l10n.t('app.add_refused', {'name': name}));
              }
            },
            onError: (Object err) {
              if (navigator.mounted) showSakinaSnack(navigator.context, l10n.problem(err));
            },
          ),
        );
      });

  Future<void> _write() async {
    if (_writing) return;
    _writing = true;
    await writeTo(context, _scope, _id);
    _writing = false;
  }

  Future<void> _copy(String handle) async {
    final copied = L10n.of(context).t('conversations.copied');
    await Clipboard.setData(ClipboardData(text: '@$handle'));
    if (mounted) showSakinaSnack(context, copied);
  }

  @override
  Widget build(BuildContext context) => PeopleView(scope: _scope, builder: _page);

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final people = repository.people;
    final offline = isOffline(repository);

    final card = people.cardOf(_id);
    final held = repository.person(_id);
    final user = held ??
        (card == null
            ? null
            : PublicUser(
                id: card.id,
                displayName: card.displayName,
                username: card.username,
                avatarKey: card.avatarKey,
              ));
    final banner = offline ? ConnectionBanner(repository: repository) : null;

    // Nothing is known of them yet, or nothing will be.
    if (user == null) {
      return SakinaPage(
        title: const SakinaTitle(''),
        banner: banner,
        slivers: [
          SliverToBoxAdapter(
            child: _loading
                ? const PersonListSkeleton(rows: 1)
                : PeopleNote(
                    l10n.problem(_error ?? const ApiException('not_found', '')),
                    said: true,
                    top: SakinaSpace.x16,
                  ),
          ),
        ],
      );
    }

    final name = userName(l10n, _scope, user);
    final handle = user.username ?? card?.username;
    final photoKey = user.avatarKey ?? card?.avatarKey;
    final chat = people.chatWithKnown(_id);
    final blocked = people.isBlocked(_id);
    final shared = people.sharedGroups(_id);
    final stranger = _id != repository.selfId &&
        shared.isEmpty &&
        (chat == null || chat.lastMessage == null || repository.isStranger(chat.id));

    return SakinaPage(
      title: SakinaTitle('', label: name),
      actions: [
        if (chat != null)
          Builder(
            builder: (pressed) => SakinaIconButton(
              icon: isApple(pressed) ? SakinaIcons.moreApple : SakinaIcons.more,
              label: l10n.t('people.more'),
              onPressed: () => showChatMenu(pressed, _scope, chat),
            ),
          ),
      ],
      banner: banner,
      slivers: [
        sliverOf([
          SakinaIdentity(
            face: SakinaFace(
              photos: _scope.photos,
              id: _id,
              name: name,
              photoKey: photoKey,
              size: 96,
            ),
            name: name,
            sub: handle == null ? null : '@$handle',
            onTap: photoKey == null
                ? null
                : () => openPhoto(context, _scope, name: name, photoKey: photoKey),
          ),
          ..._what(
            context,
            name: name,
            about: card?.about?.trim() ?? '',
            chat: chat,
            blocked: blocked,
            stranger: stranger,
          ),
          if (widget.roomId case final String room) _inRoom(context, room, name),
          if (chat != null && !blocked && !stranger)
            MediaSection(scope: _scope, chatId: chat.id),
          if (!blocked && shared.isNotEmpty)
            SakinaGroup(
              title: l10n.t('people.person.shared'),
              children: [
                for (final group in shared)
                  SakinaRow(
                    face: SakinaFace.chat(
                      scope: _scope,
                      chat: group,
                      name: group.title ?? '',
                      size: peopleFace,
                    ),
                    title: group.title ?? '',
                    sub: l10n.n('people.n.members', group.memberCount),
                    onTap: () => _scope.pages.chat(context, _scope, group.id),
                  ),
              ],
            ),
          if (!blocked && (chat != null || handle != null))
            SakinaGroup(
              children: [
                if (chat != null && !stranger)
                  SakinaRow(
                    title: l10n.t('conversations.search_here'),
                    goesOn: true,
                    onTap: () => _scope.pages
                        .chat(context, _scope, chat.id, searching: true),
                  ),
                if (chat != null)
                  SakinaSwitchRow(
                    title: l10n.t('people.mute'),
                    value: chat.muted,
                    onChanged: offline || _busy
                        ? null
                        : (muted) => _ask(
                              () => repository.changeSettings(chat.id, muted: muted),
                            ),
                  ),
                if (handle != null)
                  SakinaRow(
                    title: l10n.t('conversations.copy'),
                    sub: '@$handle',
                    onTap: () => _copy(handle),
                  ),
              ],
            ),
          if (_id != repository.selfId)
            // What cuts them off stands together, last.
            SakinaGroup(
              children: [
                SakinaRow(
                  title: l10n.t('people.report.do'),
                  enabled: !offline,
                  goesOn: !offline,
                  onTap: offline
                      ? null
                      : () => showReport(
                            context,
                            _scope,
                            target: ReportTarget.person(_id),
                            name: name,
                          ),
                ),
                if (!blocked)
                  SakinaRow(
                    title: l10n.t('people.person.block'),
                    danger: true,
                    enabled: !offline,
                    onTap: offline ? null : () => _block(name),
                  ),
              ],
            ),
        ]),
      ],
    );
  }

  /// What is said of them and the one button.
  List<Widget> _what(
    BuildContext context, {
    required String name,
    required String about,
    required ChatSummary? chat,
    required bool blocked,
    required bool stranger,
  }) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final repository = _scope.repository;
    final offline = isOffline(repository);
    final body = SakinaType.body.copyWith(color: palette.ink);

    if (blocked) {
      return [
        PeopleNote(l10n.t('people.person.blocked_note'), style: body),
        PageButton(
          bottom: 0,
          label: l10n.t('people.person.unblock'),
          onPressed: offline || _busy ? null : _unblock,
        ),
      ];
    }

    // Somebody you know goes by the same first name.
    final first = name.split(' ').first;
    final namesake = !stranger
        ? null
        : [...repository.people.recent, ...repository.people.fromGroups]
            .where((known) => known.id != _id)
            .map((known) => userName(l10n, _scope, known))
            .where((known) => known.split(' ').first == first)
            .firstOrNull;

    return [
      if (stranger) ...[
        if (namesake != null)
          PeopleNote(
            l10n.t('people.person.not_same', {'name': namesake}),
            style: SakinaType.row.copyWith(color: palette.ink),
            bottom: SakinaSpace.x4,
          ),
        PeopleNote(l10n.t('people.person.no_shared')),
      ] else if (about.isNotEmpty)
        PeopleNote(about, style: body),
      if (_id != repository.selfId)
        PageButton(
          bottom: 0,
          label: l10n.t('people.person.write'),
          // What is written waits for the network, also to somebody new.
          onPressed: _write,
        ),
    ];
  }

  /// What can be done with them in the group this page was opened from.
  Widget _inRoom(BuildContext context, String roomId, String name) {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final room = chatById(_scope, roomId);
    final member = repository.people
        .membersOf(roomId)
        ?.people
        .where((one) => one.user.id == _id)
        .firstOrNull;
    if (room == null || !room.isGroup || !room.isAdmin || member == null) {
      return const SizedBox.shrink();
    }
    final owns = room.role == 'owner';
    final isAdmin = member.role == 'admin';
    // Only the owner changes who is an admin; an admin is removed only by the
    // owner, and the owner by nobody.
    final canRole = owns && member.role != 'owner';
    final canRemove = member.role != 'owner' && (owns || member.role == 'member');
    if (!canRole && !canRemove) return const SizedBox.shrink();
    final off = isOffline(repository) || _busy;

    return SakinaGroup(
      title: l10n.t('people.person.in_room', {'room': room.title ?? ''}),
      children: [
        if (canRole)
          SakinaRow(
            title: l10n.t(
              isAdmin ? 'people.person.drop_admin' : 'people.person.make_admin',
            ),
            enabled: !off,
            onTap: off ? null : () => _admin(roomId, name, !isAdmin),
          ),
        if (canRemove)
          SakinaRow(
            title: l10n.t('people.person.remove'),
            danger: true,
            enabled: !off,
            onTap: off ? null : () => _remove(roomId, name),
          ),
      ],
    );
  }
}
