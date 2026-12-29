// Telling the team what is wrong with a person, a group, a channel or a
// message. What comes of it is not drawn, so nothing here shows it.
import 'package:flutter/material.dart';

import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../notice.dart';
import '../../../row.dart';
import '../../../sheet.dart';
import '../../section.dart';
import '../chat_words.dart';
import 'people_parts.dart';

/// The reasons, in the order they are offered.
const _reasons = [
  (ReportReason.spam, 'people.report.spam'),
  (ReportReason.fraud, 'people.report.fraud'),
  (ReportReason.abuse, 'people.report.abuse'),
  (ReportReason.sexual, 'people.report.sexual'),
  (ReportReason.childHarm, 'people.report.child'),
  (ReportReason.other, 'people.report.other'),
];

/// What the sheet holds while it is open.
class _Draft extends ChangeNotifier {
  ReportReason? reason;
  bool busy = false;
  Object? error;

  void set({ReportReason? chosen, bool sending = false, Object? failed}) {
    reason = chosen ?? reason;
    busy = sending;
    error = failed;
    notifyListeners();
  }
}

/// Asks what is wrong with [target], which is called [name], and tells the team.
Future<void> showReport(
  BuildContext context,
  SectionScope scope, {
  required ReportTarget target,
  required String name,
}) async {
  final l10n = L10n.of(context);
  final navigator = Navigator.of(context);
  final draft = _Draft();
  final repository = scope.repository;
  final listen = Listenable.merge([draft, repository]);

  Future<void> send(BuildContext sheet) async {
    draft.set(sending: true);
    try {
      await repository.people.report(
        ReportDraft(reason: draft.reason!, target: target),
      );
    } on ApiException catch (err) {
      if (sheet.mounted) draft.set(failed: err);
      return;
    }
    if (sheet.mounted) Navigator.of(sheet).pop();
    if (navigator.mounted) {
      showSakinaSnack(navigator.context, l10n.t('people.report.sent'));
    }
  }

  await showSakinaSheet<void>(
    context,
    title: l10n.t('people.report.do'),
    builder: (sheet) => ListenableBuilder(
      listenable: listen,
      builder: (sheet, _) => _Body(
        scope: scope,
        target: target,
        name: name,
        draft: draft,
      ),
    ),
    actions: [
      ListenableBuilder(
        listenable: listen,
        builder: (sheet, _) => SakinaButton(
          label: l10n.t('kit.send'),
          kind: SakinaButtonKind.filled,
          busy: draft.busy,
          onPressed: draft.reason == null || isOffline(repository)
              ? null
              : () => send(sheet),
        ),
      ),
    ],
  );
}

class _Body extends StatelessWidget {
  const _Body({
    required this.scope,
    required this.target,
    required this.name,
    required this.draft,
  });

  final SectionScope scope;
  final ReportTarget target;
  final String name;
  final _Draft draft;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final side = SakinaLayout.of(context).gutter;
    final repository = scope.repository;
    Widget said(String text, Color colour) => Padding(
          padding: EdgeInsets.fromLTRB(side, SakinaSpace.x8, side, SakinaSpace.x8),
          child: Semantics(
            liveRegion: true,
            child: Text(text, style: SakinaType.sub.copyWith(color: colour)),
          ),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _who(context),
        if (isOffline(repository)) said(l10n.t('people.report.offline'), palette.ink2),
        if (draft.error case final Object error)
          said(l10n.problem(error), palette.lossInk),
        for (final (reason, word) in _reasons)
          SakinaRadioRow<ReportReason?>(
            title: l10n.t(word),
            value: reason,
            group: draft.reason,
            onChanged: draft.busy || isOffline(repository)
                ? null
                : (chosen) => draft.set(chosen: chosen),
          ),
      ],
    );
  }

  /// Whom or what it is about. A message is shown by its words.
  Widget _who(BuildContext context) {
    final l10n = L10n.of(context);
    final repository = scope.repository;
    final (String id, String? photoKey, bool room) = switch (target) {
      ReportedPerson(:final id) => (id, repository.person(id)?.avatarKey, false),
      ReportedRoom(:final id) => (id, chatById(scope, id)?.avatarKey, true),
      ReportedMessage(:final chatId) => (chatId, chatById(scope, chatId)?.avatarKey, false),
    };
    final Message? message = switch (target) {
      ReportedMessage(:final chatId, :final seq) => repository.messageAt(chatId, seq),
      _ => null,
    };
    return SakinaRow(
      face: SakinaFace(
        photos: scope.photos,
        id: id,
        name: name,
        photoKey: photoKey,
        size: peopleFace,
        room: room,
      ),
      title: name,
      strong: true,
      sub: message == null ? null : messageLine(l10n, message).text,
    );
  }
}
