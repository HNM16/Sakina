// MOTION: ТОБ — the light crosses the button once, when the server has taken
// the subscription.
// A channel one is not in. What it posted before is not given to anybody who is
// not in it, so there is no place for posts here.
import 'package:flutter/material.dart';

import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../motion_primitives.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../row.dart';
import '../../section.dart';
import 'people_parts.dart';
import 'report_sheet.dart';

class ChannelPage extends StatefulWidget {
  const ChannelPage({super.key, required this.scope, required this.card});

  final SectionScope scope;
  final ChannelCard card;

  @override
  State<ChannelPage> createState() => _ChannelPageState();
}

class _ChannelPageState extends State<ChannelPage> {
  late ChannelCard _card = widget.card;
  bool _joining = false;

  SectionScope get _scope => widget.scope;

  @override
  void initState() {
    super.initState();
    _ask();
  }

  /// What the channel says of itself now; the card serves meanwhile.
  Future<void> _ask() async {
    try {
      final found = await _scope.repository.people.find(widget.card.username);
      if (found case ChannelTarget(:final channel) when channel.id == _card.id && mounted) {
        takeWhenStill(() => _card = channel);
      }
    } on ApiException catch (err) {
      debugPrint('the channel was not asked for (${err.code})');
    }
  }

  Future<void> _join() async {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final navigator = Navigator.of(context);
    setState(() => _joining = true);
    try {
      final chat = await repository.people.joinChannel(_card.username);
      if (!navigator.mounted) return;
      showSakinaSnack(
        navigator.context,
        l10n.t('people.channel.joined_snack'),
        action: l10n.t('kit.undo'),
        onAction: () => repository.people.leave(chat.id).catchError(
          (Object err) {
            if (navigator.mounted) showSakinaSnack(navigator.context, l10n.problem(err));
          },

        ),
      );
    } on ApiException catch (err) {
      if (mounted) sayProblem(context, err);
    }
    if (mounted) setState(() => _joining = false);
  }

  @override
  Widget build(BuildContext context) => PeopleView(scope: _scope, builder: _page);

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final offline = isOffline(_scope.repository);
    final chat = chatById(_scope, _card.id);
    final joined = chat != null;
    final name = _card.title?.trim().isNotEmpty ?? false ? _card.title! : '@${_card.username}';
    final size = '${l10n.t('people.kind.channel')}, '
        '${l10n.n('people.n.subscribers', chat?.memberCount ?? _card.memberCount)}';
    final about = _card.description?.trim() ?? '';

    return SakinaPage(
      title: SakinaTitle(
        name,
        sub: size,
        face: SakinaFace(
          photos: _scope.photos,
          id: _card.id,
          name: name,
          photoKey: _card.avatarKey,
          size: 40,
          room: true,
        ),
      ),
      ground: SakinaGround.chat,
      banner: offline ? ConnectionBanner(repository: _scope.repository) : null,
      slivers: [
        sliverOf([
          const SizedBox(height: SakinaSpace.x16),
          if (about.isNotEmpty)
            PeopleNote(
              about,
              style: SakinaType.body.copyWith(color: palette.ink),
              bottom: SakinaSpace.x4,
            ),
          PeopleNote(
            '@${_card.username}',
            style: SakinaType.sub.copyWith(color: palette.ink2),
          ),
          if (chat?.role != 'owner')
            SakinaRow(
              title: l10n.t('people.report.do'),
              enabled: !offline,
              goesOn: !offline,
              onTap: offline
                  ? null
                  : () => showReport(
                        context,
                        _scope,
                        target: ReportTarget.room(_card.id),
                        name: name,
                      ),
            ),
        ]),
      ],
      foot: SakinaFoot(
        raised: true,
        children: [
          LightPass(
            passed: joined,
            borderRadius: SakinaShape.of(context).control,
            ground: LightGround.page,
            child: joined
                ? SakinaButton(
                    label: l10n.t('people.channel.open'),
                    onPressed: () =>
                        _scope.pages.chat(context, _scope, _card.id, fresh: true),
                  )
                : SakinaButton(
                    label: l10n.t('people.channel.join'),
                    kind: SakinaButtonKind.filled,
                    busy: _joining,
                    onPressed: offline ? null : _join,
                  ),
          ),
        ],
      ),
    );
  }
}
