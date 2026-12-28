// The chats put aside.
import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../empty_state.dart';
import '../../../page.dart';
import '../../section.dart';
import 'chat_sliver.dart';

/// The same rows as the list: a swipe brings one back.
class ArchivePage extends StatelessWidget {
  const ArchivePage({super.key, required this.scope});

  final SectionScope scope;

  @override
  Widget build(BuildContext context) => StillUnderFinger(
        builder: (context, still) => BuildsWhenStill(
          listenable: scope.repository,
          builder: (context) => _page(context, still),
        ),
      );

  Widget _page(BuildContext context, StillOrder still) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final gutter = SakinaLayout.of(context).gutter;
    final repository = scope.repository;
    final chats = still.apply(chatOrder(
      repository.chats.where((chat) => chat.archived),
      repository.draftOf,
      pins: false,
    ));

    return SakinaPage(
      title: SakinaTitle(l10n.t('conversations.archive')),
      slivers: chats.isEmpty
          ? [
              SliverToBoxAdapter(
                child: EmptyState(
                  title: l10n.t('conversations.archive_empty_title'),
                  body: l10n.t('conversations.archive_empty_body'),
                  action: SakinaButton(
                    label: l10n.t('conversations.to_chats'),
                    wide: false,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ),
            ]
          : [
              const SliverPadding(
                padding: EdgeInsets.only(top: SakinaSpace.x24),
              ),
              ChatSliver(scope: scope, chats: chats, archived: true),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    SakinaSpace.x8,
                    gutter,
                    SakinaSpace.x8,
                  ),
                  child: Text(
                    l10n.t('conversations.archive_foot'),
                    style: SakinaType.sub.copyWith(color: palette.ink2),
                  ),
                ),
              ),
            ],
    );
  }
}
