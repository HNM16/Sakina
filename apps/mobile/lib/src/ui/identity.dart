import 'package:flutter/material.dart';

import '../layout.dart';
import '../theme.dart';
import 'button.dart';

/// Who or what a page is about: a large face, the name, and a line under it.
///
/// The words are never cut here: this is the one place where the whole name is.
class SakinaIdentity extends StatelessWidget {
  const SakinaIdentity({
    super.key,
    required this.face,
    required this.name,
    this.sub,
    this.onTap,
    this.children = const [],
  });

  /// 96 where it only stands, 72 where the picture is being chosen.
  final Widget face;
  final String name;
  final String? sub;

  /// The whole head opens something, the picture say.
  final VoidCallback? onTap;

  /// What stands under the two, over the whole width.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final head = Padding(
      padding: EdgeInsets.fromLTRB(
        SakinaLayout.of(context).gutter,
        SakinaSpace.x8,
        SakinaLayout.of(context).gutter,
        SakinaSpace.x16,
      ),
      child: Row(
        spacing: SakinaSpace.x16,
        children: [
          ExcludeSemantics(child: face),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(name,
                    style: SakinaType.title.copyWith(color: palette.ink)),
                if (sub != null)
                  Text(sub!,
                      style: SakinaType.sub.copyWith(color: palette.ink2)),
              ],
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onTap == null)
          MergeSemantics(child: head)
        else
          SakinaPress(
            onTap: onTap,
            tone: isApple(context) ? palette.raised : palette.pressed,
            child: head,
          ),
        ...children,
      ],
    );
  }
}
