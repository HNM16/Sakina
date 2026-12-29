// What the app keeps on the phone, and a button that says how much it frees.
import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../settings.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../motion_primitives.dart';
import '../../../page.dart';
import '../../../row.dart';
import '../../../sheet.dart';
import '../../section.dart';
import 'parts.dart';

/// The sorts as the page lists them, each with its word, and whether it is
/// marked before anybody chose: a voice message is small and listened to again,
/// so it stays unless it is asked for.
const _sorts = [
  (LoadSort.photos, 'you.photos', true),
  (LoadSort.videos, 'kit.video', true),
  (LoadSort.files, 'you.files', true),
  (LoadSort.voice, 'you.voice', false),
];

/// The memory of the phone.
class StoragePage extends StatefulWidget {
  const StoragePage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  SectionScope get scope => widget.scope;

  /// How much of each sort is here, or null before it was weighed.
  Map<LoadSort, int>? _sizes;

  final _marked = {
    for (final (sort, _, marked) in _sorts)
      if (marked) sort,
  };

  /// The bytes that are being removed just now.
  int? _freeing;

  /// What was removed since the page was opened.
  int? _freed;

  @override
  void initState() {
    super.initState();
    scope.media.loading.addListener(_weigh);
    scope.settings.addListener(_weigh);
    _weigh();
  }

  @override
  void dispose() {
    scope.media.loading.removeListener(_weigh);
    scope.settings.removeListener(_weigh);
    super.dispose();
  }

  Future<void> _weigh() async {
    // While it frees, the numbers stay as the button named them.
    if (_freeing != null) return;
    final sizes = await scope.media.onPhone();
    takeWhenStill(() {
      if (_freeing == null) _sizes = sizes;
    });
  }

  Future<void> _free(Set<LoadSort> sorts, int size) async {
    setState(() => _freeing = size);
    int? freed;
    try {
      freed = await scope.media.freeUp(sorts);
    } finally {
      final sizes = await scope.media.onPhone();
      takeWhenStill(() {
        _sizes = sizes;
        _freeing = null;
        if (freed != null && freed > 0) _freed = freed;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: scope.settings,
        builder: (context, _) {
          final l10n = L10n.of(context);
          return SakinaPage(
            title: SakinaTitle(l10n.t('you.storage')),
            slivers: [SliverList.list(children: _page(context, l10n))],
          );
        },
      );

  List<Widget> _page(BuildContext context, L10n l10n) {
    final sizes = _sizes;
    if (sizes == null) return const [];
    final palette = SakinaPalette.of(context);
    final side = SakinaLayout.of(context).gutter;
    final total = sizes.values.fold(0, (sum, one) => sum + one);
    final chosen = {
      for (final sort in _marked)
        if (sizes[sort]! > 0) sort,
    };
    final sum = chosen.fold(0, (sum, sort) => sum + sizes[sort]!);
    final freeing = _freeing;
    final freed = _freed;
    final busy = freeing != null;
    final keep = scope.settings.keepAtMost;

    return [
      SumHead(
        sum: Align(
          alignment: AlignmentDirectional.centerStart,
          // Once, when it has become true.
          child: LightPass(
            passed: freed != null,
            ground: LightGround.page,
            borderRadius: SakinaSpace.x8,
            child: Text(sizeWords(l10n, total), style: sumStyle(context)),
          ),
        ),
        lines: [
          Semantics(
            liveRegion: true,
            child: Text(
              freed != null && !busy
                  ? l10n.t('you.storage.freed', {'size': sizeWords(l10n, freed)})
                  : l10n.t('you.storage.what'),
              style: SakinaType.body.copyWith(color: palette.ink),
            ),
          ),
        ],
      ),
      if (total > 0 || busy) ...[
        AskHead(l10n.t('you.storage.ask')),
        for (final (sort, word, _) in _sorts)
          // Of what is not here there is nothing to remove.
          if (sizes[sort]! > 0)
            SakinaCheckRow(
              title: l10n.t(word),
              amount: sizeWords(l10n, sizes[sort]!),
              value: chosen.contains(sort),
              onChanged: busy
                  ? null
                  : (on) =>
                      setState(() => on ? _marked.add(sort) : _marked.remove(sort)),
            ),
        Padding(
          padding: EdgeInsets.fromLTRB(side, SakinaSpace.x8, side, 0),
          child: SakinaButton(
            kind: SakinaButtonKind.filled,
            busy: busy,
            label: busy
                ? l10n.t('you.storage.freeing', {'size': sizeWords(l10n, freeing)})
                : sum == 0
                    ? l10n.t('you.storage.choose')
                    : l10n.t('you.storage.free', {'size': sizeWords(l10n, sum)}),
            onPressed: busy || sum == 0 ? null : () => _free(chosen, sum),
          ),
        ),
      ],
      // With nothing here and nothing just freed there is nothing to put at
      // rest.
      if (total > 0 || freed != null) Note(l10n.t('you.storage.foot')),
      SakinaGroup(
        foot: l10n.t('you.keep.foot'),
        children: [
          SakinaRow(
            title: l10n.t('you.keep'),
            value: amountWords(l10n, keep, none: 'you.no_limit'),
            goesOn: true,
            onTap: () => _chooseKeep(context),
          ),
        ],
      ),
      const PageEnd(),
    ];
  }

  Future<void> _chooseKeep(BuildContext context) {
    final l10n = L10n.of(context);
    final now = (scope.settings.keepAtMost ?? 0) ~/ megabyte;
    return showSakinaSheet<void>(
      context,
      title: l10n.t('you.keep'),
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final mb in const [500, 1024, 2048, 0])
            SakinaRadioRow<int>(
              title: amountWords(l10n, mb == 0 ? null : mb * megabyte, none: 'you.no_limit'),
              value: mb,
              group: now,
              onChanged: (chosen) {
                scope.settings.setKeepAtMost(chosen == 0 ? null : chosen * megabyte);
                Navigator.of(sheet).pop();
              },
            ),
        ],
      ),
    );
  }
}
