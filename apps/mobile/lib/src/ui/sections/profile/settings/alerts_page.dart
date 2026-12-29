// Whether the phone may ring for a message.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../alerts.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../phone.dart';
import '../../../button.dart';
import '../../../empty_state.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../row.dart';
import '../../section.dart';
import 'parts.dart';

/// Alerts.
class AlertsPage extends StatefulWidget {
  const AlertsPage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<AlertsPage> createState() => _AlertsPageState();
}

class _AlertsPageState extends State<AlertsPage> {
  SakinaAlerts get alerts => widget.scope.alerts;

  bool _busy = false;

  /// Looked at when the page opens. Coming back from the phone's own settings,
  /// the app itself looks again, and this page hears it.
  @override
  void initState() {
    super.initState();
    unawaited(_look());
  }

  Future<void> _look() async {
    try {
      await alerts.refresh();
    } catch (err) {
      debugPrint('alerts could not be looked at (${err.runtimeType})');
    }
  }

  Future<void> _do(Future<Object?> Function() step) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await step();
    } on ApiException catch (err) {
      if (mounted) showSakinaSnack(context, L10n.of(context).problem(err));
    } catch (err) {
      debugPrint('alerts were not changed (${err.runtimeType})');
      if (mounted) showSakinaSnack(context, L10n.of(context).problem(err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: alerts,
        builder: (context, _) {
          final l10n = L10n.of(context);
          final title = SakinaTitle(l10n.t('you.notifications'));
          final state = alerts.state;
          return switch (state) {
            AlertsState.denied => SakinaPage.fixed(
                title: title,
                body: EmptyState(
                  title: l10n.t('you.notify.denied_title'),
                  body: l10n.t('you.notify.denied_body'),
                  action: SakinaButton(
                    kind: SakinaButtonKind.filled,
                    wide: false,
                    label: l10n.t('you.notify.settings'),
                    onPressed: Phone.openAlertSettings,
                  ),
                ),
              ),
            // A build that cannot ring says so, and offers nothing to press.
            AlertsState.off || AlertsState.unavailable => SakinaPage.fixed(
                title: title,
                body: EmptyState(
                  title: l10n.t('you.notify.off_title'),
                  body: l10n.t('you.notify.off_body'),
                  action: state == AlertsState.unavailable
                      ? null
                      : SakinaButton(
                          kind: SakinaButtonKind.filled,
                          wide: false,
                          busy: _busy,
                          label: l10n.t('you.notify.turn_on'),
                          onPressed: () => _do(alerts.turnOn),
                        ),
                ),
              ),
            AlertsState.on || AlertsState.notAsked => SakinaPage(
                title: title,
                slivers: [SliverList.list(children: _page(context, l10n, state))],
              ),
          };
        },
      );

  List<Widget> _page(BuildContext context, L10n l10n, AlertsState state) {
    // How loud each kind is belongs to the phone once it has the kinds, so the
    // row leads to where they stand. An iPhone has no kinds.
    final kinds = [
      l10n.t('you.notify.personal'),
      l10n.t('you.notify.groups').toLowerCase(),
      l10n.t('you.notify.channels').toLowerCase(),
    ].join(', ');
    return [
      SakinaSwitchRow(
        title: l10n.t('you.notify.show'),
        value: state == AlertsState.on,
        onChanged: _busy
            ? null
            : (on) => _do(on
                ? (state == AlertsState.notAsked ? alerts.ask : alerts.turnOn)
                : alerts.turnOff),
      ),
      if (state == AlertsState.on)
        SakinaGroup(
          children: [
            SakinaRow(
              title: l10n.t('you.notify.settings'),
              sub: isApple(context) ? null : kinds,
              goesOn: true,
              onTap: Phone.openAlertSettings,
            ),
          ],
        ),
      const PageEnd(),
    ];
  }
}
