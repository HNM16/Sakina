// The picture of a photo or a video in its bubble.
//
// Its place has its final size before anything is here: the width is the
// bubble's, the height comes from what was sent with the message. What it takes
// to see it lies on a plate in the middle, the time on one in the corner.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../settings.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../bubble.dart';
import '../../../button.dart';
import '../../../icons.dart';
import '../../section.dart';
import 'chips.dart';
import 'holding.dart';
import 'shown_picture.dart';
import 'viewer.dart';

class PictureBlock extends StatefulWidget {
  const PictureBlock({
    super.key,
    required this.scope,
    required this.message,
    required this.mine,
    required this.covered,
    required this.chain,
    required this.stamp,
    required this.last,
  });

  final SectionScope scope;
  final Message message;
  final bool mine;
  final bool covered;
  final BubbleChain chain;

  /// The time, on the picture. Null where it stands under the words.
  final SakinaStamp? stamp;

  /// Nothing stands under it in its bubble.
  final bool last;

  static const double corner = 14;

  /// The corner that points at the writer.
  static const double tight = 4;

  /// How high a picture is for its width: what was sent with it, held between
  /// one to two and two to one, and a square where nothing was sent.
  static double ratioOf(Message message) {
    final wide = message.mediaWidth, high = message.mediaHeight;
    if (wide == null || high == null || wide <= 0 || high <= 0) return 1;
    return (wide / high).clamp(.5, 2).toDouble();
  }

  @override
  State<PictureBlock> createState() => _PictureBlockState();
}

class _PictureBlockState extends State<PictureBlock> {
  late Listenable _heard;

  /// What was asked for by itself, once.
  String? _asked;

  Message get _message => widget.message;
  bool get _video => _message.mediaKind == 'video';

  /// What is fetched to show something here: the photo itself, or the first
  /// picture of a video. A video never comes by itself.
  String? get _shownKey => _video ? _message.thumbKey : _message.mediaKey;

  @override
  void initState() {
    super.initState();
    _listen();
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  void _listen() {
    final scope = widget.scope;
    _heard = Listenable.merge([scope.media.loading, scope.use, scope.network])
      ..addListener(_look);
  }

  @override
  void didUpdateWidget(PictureBlock old) {
    super.didUpdateWidget(old);
    if (old.scope.media != widget.scope.media) {
      _heard.removeListener(_look);
      _listen();
    }
    if (old.message.mediaKey != _message.mediaKey || old.message.here != _message.here) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _look());
    }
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
        !widget.covered &&
        !wasStopped(scope.media, key) &&
        scope.media.stateOf(key) == LoadState.absent &&
        scope.use.mayLoadByItself(LoadSort.photos)) {
      _asked = key;
      unawaited(bring(scope, _message,
          key: key, sort: LoadSort.photos, size: _video ? null : _message.mediaSize));
    }
    setState(() {});
  }

  void _bring() => unawaited(bring(widget.scope, _message,
      key: _message.mediaKey!, sort: sortOf(_message), size: _message.mediaSize));

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final media = widget.scope.media;
    final held = heldOf(media, _message);
    final size = sizeWords(l10n, _message.mediaSize);
    final length = _message.durationMs == null ? null : lengthWords(_message.durationMs!);

    // The picture that can be shown now.
    File? picture;
    if (!_video) {
      picture = held.file;
    } else if (_message.thumbKey case final String thumb
        when media.stateOf(thumb) == LoadState.here) {
      picture = media.known(thumb);
    }

    final sending = held.held == Held.sending;
    final failedGoing = sending && _message.state == MessageState.failed;

    VoidCallback? press;
    String? label;
    // What lies in the middle, for a picture so wide.
    Widget? Function(double width) middle = (_) => null;
    switch (held.held) {
      case Held.sending:
        if (!failedGoing) {
          middle = (width) => _Going(scope: widget.scope, message: _message, widest: width);
        }
      case Held.away:
        if (_video) {
          middle = (_) => const PlayRound();
        } else {
          middle = (width) =>
              MiddlePlate(icon: SakinaIcons.bring, words: size, widest: width);
          press = _bring;
          label = l10n.t('kit.download', {'size': size});
        }
      case Held.loading:
        middle = (width) => _Loading(scope: widget.scope, message: _message, widest: width);
        press = () => stopBringing(widget.scope, _message.mediaKey!);
        label = '${l10n.t('kit.cancel')}. $size';
      case Held.failed:
        middle = (width) => MiddlePlate(
            icon: SakinaIcons.failed, words: l10n.t('kit.not_downloaded'), widest: width);
        press = _bring;
        label = '${l10n.t('kit.not_downloaded')}. ${l10n.t('kit.retry')}';
      case Held.here:
        if (_video) {
          middle = (_) => const PlayRound();
        } else {
          press = () => unawaited(openViewer(context, widget.scope, _message));
          label = l10n.t('kit.photo');
        }
    }
    // A video opens its page, which fetches it and shows how far it is.
    if (_video && !sending) {
      press = () => unawaited(openViewer(context, widget.scope, _message));
      label = [l10n.t('kit.video'), if (length != null) length].join(' ');
      if (held.held == Held.failed) label = '$label. ${l10n.t('kit.not_downloaded')}';
    }

    final time = switch (widget.stamp) {
      null => null,
      // It is in the sentence that is said of the whole message.
      final stamp => ExcludeSemantics(
          child: SakinaStamp(
            time: stamp.time,
            tick: stamp.tick,
            edited: stamp.edited,
            mine: stamp.mine,
            overPicture: true,
          ),
        ),
    };

    const round = Radius.circular(PictureBlock.corner);
    const tight = Radius.circular(PictureBlock.tight);
    final ends = widget.last &&
        (widget.chain == BubbleChain.only || widget.chain == BubbleChain.last);
    final corners = BorderRadius.only(
      topLeft: round,
      topRight: round,
      bottomLeft: ends && !widget.mine ? tight : round,
      bottomRight: ends && widget.mine ? tight : round,
    );

    final lengthShown = !_video
        ? null
        : [
            if (length != null) length,
            // What it costs, while it is not on the phone.
            if (held.held == Held.away || held.held == Held.failed || held.held == Held.loading)
              size,
          ].join(', ');

    return AspectRatio(
      aspectRatio: PictureBlock.ratioOf(_message),
      child: LayoutBuilder(
        builder: (context, box) {
          final dots = MediaQuery.devicePixelRatioOf(context);
          final inside = middle(box.maxWidth);
          final stack = Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: widget.mine ? palette.mineIn : palette.theirsIn),
              if (picture != null)
                Image(
                  image: ShownPicture.covering(picture, box.biggest * dots),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, trace) => const SizedBox.shrink(),
                ),
              if (inside != null) Center(child: inside),
              if (lengthShown != null && lengthShown.isNotEmpty)
                Positioned(
                  top: PicturePlate.inset,
                  left: PicturePlate.inset,
                  right: PicturePlate.inset,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: LengthPlate(lengthShown),
                  ),
                ),
              if (time != null)
                Positioned(
                  bottom: PicturePlate.inset,
                  right: PicturePlate.inset,
                  child: time,
                ),
            ],
          );
          return ClipRRect(
            borderRadius: corners,
            child: SakinaPress(
              onTap: press,
              // While it goes only the cross on it is pressed.
              button: !sending,
              label: sending ? null : label,
              corners: corners,
              child: stack,
            ),
          );
        },
      ),
    );
  }
}

/// How far a file has come.
class _Loading extends StatelessWidget {
  const _Loading({required this.scope, required this.message, required this.widest});

  final SectionScope scope;
  final Message message;
  final double widest;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: scope.media.receivedOf(message.mediaKey!),
        builder: (context, received, _) => MiddlePlate(
          icon: SakinaIcons.close,
          words: shareWords(L10n.of(context), received, message.mediaSize),
          widest: widest,
          breathing: true,
        ),
      );
}

/// My own file on its way: how far it is, and the cross that stops it.
class _Going extends StatelessWidget {
  const _Going({required this.scope, required this.message, required this.widest});

  final SectionScope scope;
  final Message message;
  final double widest;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge(
            [scope.repository, scope.repository.progressOf(message.clientId)]),
        builder: (context, _) {
          final l10n = L10n.of(context);
          final going = goingWords(l10n, scope.repository, message);
          return PlateButton(
            label: '${l10n.t('kit.cancel')}. ${going.said}',
            onTap: () => unawaited(scope.repository.discard(message.chatId, message.clientId)),
            child: MiddlePlate(
              icon: SakinaIcons.close,
              words: going.shown,
              short: going.short,
              widest: widest,
              breathing: going.moving,
              tall: true,
            ),
          );
        },
      );
}

/// What is said of a file of one's own that is not yet in storage.
///
/// Without a network its whole size; before its turn that it waits; then how
/// far it is.
({String shown, String? short, String said, bool moving}) goingWords(
  L10n l10n,
  ChatRepository repository,
  Message message,
) {
  final total = message.mediaSize;
  final size = sizeWords(l10n, total);
  final done = repository.progressOf(message.clientId).value;
  if (repository.line != LineState.fine) {
    return (
      shown: size,
      short: null,
      said: '${l10n.t('conversations.waits_network')}, $size',
      moving: false,
    );
  }
  if (done == null) {
    final words = l10n.t('app.waits_turn', {'size': size});
    return (shown: words, short: size, said: words, moving: false);
  }
  if (done <= 0) {
    final words = l10n.t('kit.uploading', {'size': size});
    return (shown: words, short: size, said: words, moving: true);
  }
  final share = shareWords(l10n, (done * total).round(), total);
  return (
    shown: share,
    short: null,
    said: l10n.t('kit.uploading', {'size': share}),
    moving: true,
  );
}
