// The name of a file: on two lines at most, with what kind it is never cut off.
import 'package:flutter/material.dart';

class FileName extends StatelessWidget {
  const FileName(this.name, {super.key, required this.style, this.lines = 2});

  final String name;
  final TextStyle style;
  final int lines;

  /// '.pdf' of «ҳуҷҷат.pdf», and '' where there is none to speak of.
  static String endingOf(String name) {
    final dot = name.lastIndexOf('.');
    return dot <= 0 || name.length - dot > 9 ? '' : name.substring(dot);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Text(
          _shown(context, box.maxWidth),
          maxLines: lines,
          style: style,
          semanticsLabel: name,
        ),
      );

  /// [name] as it fits: whole where it can be, its ending on the second line
  /// where it would be split, and shortened before the ending where it is too
  /// long.
  String _shown(BuildContext context, double width) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: lines,
    );
    final full = DefaultTextStyle.of(context).style.merge(style);
    final ending = endingOf(name);

    bool fits(String text) {
      painter
        ..text = TextSpan(text: text, style: full)
        ..layout(maxWidth: width);
      if (painter.didExceedMaxLines) return false;
      if (ending.isEmpty) return true;
      final first = painter.getLineBoundary(TextPosition(offset: text.length - ending.length));
      return first.end >= text.length;
    }

    var shown = name;
    if (!fits(shown)) {
      final stem = name.substring(0, name.length - ending.length);
      if (fits('$stem\n$ending')) {
        shown = '$stem\n$ending';
      } else {
        final letters = stem.characters;
        var low = 0, high = letters.length;
        while (low < high) {
          final middle = (low + high + 1) ~/ 2;
          if (fits('${letters.take(middle)}…$ending')) {
            low = middle;
          } else {
            high = middle - 1;
          }
        }
        shown = '${letters.take(low)}…$ending';
      }
    }
    painter.dispose();
    return shown;
  }
}
