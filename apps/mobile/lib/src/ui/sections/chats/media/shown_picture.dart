// A picture of the phone, unpacked no larger than it is looked at.
//
// A photo of twelve megapixels is 48 MB once it is unpacked, whatever it weighs
// as a file. In a bubble a few hundred points wide it needs one or two.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

class ShownPicture extends FileImage {
  /// Fills [box], in pixels of the screen, and what is left over is cut off.
  const ShownPicture.covering(super.file, this.box) : cover = true;

  /// Seen whole, and never larger than [box] on either side.
  const ShownPicture.within(super.file, this.box) : cover = false;

  final ui.Size box;
  final bool cover;

  /// However long a picture is, this is where its longer side ends.
  static const longestSide = 4096;

  /// What is unpacked for the page that shows one photo alone: twice the screen
  /// on a side, which is what it can be enlarged to, and never over
  /// [longestSide].
  static ui.Size pageBox(ui.Size screenPixels) => ui.Size(
        math.min(screenPixels.width * 2, longestSide.toDouble()),
        math.min(screenPixels.height * 2, longestSide.toDouble()),
      );

  /// What a picture of [width] by [height] is unpacked to. Never larger than it
  /// is, and always in its own proportions.
  static ui.TargetImageSize target(int width, int height, ui.Size box, {required bool cover}) {
    final across = box.width / width, down = box.height / height;
    final share = [
      1.0,
      longestSide / math.max(width, height),
      cover ? math.max(across, down) : math.min(across, down),
    ].reduce(math.min);
    if (share == 1) return const ui.TargetImageSize();
    return ui.TargetImageSize(
      width: math.max(1, (width * share).round()),
      height: math.max(1, (height * share).round()),
    );
  }

  @override
  ImageStreamCompleter loadImage(FileImage key, ImageDecoderCallback decode) =>
      super.loadImage(
        key,
        (buffer, {getTargetSize}) => decode(
          buffer,
          getTargetSize: (width, height) => target(width, height, box, cover: cover),
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is ShownPicture &&
      other.file.path == file.path &&
      other.box == box &&
      other.cover == cover;

  @override
  int get hashCode => Object.hash(file.path, box, cover);
}
