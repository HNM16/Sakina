import 'package:flutter/material.dart';

import '../layout.dart';
import '../theme.dart';

/// The shape a screen takes when it has nothing to show.
///
/// Shared rather than per-section on purpose: "nothing here" is a state every
/// section reaches, and three different answers to it is how an app starts
/// feeling assembled from parts.
///
/// An empty state names what will be here and, where there is one, offers the
/// action that fills it. A shrug is not an empty state — see docs/UX.md on the
/// chat list's version, which is the same rule.
///
/// It begins where the first row of a list would, on the same line as the
/// title of the page. The words are enough: the design has no picture here.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  /// For the sections that are closed and were drawn with one.
  final IconData? icon;
  final String title;
  final String body;

  /// The way out, when there is one. A button that does nothing would be worse
  /// than its absence.
  final Widget? action;

  /// How wide the words run at most.
  static const double _wordsWidth = 300;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final icon = this.icon;
    final gutter = SakinaLayout.of(context).gutter;
    // What the header and the foot of a page cover of it, when it is all there
    // is on the page.
    final covered = MediaQuery.paddingOf(context);

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: SakinaLayout.readableColumnWidth + gutter * 2,
        ),
        // Scrolls when large text on a low screen does not fit.
        child: SingleChildScrollView(
          primary: false,
          padding: EdgeInsets.fromLTRB(
            gutter,
            SakinaSpace.x40 + covered.top,
            gutter,
            SakinaSpace.x24 + covered.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (icon != null) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(icon, size: 48, color: palette.ink2),
                ),
                const SizedBox(height: SakinaSpace.x16),
              ],
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: SakinaType.title.copyWith(color: palette.ink),
                ),
              ),
              const SizedBox(height: SakinaSpace.x8),
              Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _wordsWidth),
                  child: Text(
                    body,
                    style: SakinaType.body.copyWith(color: palette.ink2),
                  ),
                ),
              ),
              if (action != null) ...[
                const SizedBox(height: SakinaSpace.x24),
                // As wide as its words, under them.
                Align(alignment: Alignment.centerLeft, child: action),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
