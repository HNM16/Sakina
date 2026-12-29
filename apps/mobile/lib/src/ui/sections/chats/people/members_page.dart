// Everybody of a room, with a search among them.
import 'package:flutter/material.dart';

import '../../../../account_models.dart';
import '../../../../l10n.dart';
import '../../../../theme.dart';
import '../../../field.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../skeletons.dart';
import '../../section.dart';
import 'people_parts.dart';

class MembersPage extends StatefulWidget {
  const MembersPage({super.key, required this.scope, required this.chatId});

  final SectionScope scope;
  final String chatId;

  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage>
    with AsksForMembers<MembersPage> {
  final _find = TextEditingController();

  SectionScope get _scope => widget.scope;

  @override
  SectionScope get membersScope => widget.scope;
  @override
  String get membersRoom => widget.chatId;

  @override
  void dispose() {
    _find.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PeopleView(scope: _scope, builder: _page);

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    final chat = chatById(_scope, widget.chatId);
    final repository = _scope.repository;
    final room = repository.people.membersOf(widget.chatId);
    final everybody = room?.people ?? const <ChatMember>[];
    final problem = membersProblem;
    final typed = _find.text.trim();
    final found = [
      for (final member in everybody)
        if (typed.isEmpty ||
            matchesPerson(
              userName(l10n, _scope, member.user),
              member.user.username,
              typed,
            ))
          member,
    ];
    final title = chat?.kind == 'channel' ? 'people.n.subscribers' : 'people.n.members';

    return SakinaPage(
      title: SakinaTitle(
        chat == null ? '' : l10n.n(title, chat.memberCount),
        sub: chat?.title,
      ),
      banner: PeopleFind(
        notice: isOffline(repository) ? ConnectionBanner(repository: repository) : null,
        child: SakinaSearchField(
          controller: _find,
          hint: l10n.t('people.new.hint'),
          onChanged: (_) => setState(() {}),
        ),
      ),
      slivers: [
        SliverList.builder(
          itemCount: found.length,
          itemBuilder: (context, index) => MemberRow(
            key: ValueKey(found[index].user.id),
            scope: _scope,
            member: found[index],
            roomId: widget.chatId,
          ),
        ),
        if (membersComing && everybody.isEmpty)
          const SliverToBoxAdapter(child: PersonListSkeleton()),
        // Under those who are here, when they are not everybody.
        if (problem != null && !(room?.all ?? false))
          sliverOf([PeopleFailed(error: problem, onAgain: askForMembers)]),
        if (typed.isNotEmpty && found.isEmpty && everybody.isNotEmpty)
          sliverOf([
            PeopleNote(
              l10n.t('people.new.none_title', {'q': typed}),
              said: true,
              top: SakinaSpace.x16,
            ),
          ]),
      ],
    );
  }
}
