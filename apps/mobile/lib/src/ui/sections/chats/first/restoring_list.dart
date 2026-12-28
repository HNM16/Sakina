import 'package:flutter/material.dart';

import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../text_size.dart';
import '../../../../theme.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../skeletons.dart';
import '../../section.dart';

/// The list of chats while it comes from the server for the first time.
///
/// One answer brings all of them, so there is nothing to count on the way.
class RestoringList extends StatelessWidget {
  const RestoringList({super.key, required this.scope});

  final SectionScope scope;

  static const int _rows = 8;

  @override
  Widget build(BuildContext context) {
    final repository = scope.repository;
    return ListenableBuilder(
      listenable: repository,
      builder: (context, _) {
        final l10n = L10n.of(context);
        final palette = SakinaPalette.of(context);
        final side = SakinaLayout.of(context).gutter;
        final offline = repository.line != LineState.fine;
        return SakinaPage(
          title: const SakinaTitle(''),
          ground: SakinaGround.plain,
          banner: offline
              ? Semantics(
                  liveRegion: true,
                  child: SakinaBanner(
                    text: l10n.t('arrival.restoring.offline'),
                    icon: SakinaIcons.offline,
                  ),
                )
              : null,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                side,
                offline ? SakinaSpace.x24 : SakinaSpace.x8,
                side,
                SakinaSpace.x8,
              ),
              sliver: SliverList.list(
                children: [
                  Semantics(
                    header: true,
                    namesRoute: true,
                    child: Text(
                      l10n.t('arrival.restoring.title'),
                      textScaler: SakinaTextSize.capped(
                        context,
                        SakinaTextSize.largeTitleCap,
                      ),
                      style: SakinaType.large.copyWith(color: palette.ink),
                    ),
                  ),
                  const SizedBox(height: SakinaSpace.x8),
                  Text(
                    l10n.t('arrival.restoring.note'),
                    style: SakinaType.body.copyWith(color: palette.ink2),
                  ),
                ],
              ),
            ),
            const SliverToBoxAdapter(child: ChatListSkeleton(rows: _rows)),
          ],
        );
      },
    );
  }
}
