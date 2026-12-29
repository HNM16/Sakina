import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../alerts.dart';
import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../motion.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../moving.dart';
import '../../../sheet.dart';
import '../../section.dart';

/// Asks whether the phone may say when [name] answers, after the first message
/// has gone.
///
/// Once in the life of a sign-in, and only where alerts can work and nobody has
/// been asked. It waits a moment, so that the message is seen to have gone, and
/// stays silent if by then the next one is being written or something else is
/// open: then it is asked after a later message. The phone's own question comes
/// only after a yes here.
///
/// [free] says whether the page can be asked over at that moment: not while a
/// voice message is being recorded, for one.
Future<void> askAboutAlerts(
  BuildContext context,
  SectionScope scope, {
  required String name,
  bool Function()? free,
}) async {
  if (!_toAsk(scope)) return;
  await Future<void>.delayed(SakinaMotion.ask);
  if (!context.mounted || !_free(context) || !_toAsk(scope)) return;
  if (free != null && !free()) return;

  final navigator = Navigator.of(context, rootNavigator: true);
  // Marked before it is shown: however it is closed, it was asked.
  unawaited(scope.settings.markAskedAboutAlerts());
  final first = name.trim().split(RegExp(r'\s+')).first;
  final l10n = L10n.of(context);
  final allow = await showSakinaSheet<bool>(
    context,
    title: l10n.t('arrival.notifications.title', {'name': first}),
    // One question and two answers: "not now" is the way out.
    cross: false,
    builder: (context) => const _Question(),
    actions: [
      SakinaButton(
        label: l10n.t('arrival.notifications.allow'),
        kind: SakinaButtonKind.filled,
        onPressed: () => navigator.pop(true),
      ),
      SakinaButton(
        label: l10n.t('arrival.notifications.later'),
        onPressed: () => navigator.pop(false),
      ),
    ],
  );
  if (allow ?? false) await scope.alerts.ask();
}

bool _toAsk(SectionScope scope) =>
    !scope.settings.askedAboutAlerts &&
    scope.alerts.state == AlertsState.notAsked;

/// The page is in front with nothing over it, and nothing is half written on it.
bool _free(BuildContext context) {
  final route = RouteHere.of(context);
  if (route != null && !route.isCurrent) return false;
  var written = false;
  void look(Element element) {
    if (written) return;
    final widget = element.widget;
    if (widget is EditableText && widget.controller.text.trim().isNotEmpty) {
      written = true;
      return;
    }
    element.visitChildElements(look);
  }

  final page = route?.subtreeContext ?? context;
  page.visitChildElements(look);
  return !written;
}

class _Question extends StatelessWidget {
  const _Question();

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final gutter = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.fromLTRB(gutter, SakinaSpace.x4, gutter, SakinaSpace.x8),
      child: Text(
        l10n.t('arrival.notifications.body'),
        style: SakinaType.body.copyWith(color: palette.ink2),
      ),
    );
  }
}
