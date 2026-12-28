// Who may reach this person. The server knows of blocking and of nothing else
// yet, so the page has that row and no other.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../../row.dart';
import '../../section.dart';
import 'blocked_page.dart';
import 'parts.dart';

/// Privacy.
class PrivacyPage extends StatefulWidget {
  const PrivacyPage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<PrivacyPage> createState() => _PrivacyPageState();
}

class _PrivacyPageState extends State<PrivacyPage> {
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      await widget.scope.repository.people.loadBlocked();
    } on ApiException catch (err) {
      // What the phone had stays; the page of the list says why.
      debugPrint('the blocked people were not asked for (${err.code})');
    }
  }

  @override
  Widget build(BuildContext context) {
    final people = widget.scope.repository.people;
    return ListenableBuilder(
      listenable: people,
      builder: (context, _) {
        final l10n = L10n.of(context);
        final blocked = people.blocked;
        return SakinaPage(
          title: SakinaTitle(l10n.t('you.privacy')),
          slivers: [
            SliverList.list(
              children: [
                SakinaRow(
                  title: l10n.t('you.blocked'),
                  // Before it was ever asked for there is no number to give.
                  value: blocked == null
                      ? null
                      : blocked.isEmpty
                          ? l10n.t('you.none')
                          : '${blocked.length}',
                  goesOn: true,
                  onTap: () => Navigator.of(context).push<void>(
                    SakinaPageRoute(builder: (_) => BlockedPage(scope: widget.scope)),
                  ),
                ),
                const PageEnd(),
              ],
            ),
          ],
        );
      },
    );
  }
}
