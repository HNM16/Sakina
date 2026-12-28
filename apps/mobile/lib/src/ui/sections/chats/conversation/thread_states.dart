import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../theme.dart';
import '../../../motion_primitives.dart';
import '../../../notice.dart';
import '../../../skeletons.dart';
import 'conversation_foot.dart';

/// Messages on their way: the shape of six, where the newest will stand.
class ThreadLoading extends StatelessWidget {
  const ThreadLoading({super.key});

  static const int bubbles = 6;

  @override
  Widget build(BuildContext context) => Padding(
        padding: MediaQuery.paddingOf(context) +
            const EdgeInsets.only(bottom: SakinaSpace.x8),
        child: const Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            width: SakinaLayout.readableColumnWidth,
            child: MessageListSkeleton(rows: bubbles),
          ),
        ),
      );
}

/// The messages of the chat are not on this phone and did not come. It stands
/// over what is here, the last message at most. One can write already.
class ThreadFailed extends StatelessWidget {
  const ThreadFailed({super.key, required this.onAgain});

  final VoidCallback onAgain;

  static const double _wordsWidth = 300;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    // In line with the messages, not with their column.
    final side = SakinaPageSides.of(context) + SakinaSpace.x8;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, SakinaSpace.x40, side, SakinaSpace.x24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.t('conversations.load_failed_title'),
              style: SakinaType.title.copyWith(color: palette.ink),
            ),
          ),
          const SizedBox(height: SakinaSpace.x8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _wordsWidth),
            child: Text(
              l10n.t('conversations.load_failed_body'),
              style: SakinaType.body.copyWith(color: palette.ink2),
            ),
          ),
          const SizedBox(height: SakinaSpace.x24),
          ChatButton(
            label: l10n.t('kit.retry'),
            onPressed: onAgain,
            wide: false,
          ),
        ],
      ),
    );
  }
}

/// Over the oldest message that is here while older ones are on their way, or
/// when they did not come.
class ThreadOlder extends StatelessWidget {
  const ThreadOlder({super.key, required this.failed, required this.onAgain});

  final bool failed;
  final VoidCallback onAgain;

  static const double _mark = 24;

  @override
  Widget build(BuildContext context) {
    if (!failed) {
      return const SizedBox(
        height: SakinaLayout.tapTarget,
        child: Center(child: TurningMark(size: _mark)),
      );
    }
    final l10n = L10n.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: SakinaPageSides.of(context),
        vertical: SakinaSpace.x8,
      ),
      child: Column(
        spacing: SakinaSpace.x8,
        children: [
          Text(
            l10n.t('conversations.load_failed_title'),
            textAlign: TextAlign.center,
            style: SakinaType.sub.copyWith(color: SakinaPalette.of(context).ink2),
          ),
          ChatButton(
            label: l10n.t('kit.retry'),
            onPressed: onAgain,
            wide: false,
          ),
        ],
      ),
    );
  }
}

/// A group or a channel its maker has just made, with nothing in it.
class ThreadMade extends StatelessWidget {
  const ThreadMade({super.key, required this.channel});

  final bool channel;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: SakinaSpace.x8),
        child: Text(
          L10n.of(context).t(
            channel ? 'conversations.channel_made' : 'conversations.group_made',
          ),
          textAlign: TextAlign.center,
          style: SakinaType.sub.copyWith(color: SakinaPalette.of(context).ink2),
        ),
      );
}
