// Making a group, and changing one.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../../row.dart';
import '../../section.dart';
import 'add_people_page.dart';
import 'people_parts.dart';
import 'room_form.dart';

/// The name of a new group and its picture; who was chosen for it stands under
/// them. They are [draft], which the page of choosing holds.
class MakeGroupPage extends StatefulWidget {
  const MakeGroupPage({super.key, required this.scope, required this.draft});

  final SectionScope scope;
  final GroupDraft draft;

  @override
  State<MakeGroupPage> createState() => _MakeGroupPageState();
}

class _MakeGroupPageState extends State<MakeGroupPage> {
  final _unanswered = UnansweredRoom();
  bool _busy = false;
  Object? _error;

  SectionScope get _scope => widget.scope;
  GroupDraft get _draft => widget.draft;

  void _face(BuildContext pressed) => unawaited(choosePhoto(
        pressed,
        _scope,
        page: context,
        has: _draft.photo != null,
        onChange: (change) => setState(() => _draft.photo = change.photo),
      ));

  Future<void> _create() async {
    final title = _draft.name.text.trim();
    final repository = _scope.repository;
    if (_busy || title.isEmpty || _draft.people.isEmpty || isOffline(repository)) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final l10n = L10n.of(context);
    final navigator = Navigator.of(context);
    try {
      var refused = const <String>[];
      var chat = await _unanswered.alreadyMade(repository, kind: 'group', title: title);
      if (chat == null) {
        final made = await _unanswered.send(
          repository,
          title,
          () => repository.people.createGroup(
            title: title,
            people: _draft.people.toList(),
            photo: _draft.photo,
          ),
        );
        chat = made.chat;
        refused = made.refused;
      } else if (_draft.photo case final photo?) {
        // The send that was not answered got no further than the group.
        await repository.people.setRoomPhoto(chat.id, photo).catchError((Object _) {});
      }
      if (!mounted) return;
      final id = chat.id;
      _scope.pages.chat(context, _scope, id, fresh: true).ignore();
      if (refused.isNotEmpty) {
        navigator
            .push<void>(
              SakinaPageRoute(
                builder: (_) => AddPeoplePage(scope: _scope, chatId: id, refused: refused),
              ),
            )
            .ignore();
      } else {
        Spoken.say(navigator.context, l10n.t('people.made.group'));
      }
    } on Exception catch (err) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = err;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PeopleView(scope: _scope, builder: _page);

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final palette = SakinaPalette.of(context);
    final offline = isOffline(repository);
    final me = repository.person(repository.selfId) ?? repository.account.me?.user;
    final mine = me?.displayName ?? _scope.selfName ?? '';
    final chosen = [
      for (final id in _draft.people)
        if (repository.person(id) case final PublicUser person) person,
    ];
    final named = _draft.name.text.trim().isNotEmpty;

    return SakinaPage(
      title: SakinaTitle(l10n.t('people.new.group')),
      banner: offline
          ? SakinaBanner(icon: SakinaIcons.offline, text: l10n.t('people.make.offline'))
          : null,
      slivers: [
        sliverOf([
          FormColumn(
            children: [
              NameRow(
                scope: _scope,
                name: _draft.name,
                hint: l10n.t('people.group.name_hint'),
                channel: false,
                photo: _draft.photo == null ? null : (photo: _draft.photo),
                onFace: _face,
                onChanged: (_) => setState(() => _error = null),
                onSubmitted: _create,
              ),
            ],
          ),
          SakinaGroup(
            title: l10n.t('people.group.who'),
            children: [
              SakinaRow(
                face: SakinaFace(
                  photos: _scope.photos,
                  id: repository.selfId,
                  name: mine,
                  photoKey: me?.avatarKey,
                  size: peopleFace,
                ),
                title: mine,
                sub: l10n.t('people.you'),
              ),
              for (final person in chosen)
                PersonRow(
                  scope: _scope,
                  user: person,
                  trailing: SakinaIconButton(
                    icon: SakinaIcons.close,
                    color: palette.mountain,
                    label: l10n.t(
                      'people.group.drop',
                      {'name': userName(l10n, _scope, person)},
                    ),
                    onPressed: () => setState(() => _draft.people.remove(person.id)),
                  ),
                ),
              LeadRow(
                icon: SakinaIcons.add,
                title: l10n.t(chosen.isEmpty ? 'people.room.add' : 'people.group.more'),
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ]),
      ],
      foot: SakinaFoot(
        children: [
          if (_error case final Object error)
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.problem(error),
                style: SakinaType.sub.copyWith(color: palette.lossInk),
              ),
            ),
          SakinaButton(
            label: l10n.t(named ? 'people.group.create' : 'people.make.name_first'),
            kind: SakinaButtonKind.filled,
            busy: _busy,
            onPressed: named && !offline && chosen.isNotEmpty ? _create : null,
          ),
        ],
      ),
    );
  }
}
