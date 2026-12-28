// A photo or a video as a square, in a list of what was sent.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../settings.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../icons.dart';
import '../../section.dart';
import 'chips.dart';
import 'holding.dart';
import 'shown_picture.dart';
import 'viewer.dart';

class PictureTile extends StatefulWidget {
  const PictureTile({
    super.key,
    required this.scope,
    required this.message,
    required this.size,
  });

  final SectionScope scope;
  final Message message;
  final double size;

  @override
  State<PictureTile> createState() => _PictureTileState();
}

class _PictureTileState extends State<PictureTile> {
  late Listenable _heard;
  String? _asked;

  Message get _message => widget.message;
  bool get _video => _message.mediaKind == 'video';
  String? get _shownKey => _video ? _message.thumbKey : _message.mediaKey;

  @override
  void initState() {
    super.initState();
    final scope = widget.scope;
    _heard = Listenable.merge([scope.media.loading, scope.use, scope.network])
      ..addListener(_look);
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  @override
  void dispose() {
    _heard.removeListener(_look);
    super.dispose();
  }

  void _look() {
    if (!mounted) return;
    final scope = widget.scope;
    final here = _message.here;
    if (here != null && scope.media.waitingNow(here) == null) {
      unawaited(scope.media.waiting(here).then((file) {
        if (mounted && file != null) setState(() {});
      }));
    }
    final key = _shownKey;
    if (key != null &&
        _asked != key &&
        !scope.repository.isStranger(_message.chatId) &&
        !wasStopped(scope.media, key) &&
        scope.media.stateOf(key) == LoadState.absent &&
        scope.use.mayLoadByItself(LoadSort.photos)) {
      _asked = key;
      unawaited(bring(scope, _message,
          key: key, sort: LoadSort.photos, size: _video ? null : _message.mediaSize));
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final media = widget.scope.media;

    File? picture;
    if (!_video) {
      picture = heldOf(media, _message).file;
    } else if (_message.thumbKey case final String thumb
        when media.stateOf(thumb) == LoadState.here) {
      picture = media.known(thumb);
    }

    final dots = MediaQuery.devicePixelRatioOf(context);
    return SizedBox.square(
      dimension: widget.size,
      child: Builder(
        builder: (inner) => SakinaPress(
          onTap: () => unawaited(openViewer(inner, widget.scope, _message)),
          label: '${l10n.t(_video ? 'kit.video' : 'kit.photo')}, '
              '${dateWords(l10n, _message.createdAt)}',
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: palette.theirsIn),
              if (picture != null)
                Image(
                  image: ShownPicture.covering(picture, Size.square(widget.size * dots)),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, trace) => const SizedBox.shrink(),
                )
              else if (!_video)
                Icon(SakinaIcons.photo, color: palette.ink2),
              if (_video) const Center(child: PlayRound()),
            ],
          ),
        ),
      ),
    );
  }
}
