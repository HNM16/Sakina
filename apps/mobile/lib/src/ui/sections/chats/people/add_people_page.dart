// Choosing who comes into a group or a channel, or who a new group begins
// with.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../field.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../../row.dart';
import '../../section.dart';
import 'make_group_page.dart';
import 'people_parts.dart';

/// What was chosen for a group that is not made yet. It lives as long as the
/// page of choosing, so that going there for one more keeps the rest.
class GroupDraft {
  final name = TextEditingController();
  PickedMedia? photo;
  final people = <String>{};

  void dispose() => name.dispose();
}

class AddPeoplePage extends StatefulWidget {
  const AddPeoplePage({
    super.key,
    required this.scope,
    this.chatId,
    this.refused = const [],
  });

  final SectionScope scope;

  /// The room they are added to. Null: a new group.
  final String? chatId;

  /// Who could not be added when the group was made, by id.
  final List<String> refused;

  @override
  State<AddPeoplePage> createState() => _AddPeoplePageState();
}

class _AddPeoplePageState extends State<AddPeoplePage> {
  final _find = TextEditingController();
  final _draft = GroupDraft();
  late List<String> _refused = widget.refused;
  bool _busy = false;
  Object? _error;

  SectionScope get _scope => widget.scope;
  String? get _room => widget.chatId;
  Set<String> get _chosen => _draft.people;

  @override
  void initState() {
    super.initState();
    final room = _room;
    // What this phone knows stands there; a list that does not come is no
    // reason to stop anybody.
    if (room != null) loadAllMembers(_scope, room).catchError((Object _) {});
  }

  @override
  void dispose() {
    _find.dispose();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final l10n = L10n.of(context);
    final navigator = Navigator.of(context);
    final room = _room!;
    final ids = _chosen.toList();
    final channel = chatById(_scope, room)?.kind == 'channel';
    setState(() {
      _busy = true;
      _error = null;
      _refused = const [];
    });
    try {
      final refused = await _scope.repository.people.addPeople(room, ids);
      if (!mounted) return;
      final added = [
        for (final id in ids)
          if (!refused.contains(id)) _nameOf(l10n, id),
      ];
      final said = added.isEmpty
          ? null
          : l10n.t(
              channel ? 'people.add.done_channel' : 'people.add.done',
              {'names': added.join(', ')},
            );
      if (refused.isEmpty) navigator.pop();
      if (said != null) showSakinaSnack(navigator.context, said);
      if (refused.isEmpty) return;
      setState(() {
        _busy = false;
        _refused = refused;
        _chosen.clear();
      });
    } on ApiException catch (err) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = err;
        });
      }
    }
  }

  String _nameOf(L10n l10n, String id) =>
      _scope.repository.nameOf(id) ?? l10n.t('someone');

  void _toggle(String id, bool on) => setState(() {
        if (on) {
          _chosen.add(id);
        } else {
          _chosen.remove(id);
        }
        // Choosing again takes the answer away.
        _refused = const [];
        _error = null;
      });

  void _next() => Navigator.of(context).push<void>(
        SakinaPageRoute(
          builder: (_) => MakeGroupPage(scope: _scope, draft: _draft),
        ),
      ).then((_) {
        // A cross on the next page took somebody out.
        if (mounted) setState(() {});
      });

  @override
  Widget build(BuildContext context) => PeopleView(scope: _scope, builder: _page);

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final people = repository.people;
    final palette = SakinaPalette.of(context);
    final offline = isOffline(repository);
    final room = _room;
    final chat = room == null ? null : chatById(_scope, room);

    final inside = <String, PublicUser>{
      if (chat != null)
        for (final member in chat.members) member.id: member,
      if (room != null)
        for (final member in people.membersOf(room)?.people ?? const <ChatMember>[])
          member.user.id: member.user,
    }..remove(repository.selfId);
    final known = [...people.recent, ...people.fromGroups];
    final typed = _find.text.trim();
    bool wanted(PublicUser person) =>
        typed.isEmpty ||
        matchesPerson(userName(l10n, _scope, person), person.username, typed);
    final choices = [
      for (final person in known)
        if (!inside.containsKey(person.id) && wanted(person)) person,
    ];
    final already = [
      for (final person in inside.values)
        if (wanted(person)) person,
    ];

    final names = _chosen.map((id) => _nameOf(l10n, id)).join(', ');
    final quiet = SakinaType.sub.copyWith(color: palette.ink2);

    // With a keyboard up on a small phone the list keeps what room there is.
    final crowded = MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom <
        500;

    return SakinaPage(
      title: SakinaTitle(l10n.t('people.add.title'), sub: chat?.title),
      banner: PeopleFind(
        notice: isOffline(repository) ? ConnectionBanner(repository: repository) : null,
        child: SakinaSearchField(
          controller: _find,
          hint: l10n.t('people.new.hint'),
          onChanged: (_) => setState(() {}),
        ),
      ),
      slivers: [
        sliverOf([
          for (final person in choices) _choice(context, person),
          if (room == null && known.isEmpty)
            PeopleNote(l10n.t('people.new.first'), style: quiet, top: SakinaSpace.x16),
          if (typed.isNotEmpty && choices.isEmpty && already.isEmpty)
            PeopleNote(
              l10n.t('people.new.none_title', {'q': typed}),
              said: true,
              top: SakinaSpace.x16,
            ),
          if (already.isNotEmpty)
            SakinaGroup(
              title: l10n.t('people.add.already'),
              children: [
                for (final person in already)
                  PersonRow(
                    scope: _scope,
                    user: person,
                    label: '${userName(l10n, _scope, person)}, ${l10n.t('people.add.already')}',
                  ),
              ],
            ),
        ]),
      ],
      foot: SakinaFoot(
        raised: true,
        children: [
          if (names.isNotEmpty && !crowded)
            Semantics(
              liveRegion: true,
              child: Text(
                names,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: quiet,
              ),
            ),
          if (chat != null && chat.isGroup && _refused.isEmpty && !crowded)
            Text(
              l10n.t(chat.newMembersSeeHistory
                  ? 'people.add.history'
                  : 'people.add.history_new'),
              style: quiet,
            ),
          if (_refused.isNotEmpty)
            // Each on a line of its own; with many the rest is under a finger.
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 132),
              child: SingleChildScrollView(
                primary: false,
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    [
                      for (final id in _refused)
                        l10n.t('app.add_refused', {'name': _nameOf(l10n, id)}),
                    ].join('\n'),
                    style: SakinaType.body.copyWith(color: palette.ink),
                  ),
                ),
              ),
            ),
          if (_error case final Object error)
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.problem(error),
                style: SakinaType.sub.copyWith(color: palette.lossInk),
              ),
            ),
          if (_refused.isNotEmpty && _chosen.isEmpty)
            SakinaButton(
              label: l10n.t('kit.close'),
              kind: SakinaButtonKind.filled,
              onPressed: () => Navigator.of(context).maybePop(),
            )
          else if (room != null)
            SakinaButton(
              label: l10n.t('people.add.do'),
              kind: SakinaButtonKind.filled,
              busy: _busy,
              onPressed: _chosen.isEmpty || offline ? null : _add,
            )
          else
            SakinaButton(
              label: l10n.t('people.add.next'),
              kind: SakinaButtonKind.filled,
              onPressed: _chosen.isEmpty ? null : _next,
            ),
        ],
      ),
    );
  }

  Widget _choice(BuildContext context, PublicUser person) {
    final l10n = L10n.of(context);
    final rooms = _scope.repository.people.sharedGroups(person.id);
    return SakinaCheckRow(
      names: true,
      face: userFace(_scope, l10n, person),
      title: userName(l10n, _scope, person),
      sub: rooms.isEmpty ? null : rooms.map((room) => room.title ?? '').join(', '),
      value: _chosen.contains(person.id),
      onChanged: (on) => _toggle(person.id, on),
    );
  }
}
