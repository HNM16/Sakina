// What a photo, a video or a file says inside its message.
import 'package:flutter/material.dart';

import '../../../../models.dart';
import '../../../bubble.dart';
import '../../section.dart';
import 'file_row.dart';
import 'picture_block.dart';

/// A photo, a video or a file as it stands in a [SakinaBubble], and under it what
/// was written with it. Who sent it and what it answers belong to the message.
class MediaContent extends StatelessWidget {
  const MediaContent({
    super.key,
    required this.scope,
    required this.message,
    required this.mine,
    required this.stamp,
    this.caption,
    this.covered = false,
    this.chain = BubbleChain.only,
  });

  final SectionScope scope;
  final Message message;
  final bool mine;

  /// The time and the ticks, in the corner. Where there is a [caption] they are
  /// in it instead.
  final SakinaStamp stamp;

  /// What was written with it, and its time.
  final Widget? caption;

  /// Somebody one has never answered sent it: it waits behind a cover.
  final bool covered;
  final BubbleChain chain;

  /// Whether it is as wide as a picture, with a picture's edge.
  static bool isPicture(Message message) =>
      message.mediaKind == 'image' || message.mediaKind == 'video';

  /// The space over and under the words, inside the edge the message has.
  static const EdgeInsets _picture = EdgeInsets.fromLTRB(8, 4, 8, 3);
  static const EdgeInsets _file = EdgeInsets.fromLTRB(8, 4, 8, 3);

  @override
  Widget build(BuildContext context) {
    final caption = this.caption;
    final picture = isPicture(message);
    final time = caption == null ? stamp : null;
    final content = picture
        ? PictureBlock(
            scope: scope,
            message: message,
            mine: mine,
            covered: covered,
            chain: chain,
            stamp: time,
            // It keeps its tight corner only where nothing stands under it.
            last: caption == null,
          )
        : FileRow(scope: scope, message: message, mine: mine, stamp: time);
    if (caption == null) return content;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        content,
        Padding(padding: picture ? _picture : _file, child: caption),
      ],
    );
  }
}
