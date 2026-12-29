// A video in the viewer: it plays once it is all here, and stops when the app
// goes to the back.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../../l10n.dart';
import '../../../../phone.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../icons.dart';
import '../../../moving.dart';
import '../../../notice.dart';
import '../../section.dart';
import 'chips.dart';

class ViewerVideo extends StatefulWidget {
  const ViewerVideo({
    super.key,
    required this.scope,
    required this.file,
    required this.aspect,
    required this.builder,
  });

  final SectionScope scope;

  /// Null until it is here.
  final File? file;
  final double aspect;

  /// Given what is seen over the still, the shape of the video and its line.
  final Widget Function(BuildContext context, Widget? surface, double aspect, Widget? player)
      builder;

  @override
  State<ViewerVideo> createState() => _ViewerVideoState();
}

class _ViewerVideoState extends State<ViewerVideo> with WidgetsBindingObserver {
  VideoPlayerController? _video;
  Animation<double>? _way;
  bool _awake = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.file != null) unawaited(_open(widget.file!));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final way = RouteHere.of(context)?.animation;
    if (way == _way) return;
    _way?.removeStatusListener(_leaving);
    _way = way?..addStatusListener(_leaving);
  }

  @override
  void didUpdateWidget(ViewerVideo old) {
    super.didUpdateWidget(old);
    if (old.file == null && widget.file != null) unawaited(_open(widget.file!));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(_video?.pause());
  }

  void _leaving(AnimationStatus status) {
    if (status == AnimationStatus.reverse) unawaited(_video?.pause());
  }

  Future<void> _open(File file) async {
    final video = VideoPlayerController.file(file);
    _video = video;
    try {
      await video.initialize();
      if (!mounted || _video != video) return;
      video.addListener(_heard);
      setState(() {});
      await _play(video);
    } catch (err) {
      debugPrint('a video was not opened (${err.runtimeType})');
      if (!mounted || _video != video) return;
      _video = null;
      unawaited(video.dispose());
      final l10n = L10n.of(context);
      showSakinaSnack(
          context, l10n.t('app.file_cannot_open', {'name': l10n.t('kit.video')}));
    }
  }

  Future<void> _play(VideoPlayerController video) async {
    // Two sounds are not heard at once.
    unawaited(widget.scope.voices.pause());
    if (video.value.position >= video.value.duration) await video.seekTo(Duration.zero);
    await video.play();
  }

  /// The screen stays on while a video plays.
  void _heard() {
    final playing = _video?.value.isPlaying ?? false;
    if (playing != _awake) unawaited(_keepOn(playing));
  }

  Future<void> _keepOn(bool on) {
    _awake = on;
    return Phone.keepScreenOn(on);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _way?.removeStatusListener(_leaving);
    _video?.removeListener(_heard);
    if (_awake) unawaited(_keepOn(false));
    unawaited(_video?.dispose());
    super.dispose();
  }

  void _toggle() {
    final video = _video!;
    unawaited(video.value.isPlaying ? video.pause() : _play(video));
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    if (video == null || !video.value.isInitialized) {
      return widget.builder(context, null, widget.aspect, null);
    }
    final aspect = video.value.aspectRatio;
    final surface = Stack(
      fit: StackFit.expand,
      children: [
        VideoPlayer(video),
        ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: video,
          builder: (context, value, _) => value.isPlaying
              ? const SizedBox.shrink()
              : const Center(child: PlayRound()),
        ),
      ],
    );
    return widget.builder(
      context,
      surface,
      aspect,
      VideoLine(video: video, onToggle: _toggle),
    );
  }
}

/// Play and pause, a line that can be moved, and «0:12 / 0:34».
class VideoLine extends StatelessWidget {
  const VideoLine({super.key, required this.video, required this.onToggle});

  final VideoPlayerController video;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final l10n = L10n.of(context);
    final ink = palette.onViewer;
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: video,
      builder: (context, value, _) {
        final length = value.duration.inMilliseconds;
        final at = value.position.inMilliseconds.clamp(0, length);
        final words = '${lengthWords(at)} / ${lengthWords(length)}';
        return Row(
          children: [
            SakinaIconButton(
              icon: value.isPlaying ? SakinaIcons.pause : SakinaIcons.play,
              label: l10n.t(value.isPlaying ? 'kit.pause' : 'conversations.watch'),
              onPressed: onToggle,
              color: ink,
            ),
            const SizedBox(width: SakinaSpace.x12),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  activeTrackColor: ink,
                  inactiveTrackColor: ink.withValues(alpha: .3),
                  thumbColor: ink,
                  overlayColor: ink.withValues(alpha: .16),
                  // The line is what is moved; a halo shows where under a finger.
                  thumbShape: SliderComponentShape.noThumb,
                ),
                child: Slider(
                  padding: EdgeInsets.zero,
                  value: at.toDouble(),
                  max: length <= 0 ? 1 : length.toDouble(),
                  semanticFormatterCallback: (value) => lengthWords(value.round()),
                  onChanged: (to) => unawaited(video.seekTo(Duration(milliseconds: to.round()))),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: SakinaSpace.x12, right: SakinaSpace.x8),
              child: Text(words, style: SakinaType.num.copyWith(color: ink)),
            ),
          ],
        );
      },
    );
  }
}
