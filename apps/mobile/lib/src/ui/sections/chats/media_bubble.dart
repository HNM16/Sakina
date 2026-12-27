// MOTION: ЧАРХ — the mark turns while the full-screen viewer opens a video.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../api_exception.dart';
import '../../../l10n.dart';
import '../../../layout.dart';
import '../../../media_service.dart';
import '../../../models.dart';
import '../../../motion.dart';
import '../../../phone.dart';
import '../../../theme.dart';

import '../../motion_primitives.dart';
import 'picture.dart';

/// An attachment inside a message bubble.
///
/// Three states, and all three are real work rather than a spinner standing in
/// for the missing ones:
///
///  - **not downloaded** — the size and a download affordance. On metered data
///    the decision to spend 8MB belongs to the user, so a photo in a chat that
///    has scrolled past does not fetch itself.
///  - **downloading** — the word for it, with the bubble already at its final
///    size so the conversation does not jump when it lands.
///  - **failed** — the reason and a retry. A failed attachment that vanishes is
///    worse than one that says it failed.
class MediaAttachment extends StatefulWidget {
  const MediaAttachment({
    super.key,
    required this.message,
    required this.media,
    this.mine = false,
  });

  final Message message;
  final MediaService media;

  /// True inside my own bubble, which takes its own words' colours.
  final bool mine;

  @override
  State<MediaAttachment> createState() => _MediaAttachmentState();
}

enum _Stage { idle, loading, ready, failed }

class _MediaAttachmentState extends State<MediaAttachment> {
  _Stage _stage = _Stage.idle;
  File? _file;

  @override
  void initState() {
    super.initState();
    _look();
  }

  @override
  void didUpdateWidget(MediaAttachment old) {
    super.didUpdateWidget(old);
    // In storage now, and kept here under its key.
    if (old.message.mediaKey != widget.message.mediaKey) _look();
  }

  /// What is on the phone already shows itself at once.
  void _look() {
    final key = widget.message.mediaKey;
    final here = widget.message.here;
    final known = key != null
        ? widget.media.known(key)
        : here == null
            ? null
            : widget.media.waitingNow(here);
    if (known != null) {
      _file = known;
      _stage = _Stage.ready;
    } else {
      unawaited(_showIfOnDisk());
    }
  }

  /// Only what is already on disk shows itself without being asked.
  ///
  /// Anything that would cost bytes waits for a tap. This is the difference
  /// between opening a chat costing nothing and opening a chat costing a
  /// month's data on a family group full of photos.
  Future<void> _showIfOnDisk() async {
    final key = widget.message.mediaKey;
    final here = widget.message.here;
    if (key == null) {
      final file = here == null ? null : await widget.media.waiting(here);
      if (file == null || !mounted || widget.message.here != here) return;
      setState(() {
        _file = file;
        _stage = _Stage.ready;
      });
      return;
    }
    if (!await widget.media.isCached(key)) return;
    if (!mounted) return;
    await _load(quietly: true);
  }

  Future<void> _load({bool quietly = false}) async {
    final key = widget.message.mediaKey;
    if (key == null || _stage == _Stage.loading) return;

    if (!quietly) setState(() => _stage = _Stage.loading);

    try {
      final size = widget.message.mediaSize;
      final file = await widget.media.localFile(
        chatId: widget.message.chatId,
        key: key,
        size: size > 0 ? size : null,
      );
      if (!mounted) return;
      setState(() {
        _file = file;
        _stage = _Stage.ready;
      });
    } catch (err) {
      // The reader gets a sentence and a way to try again; the log gets the kind
      // of failure.
      debugPrint('an attachment was not downloaded '
          '(${err is ApiException ? err.code : err.runtimeType})');
      if (!mounted) return;
      setState(() => _stage = _Stage.failed);
    }
  }

  String _name(L10n l10n) => widget.message.mediaName ?? l10n.t('kit.file');

  /// Hands a downloaded document to whatever on the phone opens its kind.
  Future<void> _openDocument() async {
    final file = _file;
    // One that is still on its way out is not handed on.
    if (file == null || widget.message.mediaKey == null) return;
    final l10n = L10n.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = _name(l10n);
    final mime = widget.message.payload['mime'];

    var opened = false;
    try {
      opened = await Phone.openFile(
        path: file.path,
        mime: mime is String ? mime : MediaService.mimeFor(name),
      );
    } catch (err) {
      debugPrint('could not open an attachment (${err.runtimeType})');
    }
    if (opened) return;
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.t('app.file_cannot_open', {'name': name}))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final shape = SakinaShape.of(context);
    final kind = widget.message.mediaKind;

    final words = widget.mine ? palette.mineInk : palette.ink;
    final quiet = widget.mine ? palette.mineInk2 : palette.theirsInk2;
    final fill = widget.mine ? palette.mineIn : palette.theirsIn;

    // A fixed height while loading, matched to what the content will occupy,
    // so the message list does not reflow when the bytes arrive. A row of text
    // may grow past it when the text is large.
    final tileHeight = kind == 'file' ? 56.0 : (layout.isNarrow ? 160.0 : 200.0);

    Widget frame(Widget child, {VoidCallback? onTap, bool grows = false}) =>
        ClipRRect(
          borderRadius: BorderRadius.circular(shape.tail),
          child: Material(
            color: fill,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: tileHeight,
                  maxHeight: grows ? double.infinity : tileHeight,
                  minWidth: double.infinity,
                ),
                child: child,
              ),
            ),
          ),
        );

    switch (_stage) {
      case _Stage.loading:
        return frame(
          Center(
            heightFactor: 1,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                l10n.t('kit.loading'),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: words),
              ),
            ),
          ),
          grows: kind == 'file',
        );

      case _Stage.failed:
        final sentence = switch (kind) {
          'image' => 'conversations.photo_failed',
          'video' => 'conversations.video_failed',
          _ => 'app.file_failed',
        };
        return frame(
          Padding(
            padding: EdgeInsets.symmetric(
                horizontal: layout.gutter, vertical: layout.gap / 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(Icons.error_outline, size: 18, color: words),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.t(sentence),
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: words),
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: _load,
                  style: TextButton.styleFrom(
                    foregroundColor: words,
                    minimumSize: const Size(48, 48),
                  ),
                  child: Text(l10n.t('kit.retry')),
                ),
              ],
            ),
          ),
          onTap: _load,
          grows: true,
        );

      case _Stage.ready:
        final file = _file;
        if (file == null) return const SizedBox.shrink();

        if (kind == 'image') {
          return frame(
            LayoutBuilder(
              builder: (context, constraints) => Image(
                image: SizedPicture.covering(
                  file,
                  Size(constraints.maxWidth, tileHeight) *
                      MediaQuery.devicePixelRatioOf(context),
                ),
                fit: BoxFit.cover,
                width: constraints.maxWidth,
                height: tileHeight,
                errorBuilder: (context, error, stack) =>
                    Icon(Icons.broken_image_outlined, color: quiet),
              ),
            ),
            onTap: () => _openFullScreen(context, file, kind),
          );
        }
        if (kind == 'video') {
          return frame(
            ColoredBox(
              color: palette.viewer,
              child: Center(
                child: Icon(Icons.play_circle_outline,
                    size: 48, color: palette.onViewer),
              ),
            ),
            onTap: () => _openFullScreen(context, file, kind),
          );
        }
        return _fileRow(context, words, quiet, opened: true);

      case _Stage.idle:
        if (kind == 'file') {
          return _fileRow(context, words, quiet, opened: false);
        }
        // A photo or video that has not been fetched. The size is on the button
        // so the cost of tapping is visible before it is spent.
        return frame(
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  kind == 'video'
                      ? Icons.play_circle_outline
                      : Icons.image_outlined,
                  size: 30,
                  color: quiet,
                ),
                const SizedBox(height: 6),
                Text(
                  _size(l10n),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: quiet,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          ),
          onTap: _load,
        );
    }
  }

  String _size(L10n l10n) {
    final size = widget.message.mediaSize;
    return size > 0 ? l10n.size(size) : '';
  }

  Widget _fileRow(
    BuildContext context,
    Color words,
    Color quiet, {
    required bool opened,
  }) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: opened ? _openDocument : _load,
        borderRadius: BorderRadius.circular(SakinaShape.of(context).tail),
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(minHeight: SakinaLayout.tapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  opened
                      ? Icons.check_circle_outline
                      : Icons.insert_drive_file_outlined,
                  size: 24,
                  color: quiet,
                ),
                SizedBox(width: layout.gap / 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Read out once, with the rest of the message.
                      ExcludeSemantics(
                        child: Text(
                          _name(l10n),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: words),
                        ),
                      ),
                      Text(
                        _size(l10n),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: quiet,
                              fontFeatures: const [
                                FontFeature.tabularFigures()
                              ],
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openFullScreen(BuildContext context, File file, String kind) {
    Navigator.of(context).push(
      SakinaPageRoute<void>(
        // A cross and not an arrow; see SakinaPageRoute for how it moves.
        fullscreenDialog: true,
        // Black in every theme, so whatever stands on it is the night's.
        builder: (context) => Theme(
          data: SakinaTheme.night(platform: Theme.of(context).platform),
          child: _MediaViewer(file: file, isVideo: kind == 'video'),
        ),
      ),
    );
  }
}

/// Full-screen photo or video.
///
/// Deliberately plain: a black ground, the content, and a close button. This is
/// the one screen where the brand's "quiet chrome so the content can be loud"
/// rule is not a metaphor.
class _MediaViewer extends StatefulWidget {
  const _MediaViewer({required this.file, required this.isVideo});

  final File file;
  final bool isVideo;

  @override
  State<_MediaViewer> createState() => _MediaViewerState();
}

class _MediaViewerState extends State<_MediaViewer> {
  VideoPlayerController? _controller;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.isVideo) {
      final controller = VideoPlayerController.file(widget.file);
      _controller = controller;
      controller.initialize().then((_) {
        if (!mounted) return;
        setState(() {});
        controller.play();
      }).catchError((Object err) {
        debugPrint('could not play a video (${err.runtimeType})');
        if (mounted) setState(() => _failed = true);
      });
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Widget _video(BuildContext context, VideoPlayerController? controller) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final words = SakinaType.body.copyWith(color: palette.onViewer);
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(l10n.t('conversations.video_failed'),
            textAlign: TextAlign.center, style: words),
      );
    }
    if (controller == null || !controller.value.isInitialized) {
      return SakinaMotion.reduced(context)
          ? Text(l10n.t('kit.loading'), style: words)
          : Semantics(
              label: l10n.t('kit.loading'), child: const TurningMark());
    }
    return AspectRatio(
      aspectRatio: controller.value.aspectRatio,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          VideoPlayer(controller),
          VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            colors: VideoProgressColors(
              playedColor: palette.accent,
              bufferedColor: palette.mountain,
              backgroundColor: palette.pressed,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    final palette = SakinaPalette.of(context);

    return Scaffold(
      backgroundColor: palette.viewer,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.onViewer,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          color: palette.onViewer,
          tooltip: L10n.of(context).t('kit.close'),
          onPressed: () => Navigator.maybePop(context),
        ),
      ),
      extendBodyBehindAppBar: true,
      body: Center(
        child: widget.isVideo
            ? _video(context, controller)
            : InteractiveViewer(
                maxScale: 5,
                child: Image(
                  image: SizedPicture.whole(widget.file),
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stack) => Icon(
                    Icons.broken_image_outlined,
                    size: 48,
                    color: palette.onViewer,
                  ),
                ),
              ),
      ),
      floatingActionButton: widget.isVideo && controller != null && !_failed
          ? FloatingActionButton(
              onPressed: () => setState(() {
                controller.value.isPlaying
                    ? controller.pause()
                    : controller.play();
              }),
              child: Icon(
                  controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
            )
          : null,
    );
  }
}
