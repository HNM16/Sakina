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
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;

  /// The way out, when there is one. Calls and Explore have none yet, and
  /// inventing a button that does nothing would be worse than its absence.
  final Widget? action;

  /// How wide the words run at most.
  static const double _wordsWidth = 300;

  @override
  Widget build(BuildContext context) {
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final text = Theme.of(context).textTheme;

    return Center(
      // Scrolls when large text on a low screen does not fit.
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: layout.gutter,
          vertical: SakinaSpace.x40,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: palette.ink2),
            const SizedBox(height: SakinaSpace.x16),
            Text(title, style: text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: SakinaSpace.x8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _wordsWidth),
              child: Text(
                body,
                style: text.bodySmall?.copyWith(color: palette.ink2),
                textAlign: TextAlign.center,
              ),
            ),
            if (action != null) ...[
              const SizedBox(height: SakinaSpace.x24),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
