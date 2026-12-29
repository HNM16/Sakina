// The people this person has blocked. The button that lets one of them write
// again is on that person's own page.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../people_book.dart';
import '../../../../still.dart';
import '../../../button.dart';
import '../../../empty_state.dart';
import '../../../face.dart';
import '../../../motion_primitives.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../row.dart';
import '../../section.dart';
import 'parts.dart';

/// Blocked people.
class BlockedPage extends StatefulWidget {
  const BlockedPage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<BlockedPage> createState() => _BlockedPageState();
}

class _BlockedPageState extends State<BlockedPage> {
  SectionScope get scope => widget.scope;
  PeopleBook get people => scope.repository.people;

  Object? _failed;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_failed != null) setState(() => _failed = null);
    try {
      await people.loadBlocked();
    } on ApiException catch (err) {
      takeWhenStill(() => _failed = err);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: people,
        builder: (context, _) {
          final l10n = L10n.of(context);
          final title = SakinaTitle(l10n.t('you.blocked'));
          final banner = ConnectionBanner(repository: scope.repository);
          final blocked = people.blocked;
          if (blocked == null) {
            final failed = _failed;
            return SakinaPage.fixed(
              title: title,
              banner: banner,
              body: failed == null
                  ? const Center(child: PouringMark())
                  : EmptyState(
                      title: l10n.t('you.blocked'),
                      body: l10n.problem(failed),
                      action: SakinaButton(
                        wide: false,
                        label: l10n.t('kit.retry'),
                        onPressed: _load,
                      ),
                    ),
            );
          }
          if (blocked.isEmpty) {
            return SakinaPage.fixed(
              title: title,
              banner: banner,
              body: EmptyState(
                title: l10n.t('you.blocked.empty_title'),
                body: l10n.t('you.blocked.empty_body'),
              ),
            );
          }
          return SakinaPage(
            title: title,
            banner: banner,
            slivers: [
              SliverList.builder(
                itemCount: blocked.length,
                itemBuilder: (context, i) => _row(context, blocked[i]),
              ),
              SliverList.list(
                children: [Note(l10n.t('you.blocked.foot')), const PageEnd()],
              ),
            ],
          );
        },
      );

  Widget _row(BuildContext context, PersonCard person) {
    final username = person.username;
    return SakinaRow(
      key: ValueKey(person.id),
      face: SakinaFace(
        photos: scope.photos,
        id: person.id,
        name: person.displayName,
        photoKey: person.avatarKey,
        size: 48,
      ),
      title: person.displayName,
      sub: username == null ? null : '@$username',
      onTap: () => scope.pages.person(context, scope, person.id),
    );
  }
}
