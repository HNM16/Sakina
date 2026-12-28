// What the settings pages of this folder share.
import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../theme.dart';

/// A mobile bundle is sold in these, and a phone's memory counted in them.
const megabyte = 1024 * 1024;

/// A choice of a limit: «200 МБ», «1 ГБ», and for none, [none].
String amountWords(L10n l10n, int? bytes, {required String none}) {
  if (bytes == null) return l10n.t(none);
  final mb = bytes ~/ megabyte;
  return mb >= 1024
      ? l10n.t('you.gb', {'n': mb ~/ 1024})
      : l10n.t('you.mb', {'n': mb});
}

/// The words with which a row begins, as a name at the head of it.
String capital(String word) =>
    word.isEmpty ? word : word[0].toUpperCase() + word.substring(1);

/// The sum at the head of a page and what is said under it.
class SumHead extends StatelessWidget {
  const SumHead({super.key, required this.sum, this.lines = const []});

  final Widget sum;
  final List<Widget> lines;

  @override
  Widget build(BuildContext context) {
    final side = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, SakinaSpace.x8, side, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SakinaSpace.x4,
        children: [sum, ...lines],
      ),
    );
  }
}

/// The large number, in figures of one width so that it does not shiver when
/// it changes.
TextStyle sumStyle(BuildContext context) => SakinaType.large.copyWith(
      color: SakinaPalette.of(context).ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// A question over a few rows that answer it.
class AskHead extends StatelessWidget {
  const AskHead(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final side = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, SakinaSpace.x24, side, SakinaSpace.x4),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: SakinaType.row.copyWith(color: SakinaPalette.of(context).ink),
        ),
      ),
    );
  }
}

/// A sentence that stands on the page by itself: small and quiet, or of the
/// size of a row.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.quiet = true, this.color, this.top = SakinaSpace.x8});

  final String text;
  final bool quiet;
  final Color? color;
  final double top;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final side = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, top, side, 0),
      // Read in its own place, see [SakinaGroup].
      child: Semantics(
        container: true,
        child: Text(
          text,
          style: (quiet ? SakinaType.sub : SakinaType.body)
              .copyWith(color: color ?? (quiet ? palette.ink2 : palette.ink)),
        ),
      ),
    );
  }
}

/// The room under the last row, so that it does not end at the edge.
class PageEnd extends StatelessWidget {
  const PageEnd({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(height: SakinaSpace.x24);
}

