// Inviting somebody who is not in Sakina yet: the code that lets them in.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../phone.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../skeletons.dart';
import '../../section.dart';
import 'people_parts.dart';

class InvitePage extends StatefulWidget {
  const InvitePage({super.key, required this.scope});

  final SectionScope scope;

  /// The code in fours, as it is read out to somebody.
  static List<String> groups(String code) => [
        for (var at = 0; at < code.length; at += 4)
          code.substring(at, at + 4 > code.length ? code.length : at + 4),
      ];

  @override
  State<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends State<InvitePage> {
  Object? _error;
  bool _asking = false;
  bool _wasOffline = false;

  SectionScope get _scope => widget.scope;

  @override
  void initState() {
    super.initState();
    _wasOffline = isOffline(_scope.repository);
    _scope.repository.addListener(_heard);
    _load();
  }

  @override
  void dispose() {
    _scope.repository.removeListener(_heard);
    super.dispose();
  }

  void _heard() {
    final offline = isOffline(_scope.repository);
    if (offline == _wasOffline) return;
    _wasOffline = offline;
    if (!offline) _load();
  }

  Future<void> _load() async {
    if (_asking) return;
    setState(() {
      _asking = true;
      _error = null;
    });
    try {
      await _scope.repository.account.loadInvite();
    } on Exception catch (err) {
      _error = err;
    }
    takeWhenStill(() => _asking = false);
  }

  Future<void> _copy(Invite invite) async {
    final copied = L10n.of(context).t('conversations.copied');
    await Clipboard.setData(ClipboardData(text: invite.code));
    if (mounted) showSakinaSnack(context, copied);
  }

  Future<void> _share(Invite invite) async {
    final text = L10n.of(context).t('app.invite_text', {'code': invite.code});
    try {
      await Phone.share(text);
    } on Exception catch (err) {
      if (mounted) sayProblem(context, err);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([_scope.repository, _scope.repository.account]),
        builder: _page,
      );

  Widget _page(BuildContext context, Widget? _) {
    final l10n = L10n.of(context);
    final invite = _scope.repository.account.invite;
    final offline = isOffline(_scope.repository);
    final can = invite != null && invite.remainingUses > 0;
    final error = _error;

    return SakinaPage(
      title: SakinaTitle(l10n.t('people.invite.title')),
      banner: offline ? ConnectionBanner(repository: _scope.repository) : null,
      slivers: [
        sliverOf([
          if (invite != null)
            _code(context, invite)
          else if (error == null || offline)
            const _Waiting(),
          // The server gives a used-up one when there is none left.
          if (invite != null && invite.remainingUses <= 0)
            PeopleNote(
              l10n.problem(
                const ApiException('forbidden', 'none left', details: {'invite': 'used'}),
              ),
              said: true,
            ),
          if (error != null && !offline)
            PeopleFailed(error: error, onAgain: _load),
        ]),
      ],
      foot: SakinaFoot(
        children: [
          SakinaButton(
            label: l10n.t('app.invite_copy'),
            onPressed: can ? () => _copy(invite) : null,
          ),
          SakinaButton(
            label: l10n.t('app.invite_send'),
            kind: SakinaButtonKind.filled,
            onPressed: can ? () => _share(invite) : null,
          ),
        ],
      ),
    );
  }

  Widget _code(BuildContext context, Invite invite) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final side = SakinaLayout.of(context).gutter;
    final quiet = SakinaType.body.copyWith(color: palette.ink2);
    return Padding(
      padding: EdgeInsets.fromLTRB(side, SakinaSpace.x24, side, SakinaSpace.x16),
      child: Column(
        spacing: SakinaSpace.x16,
        children: [
          Semantics(
            label: l10n.t('people.invite.code', {'code': invite.code}),
            excludeSemantics: true,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: SakinaSpace.x16,
              children: [
                for (final group in InvitePage.groups(invite.code))
                  Text(group, style: SakinaType.code.copyWith(color: palette.ink)),
              ],
            ),
          ),
          Text(
            l10n.t('people.invite.left', {'n': invite.remainingUses}),
            textAlign: TextAlign.center,
            style: SakinaType.sub.copyWith(color: palette.ink2),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Text(
              l10n.t('people.invite.app_note'),
              textAlign: TextAlign.center,
              style: quiet,
            ),
          ),
        ],
      ),
    );
  }
}

/// The place of the code while it is being asked for.
class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Semantics(
        label: L10n.of(context).t('kit.loading'),
        child: const Padding(
          padding: EdgeInsets.only(top: SakinaSpace.x24),
          child: SkeletonPulse(
            child: Column(
              spacing: SakinaSpace.x16,
              children: [
                Skeleton(width: 192, height: 32),
                Skeleton(width: 160, height: 12),
                Skeleton(width: 240, height: 12),
              ],
            ),
          ),
        ),
      );
}
