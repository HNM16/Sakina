/// The bars of a voice: those of the sound being recorded, and those of a
/// voice message with the part that has been played.
///
/// Both are painted by themselves. While they move nothing around them is
/// built, laid out or painted again.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// Two wide, one every four.
const double _bar = 2;
const double _every = 4;

/// The height of the tallest, and of the box.
const double barsHigh = 20;

/// A bar for a loudness of 0 to 31: 3 to 20 high.
double barHeight(int loudness) =>
    3 + (loudness.clamp(0, 31) / 31 * 17).roundToDouble();

RRect _upright(double left, double high) => RRect.fromRectAndRadius(
      Rect.fromLTWH(left, (barsHigh - high) / 2, _bar, high),
      const Radius.circular(1),
    );

/// What is being recorded, the newest at the right. [levels] is read as it is
/// painted; [repaint] says when.
class StripPainter extends CustomPainter {
  StripPainter({
    required this.levels,
    required this.color,
    required Listenable super.repaint,
  });

  final List<int> levels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fit = math.max(0, (size.width + _every - _bar) ~/ _every);
    final count = math.min(fit, levels.length);
    final paint = Paint()..color = color;
    for (var k = 0; k < count; k++) {
      final high = barHeight(levels[levels.length - 1 - k]);
      canvas.drawRRect(_upright(size.width - _bar - k * _every, high), paint);
    }
  }

  @override
  bool shouldRepaint(StripPainter old) =>
      old.levels != levels || old.color != color;
}

/// As many bars as a voice message is drawn with.
const int waveBars = 40;

/// [loudness] as [count] bars, each the loudest of its part.
List<int> barsOf(List<int> loudness, [int count = waveBars]) {
  if (loudness.isEmpty || count <= 0) return const [];
  return [
    for (var i = 0; i < count; i++)
      loudness
          .sublist(
            i * loudness.length ~/ count,
            math.max(
              i * loudness.length ~/ count + 1,
              (i + 1) * loudness.length ~/ count,
            ),
          )
          .reduce(math.max),
  ];
}

/// A voice message: quiet bars, and over them the played part of the same ones.
/// Without bars a line of 4, filled as far as it was played.
class WavePainter extends CustomPainter {
  WavePainter({
    required this.loudness,
    required this.quiet,
    required this.played,
    required this.share,
    required Listenable super.repaint,
  });

  final List<int> loudness;
  final Color quiet;
  final Color played;

  /// How much of it has been played, 0 to 1, read as it is painted.
  final double Function() share;

  static const double _line = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final count = math.min(waveBars, (size.width + _every - _bar) ~/ _every);
    final bars = barsOf(loudness, count);
    final width = bars.isEmpty ? size.width : count * _every - _bar;

    void draw(Color color) {
      final paint = Paint()..color = color;
      if (bars.isEmpty) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(0, (size.height - _line) / 2, width, _line),
            const Radius.circular(_line / 2),
          ),
          paint,
        );
        return;
      }
      for (var k = 0; k < bars.length; k++) {
        canvas.drawRRect(_upright(k * _every, barHeight(bars[k])), paint);
      }
    }

    draw(quiet);
    final gone = share().clamp(0.0, 1.0) * width;
    if (gone <= 0) return;
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, gone, size.height));
    draw(played);
    canvas.restore();
  }

  @override
  bool shouldRepaint(WavePainter old) =>
      old.loudness != loudness || old.quiet != quiet || old.played != played;
}
