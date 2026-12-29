import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../dialog.dart';
import '../../../moving.dart';
import '../../../person.dart';
import '../../section.dart';

/// Asks before this phone is signed out, and says what that costs: what has to
/// be fetched again, or what was written and will be lost.
Future<void> askToSignOut(BuildContext context, SectionScope scope) async {
  var unsent = 0;
  var chats = const <ChatSummary>[];
  var onPhone = 0;
  try {
    unsent = await scope.repository.unsentCount();
    if (unsent > 0) chats = await scope.repository.chatsWithUnsent();
  } catch (err) {
    debugPrint('could not count the unsent messages (${err.runtimeType})');
  }
  try {
    final sums = await scope.media.onPhone();
    onPhone = sums.values.fold(0, (sum, bytes) => sum + bytes);
  } catch (err) {
    debugPrint('could not weigh the downloads (${err.runtimeType})');
  }
  if (!context.mounted) return;

  final open = await showSakinaDialog<ChatSummary>(
    context,
    builder: (_) => _SignOutDialog(
      scope: scope,
      unsent: unsent,
      chats: chats,
      onPhone: onPhone,
    ),
  );
  if (open != null && context.mounted) {
    unawaited(scope.pages.chat(context, scope, open.id, fresh: true));
  }
}

class _SignOutDialog extends StatefulWidget {
  const _SignOutDialog({
    required this.scope,
    required this.unsent,
    required this.chats,
    required this.onPhone,
  });

  final SectionScope scope;
  final int unsent;
  final List<ChatSummary> chats;
  final int onPhone;

  @override
  State<_SignOutDialog> createState() => _SignOutDialogState();
}

class _SignOutDialogState extends State<_SignOutDialog> {
  /// The phone is being signed out. It can take some seconds, and there is no
  /// going back.
  bool _leaving = false;

  Future<void> _signOut() async {
    if (_leaving) return;
    setState(() => _leaving = true);
    final navigator = Navigator.of(context);
    final route = RouteHere.of(context);
    try {
      await widget.scope.onSignOut();
    } catch (err) {
      debugPrint('signing out did not finish (${err.runtimeType})');
      if (mounted) setState(() => _leaving = false);
      return;
    }
    // Signing out closes what was open; a question still standing goes too.
    if (route != null && route.isCurrent) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final scope = widget.scope;
    final unsent = widget.unsent;
    final chats = widget.chats;
    final email = scope.selfEmail;
    final names = [
      for (final chat in chats)
        chatTitle(
          l10n,
          chat,
          selfId: scope.repository.selfId,
          nameOf: scope.repository.nameOf,
        ),
    ];

    return PopScope<ChatSummary>(
      canPop: !_leaving,
      child: SakinaDialog(
        title: unsent > 0
            ? l10n.t('you.out.unsent_title', {'n': unsent})
            : l10n.t('you.out.title'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: SakinaSpace.x8,
          children: [
            if (unsent > 0)
              Text(l10n.t('you.out.unsent_body', {'chat': names.join(', ')}))
            else ...[
              Text(widget.onPhone > 0
                  ? l10n.t(
                      'you.out.body', {'size': sizeWords(l10n, widget.onPhone)})
                  : l10n.t('you.out.body_none')),
              if (email != null)
                Text(l10n.t('you.out.back', {'email': email})),
            ],
          ],
        ),
        actions: [
          if (unsent > 0 && chats.isNotEmpty && !_leaving)
            SakinaButton(
              label: l10n.t('you.out.open'),
              onPressed: () => Navigator.of(context).pop(chats.first),
            ),
          SakinaButton(
            label: _leaving
                ? l10n.t('app.signing_out')
                : l10n.t(unsent > 0 ? 'you.out.anyway' : 'you.out.do'),
            kind: SakinaButtonKind.danger,
            busy: _leaving,
            onPressed: () => unawaited(_signOut()),
          ),
          if (!_leaving)
            SakinaButton(
              label: l10n.t('kit.cancel'),
              onPressed: () => Navigator.of(context).pop(),
            ),
        ],
      ),
    );
  }
}
