// What is said to somebody whose phone was signed out, or whose way in is
// closed.
import 'package:flutter/material.dart';

import '../../api_exception.dart';
import '../../l10n.dart';
import '../../theme.dart';
import '../../when.dart';
import 'step_page.dart';

/// What happened, that nothing is lost, and what to do if it was not you, in
/// that order.
class EndedPage extends StatelessWidget {
  const EndedPage({super.key, required this.ended, this.now});

  /// Why, as the server said it.
  final ApiException ended;

  /// The day it is, for a test.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final reason = ended.reason;
    return StepPage(
      back: false,
      button: StepButton(
        label: l10n.t('arrival.ended.again'),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      children: [
        StepTitle(l10n.t('arrival.ended.title')),
        const SizedBox(height: SakinaSpace.x8),
        StepText(_why(l10n, now ?? DateTime.now()), strong: true),
        const SizedBox(height: SakinaSpace.x12),
        StepText(l10n.t('arrival.ended.kept')),
        if (reason != 'expired' && reason != 'you') ...[
          const SizedBox(height: SakinaSpace.x12),
          StepText(l10n.t('arrival.ended.not_you')),
        ],
      ],
    );
  }

  String _why(L10n l10n, DateTime now) {
    switch (ended.reason) {
      case 'expired':
        return l10n.t('arrival.ended.idle');
      case 'you':
        return l10n.t('app.ended_you');
      case 'other_device':
        final device = _oneLine(ended.deviceName);
        final at = ended.at?.toLocal();
        if (device == null) return l10n.t('app.ended_by_other');
        if (at == null) return l10n.t('app.ended_by_device', {'device': device});
        final day = DateTime(at.year, at.month, at.day);
        final time = clock(l10n, at);
        if (day == DateTime(now.year, now.month, now.day)) {
          return l10n.t('arrival.ended.device.today', {'time': time, 'device': device});
        }
        if (day == DateTime(now.year, now.month, now.day - 1)) {
          return l10n.t('arrival.ended.device', {'time': time, 'device': device});
        }
        return l10n.t('arrival.ended.device.date', {
          'date': l10n.t('conversations.date_${at.month}', {'d': at.day}),
          'time': time,
          'device': device,
        });
      default:
        return l10n.t('arrival.ended.unknown');
    }
  }

  /// A phone's name as plain text on one line, at most 40 characters.
  static String? _oneLine(String? name) {
    if (name == null) return null;
    final line = name
        .replaceAll(RegExp(r'[\u0000-\u001f\u007f-\u009f\u2028\u2029]+'), ' ')
        .trim();
    if (line.isEmpty) return null;
    return String.fromCharCodes(line.runes.take(40));
  }
}

/// The way in is closed. Whom to write to is not there yet, and no address is
/// made up.
class BannedPage extends StatelessWidget {
  const BannedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return StepPage(
      children: [
        StepTitle(l10n.t('arrival.code.banned.title')),
        const SizedBox(height: SakinaSpace.x8),
        StepText(l10n.t('arrival.code.banned.body')),
      ],
    );
  }
}
