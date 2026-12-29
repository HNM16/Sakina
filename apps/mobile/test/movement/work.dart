/// What the app does in each frame of something that moves: how much is built,
/// laid out and painted, and what is faded as one picture.
///
/// Counted on a computer. How long a frame takes on a phone is not measured
/// here.
library;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// One frame.
class Frame {
  Frame(this.at);

  /// When it was, in milliseconds from the first.
  final int at;

  /// The widgets that were built, and how often.
  final built = <String, int>{};

  /// What was laid out, by the name of its render object.
  final laidOut = <String, int>{};

  int painted = 0;

  /// The largest part of the screen that was faded as one picture, 0 to 1.
  double faded = 0;

  int get builds => built.values.fold(0, (sum, count) => sum + count);
  int get layouts => laidOut.values.fold(0, (sum, count) => sum + count);

  static String _most(Map<String, int> counts) =>
      ((counts.entries.toList()..sort((a, b) => b.value - a.value)).take(14))
          .map((entry) => '${entry.key} ${entry.value}')
          .join(', ');

  @override
  String toString() => '$at ms: $builds built (${_most(built)}), '
      '$layouts laid out (${_most(laidOut)}), $painted painted, '
      '${(faded * 100).round()}% of the screen faded';
}

/// Lets [count] frames of [step] go by and says what was done in each.
///
/// [settle] is how much time goes by for the disk in every frame: what is asked
/// of the store is answered as it is on a phone, between two frames.
Future<List<Frame>> watch(
  WidgetTester tester, {
  required int count,
  Duration step = const Duration(milliseconds: 8),
  Future<void> Function(int frame)? before,
}) async {
  final frames = <Frame>[];
  final print = debugPrint;
  late Frame now;
  debugOnRebuildDirtyWidget = (element, _) => now.built
      .update('${element.widget.runtimeType}', (n) => n + 1, ifAbsent: () => 1);
  debugOnProfilePaint = (_) => now.painted += 1;
  debugPrintLayouts = true;
  debugPrint = (line, {wrapWidth}) {
    final what = '$line'.replaceFirst(RegExp(r'^Laying out \([^)]*\) '), '');
    now.laidOut.update(what.split(RegExp(r'[# (]')).first, (n) => n + 1,
        ifAbsent: () => 1);
  };
  try {
    for (var i = 0; i < count; i++) {
      now = Frame(i * step.inMilliseconds);
      await before?.call(i);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await tester.pump(step);
      now.faded = _faded(tester);
      frames.add(now);
    }
  } finally {
    debugOnRebuildDirtyWidget = null;
    debugOnProfilePaint = null;
    debugPrintLayouts = false;
    debugPrint = print;
  }
  return frames;
}

/// The largest thing that is part seen and has something in it.
double _faded(WidgetTester tester) {
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  var most = 0.0;
  void look(RenderObject at) {
    // ignore: invalid_use_of_protected_member
    final layer = at.debugLayer;
    if (at is RenderBox &&
        layer is OpacityLayer &&
        layer.attached &&
        (layer.alpha ?? 255) > 0 &&
        (layer.alpha ?? 255) < 255 &&
        layer.firstChild != null) {
      final share = at.size.width * at.size.height / (screen.width * screen.height);
      if (share > most) most = share;
    }
    at.visitChildren(look);
  }

  tester.binding.renderViews.forEach(look);
  return most;
}

/// The frames that were not only moved.
String busy(List<Frame> frames, {int from = 0}) =>
    frames.skip(from).where((frame) => frame.builds > 0 || frame.layouts > 0).join('\n');
