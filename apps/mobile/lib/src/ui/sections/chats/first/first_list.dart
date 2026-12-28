import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../api_exception.dart';
import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../person.dart';
import '../../../row.dart';
import '../../section.dart';

/// The list of chats of somebody who has none yet: the ways to one other
/// person, and whoever invited them.
class FirstList extends StatefulWidget {
  const FirstList({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<FirstList> createState() => _FirstListState();
}

class _FirstListState extends State<FirstList> {
  SectionScope get _scope => widget.scope;

  late final _scans = widget.scope.pages.scans;

  bool _opening = false;

  Future<void> _write(PublicUser to) async {
    if (_opening) return;
    _opening = true;
    final l10n = L10n.of(context);
    try {
      final people = _scope.repository.people;
      final chat = people.chatWithKnown(to.id) ?? await people.chatWith(to.id);
      if (!mounted) return;
      unawaited(_scope.pages.chat(context, _scope, chat.id));
    } on ApiException catch (err) {
      if (mounted) showSakinaSnack(context, l10n.problem(err));
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = _scope.repository;
    final account = repository.account;
    return ListenableBuilder(
      listenable: Listenable.merge([repository, account]),
      builder: (context, _) {
        final l10n = L10n.of(context);
        final gutter = SakinaLayout.of(context).gutter;
        final offline = repository.line != LineState.fine;
        final inviter = account.invitedBy;
        final reached = inviter != null &&
            (!offline || repository.people.chatWithKnown(inviter.id) != null);
        return SakinaPage(
          large: true,
          title: SakinaTitle(l10n.t('kit.tab.chats')),
          banner: offline
              ? SakinaBanner(
                  text: l10n.t('arrival.first.offline'),
                  icon: SakinaIcons.offline,
                )
              : null,
          slivers: [
            SliverList.list(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    gutter,
                    offline ? SakinaSpace.x12 : SakinaSpace.x4,
                    gutter,
                    SakinaSpace.x8,
                  ),
                  child: _Find(
                    onTap: offline
                        ? null
                        : () => unawaited(
                            _scope.pages.newChat(context, _scope, find: true)),
                  ),
                ),
                if (inviter != null)
                  SakinaRow(
                    face: SakinaFace.person(scope: _scope, user: inviter),
                    title: personName(l10n, user: inviter),
                    sub: l10n.t('arrival.first.inviter'),
                    // As high and as loud as the chat it becomes. Nothing says
                    // when they invited this person, so no time stands there.
                    value: '',
                    enabled: reached,
                    onTap: () => unawaited(_write(inviter)),
                  ),
                ValueListenableBuilder(
                  valueListenable: _scans,
                  builder: (context, scans, _) => !scans
                      ? const SizedBox.shrink()
                      : _Way(
                          icon: SakinaIcons.scan,
                          title: l10n.t('people.new.scan'),
                          onTap: offline
                              ? null
                              : () => unawaited(_scope.pages.scan(context, _scope)),
                        ),
                ),
                _Way(
                  icon: SakinaIcons.newPerson,
                  title: l10n.t('people.new.invite'),
                  // Open without a connection too: the phone may have the
                  // invitation, and the page says what it waits for.
                  onTap: () => unawaited(_scope.pages.invite(context, _scope)),
                ),
                // With somebody already in the list, "start with..." would
                // start over.
                if (inviter == null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      gutter,
                      SakinaSpace.x16,
                      gutter,
                      SakinaSpace.x24,
                    ),
                    child: Text(
                      l10n.t('arrival.first.body'),
                      style: SakinaType.body
                          .copyWith(color: SakinaPalette.of(context).ink2),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// What looks like the field of the page it opens, where the search is. It is a
/// button, and says so to a screen reader.
class _Find extends StatelessWidget {
  const _Find({required this.onTap});

  /// Null: not now.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final shape = SakinaShape.of(context);
    final off = onTap == null;
    return SakinaPress(
      onTap: onTap,
      enabled: !off,
      ground: palette.field,
      tone: palette.pressed,
      corner: shape.control,
      held: shape.held,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: SakinaLayout.tapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: SakinaSpace.x8),
          child: Row(
            spacing: SakinaSpace.x8,
            children: [
              ExcludeSemantics(
                child: Icon(
                  SakinaIcons.search,
                  size: 24,
                  color: off ? palette.inkOff : palette.mountain,
                ),
              ),
              Expanded(
                child: Text(
                  L10n.of(context).t('arrival.first.find'),
                  style: SakinaType.body
                      .copyWith(color: off ? palette.inkOff : palette.ink2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A row that is a way somewhere. Its sign stands in the middle of where a face
/// would, so that its words are in one column with a name.
class _Way extends StatelessWidget {
  const _Way({required this.icon, required this.title, required this.onTap});

  final IconData icon;
  final String title;

  /// Null: not now.
  final VoidCallback? onTap;

  static const double _face = 52;
  static const double _least = 56;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final off = onTap == null;
    return SakinaPress(
      onTap: onTap,
      enabled: !off,
      tone: isApple(context) ? palette.raised : palette.pressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _least),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: SakinaLayout.of(context).gutter,
            vertical: SakinaSpace.x8,
          ),
          child: Row(
            children: [
              SizedBox(
                width: _face,
                child: ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: 24,
                    color: off ? palette.inkOff : palette.mountain,
                  ),
                ),
              ),
              const SizedBox(width: SakinaSpace.x12),
              Expanded(
                child: Text(
                  title,
                  style: SakinaType.body
                      .copyWith(color: off ? palette.inkOff : palette.ink),
                ),
              ),
              if (isApple(context) && !off) ...[
                const SizedBox(width: SakinaSpace.x12),
                Icon(SakinaIcons.onward, size: 20, color: palette.mountain),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
