import 'package:flutter/material.dart';

import '../text_size.dart';
import '../theme.dart';

/// What the foot of a page says while somebody waits: a few words and, under
/// them, a sentence. For a `SakinaFoot`.
///
/// In large letters on a small phone it takes no more than its share of the
/// screen, and is scrolled. A screen reader is told when the words change.
class FootWords extends StatelessWidget {
  const FootWords({super.key, required this.title, this.note});

  /// Finished words, not keys.
  final String title;
  final String? note;

  /// The part of the height of the screen the words may take.
  static const double _share = .35;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final note = this.note;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * _share,
      ),
      child: SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.only(top: SakinaSpace.x8),
        child: Semantics(
          container: true,
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: SakinaSpace.x8,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  textScaler: SakinaTextSize.capped(
                    context,
                    SakinaTextSize.largeTitleCap,
                  ),
                  style: SakinaType.title.copyWith(color: palette.ink),
                ),
              ),
              if (note != null)
                Text(
                  note,
                  style: SakinaType.body.copyWith(color: palette.ink2),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
