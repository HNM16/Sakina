import 'package:flutter/material.dart';

/// A title whose lines are about as long as each other, so that no short word
/// stands alone on the last one. It takes as many lines as it would anyway.
class BalancedText extends StatelessWidget {
  const BalancedText(this.text, {super.key, required this.style, this.textScaler});

  final String text;
  final TextStyle style;
  final TextScaler? textScaler;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final scaler = textScaler ?? MediaQuery.textScalerOf(context);
          final painter = TextPainter(
            text: TextSpan(
              text: text,
              style: DefaultTextStyle.of(context).style.merge(style),
            ),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          );
          int lines(double width) {
            painter.layout(maxWidth: width);
            return painter.computeLineMetrics().length;
          }

          var width = box.maxWidth;
          final wanted = lines(width);
          if (wanted > 1) {
            // The narrowest width that needs no line more. A word that does not
            // fit it would be cut, so never under the widest word.
            var least = painter.minIntrinsicWidth;
            while (width - least > 1) {
              final middle = (width + least) / 2;
              if (lines(middle) > wanted) {
                least = middle;
              } else {
                width = middle;
              }
            }
          }
          painter.dispose();
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: SizedBox(
              width: width.ceilToDouble(),
              child: Text(text, style: style, textScaler: scaler),
            ),
          );
        },
      );
}
