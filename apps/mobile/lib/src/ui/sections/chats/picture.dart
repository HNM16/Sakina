import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// A picture on the phone, unpacked no larger than it is looked at.
///
/// A photo of twelve megapixels is 48 MB once it is unpacked, whatever it
/// weighs as a file. In a bubble a few hundred points wide it needs one or two.
class SizedPicture extends FileImage {
  /// Fills [box], in pixels of the screen, and what is left over is cut off.
  const SizedPicture.covering(super.file, ui.Size this.box);

  /// Seen whole, and larger under two fingers: up to [longest] on its longer
  /// side, which is what this app sends.
  const SizedPicture.whole(super.file) : box = null;

  final ui.Size? box;

  static const longest = 2048;

  /// What a picture of [width] by [height] is unpacked to. Never larger than it
  /// is, and always in its own proportions.
  static ui.TargetImageSize target(int width, int height, ui.Size? box) {
    var share = math.min(1.0, longest / math.max(width, height));
    if (box != null) {
      share = math.min(share, math.max(box.width / width, box.height / height));
    }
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
          getTargetSize: (width, height) => target(width, height, box),
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is SizedPicture && other.file.path == file.path && other.box == box;

  @override
  int get hashCode => Object.hash(file.path, box);
}
