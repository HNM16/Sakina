// MOTION: PAGE — the viewer comes out of the picture that was pressed and goes
// back into it; where less movement is asked for it only fades.
// MOTION: GESTURE — its bars fade away at a press, and the dark behind it thins
// as the picture is pulled.
//
// One photo or video, large, on black in every theme, to be saved or sent on.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../motion.dart';
import '../../../../phone.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../from_phone.dart';
import '../../../glass.dart';
import '../../../icons.dart';
import '../../../moving.dart';
import '../../../notice.dart';
import '../../../person.dart';
import '../../section.dart';
import '../chat_words.dart';
import '../list/forward_sheet.dart';
import 'chips.dart';
import 'holding.dart';
import 'shown_picture.dart';
import 'viewer_bars.dart';
import 'viewer_stage.dart';
import 'viewer_video.dart';

/// Shows a photo or a video over the whole screen. [context] is the one of the
/// picture it grows from.
Future<void> openViewer(
  BuildContext context,
  SectionScope scope,
  Message message,
) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final shown = _pictureUnder(context);
  final screen = MediaQuery.sizeOf(context);

  // Where the pressed picture is now; null once it is gone or out of sight.
  Rect? source() {
    if (!context.mounted) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final at = box.localToGlobal(Offset.zero) & box.size;
    return at.overlaps(Offset.zero & screen) ? at : null;
  }

  return navigator.push<void>(
    _ViewerRoute(
      reduced: SakinaMotion.reduced(context),
      label: L10n.of(context).t('kit.close'),
      builder: (context, coming) => _Viewer(
        fades: SakinaMotion.reduced(context),
        scope: scope,
        message: message,
        small: shown,
        source: source,
        coming: coming,
      ),
    ),
  );
}

/// The picture that stands in [context] already, which the viewer shows while
/// it grows: nothing is unpacked for the way.
ImageProvider? _pictureUnder(BuildContext context) {
  ImageProvider? found;
  void look(Element element) {
    if (found != null) return;
    if (element.widget case final Image image) {
      found = image.image;
    } else {
      element.visitChildElements(look);
    }
  }

  context.visitChildElements(look);
  return found;
}

class _ViewerRoute extends PageRoute<void> {
  _ViewerRoute({required this.reduced, required this.label, required this.builder});

  final bool reduced;
  final String label;
  final Widget Function(BuildContext context, Animation<double> coming) builder;

  @override
  bool get opaque => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => label;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => reduced ? SakinaMotion.rise : SakinaMotion.viewer;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) =>
      builder(context, animation);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      // What fades and what moves is decided inside, part by part: the page is
      // never faded as a whole.
      child;
}

class _Viewer extends StatefulWidget {
  const _Viewer({
    required this.fades,
    required this.scope,
    required this.message,
    required this.small,
    required this.source,
    required this.coming,
  });

  /// Less movement is asked for: the picture fades in where it stands.
  final bool fades;
  final SectionScope scope;
  final Message message;
  final ImageProvider? small;
  final ViewerSource source;
  final Animation<double> coming;

  @override
  State<_Viewer> createState() => _ViewerState();
}

class _ViewerState extends State<_Viewer> with TickerProviderStateMixin {
  final _view = ViewerView();
  final _stage = GlobalKey<ViewerStageState>();

  /// 1 while the bars are there.
  late final _bars = AnimationController(vsync: this, value: 1);

  /// How much of the dark is left while the picture is pulled. It is set, and
  /// never runs.
  late final _dark = AnimationController(vsync: this, value: 1);

  /// The dark behind the picture comes with the page and thins with a pull, and
  /// the bars go at a press besides.
  late final _shade = Together(widget.coming, _dark);
  late final _strength = Together(_shade, _bars);

  late final _onItsWay = Crossing(widget.coming);

  bool _hidden = false;
  final _enlarged = ValueNotifier(false);

  /// The page has arrived: from here on things may be unpacked and asked for.
  bool _arrived = false;

  /// Whether the picture it came from could be found.
  late final _grows = widget.source() != null;

  late Message _message = widget.message;

  SectionScope get _scope => widget.scope;
  bool get _video => _message.mediaKind == 'video';

  @override
  void initState() {
    super.initState();
    _view.addListener(_viewed);
    _onItsWay;
    widget.coming.addStatusListener(_way);
    _scope.media.loading.addListener(_changed);
    _scope.repository.addListener(_heard);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _way(widget.coming.status);
    });
  }

  @override
  void dispose() {
    widget.coming.removeStatusListener(_way);
    _scope.media.loading.removeListener(_changed);
    _scope.repository.removeListener(_heard);
    _onItsWay.dispose();
    _view.dispose();
    _bars.dispose();
    _dark.dispose();
    _enlarged.dispose();
    super.dispose();
  }

  void _way(AnimationStatus status) {
    if (status != AnimationStatus.completed || _arrived) return;
    _arrived = true;
    final here = _message.here;
    final key = _message.mediaKey;
    if (here != null) {
      unawaited(_scope.media.waiting(here).then((_) => _changed()));
    } else if (key != null && heldOf(_scope.media, _message).held != Held.here) {
      _bring();
    }
    setState(() {});
  }

  void _changed() {
    if (!mounted) return;
    // Nothing is built while the page is on its way; it is once it has arrived.
    if (_arrived) setState(() {});
  }

  /// The message was changed or deleted while it was looked at.
  void _heard() {
    final seq = _message.seq;
    if (seq == null) return;
    final now = _scope.repository.messageAt(_message.chatId, seq);
    if (now == null || identical(now, _message)) return;
    if (now.deleted) {
      final route = RouteHere.of(context);
      if (route != null && route.isActive) Navigator.of(context).removeRoute(route);
      return;
    }
    if (now.caption != _message.caption) {
      _message = now;
      _changed();
    }
  }

  void _bring() => unawaited(bring(_scope, _message,
      key: _message.mediaKey!, sort: sortOf(_message), size: _message.mediaSize));

  void _viewed() {
    _dark.value = 1 - (_view.pull.abs() / 300).clamp(0.0, 1.0);
    _enlarged.value = _view.enlarged;
  }

  void _press() {
    setState(() => _hidden = !_hidden);
    if (SakinaMotion.reduced(context)) {
      _bars.value = _hidden ? 0 : 1;
      return;
    }
    _bars.animateTo(
      _hidden ? 0 : 1,
      duration: SakinaMotion.base,
      curve: SakinaMotion.settle,
    );
  }

  void _close() => Navigator.of(context).maybePop();

  Future<void> _save(File file) async {
    final l10n = L10n.of(context);
    final name = _message.mediaName ?? (_video ? 'video.mp4' : 'photo.jpg');
    final mime = _message.payload['mime'] as String? ?? MediaService.mimeFor(name);
    try {
      await Phone.saveToGallery(file, name: name, mime: mime);
      if (!mounted) return;
      showSakinaSnack(context,
          l10n.t(_video ? 'conversations.video_saved' : 'conversations.photo_saved'));
    } on PlatformException catch (err) {
      if (!mounted) return;
      if (err.code == 'denied') {
        await showNoAccess(context, camera: false);
      } else {
        showSakinaSnack(context, l10n.t('app.not_saved'));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    return Theme(
      // What lies over a photo is in the night theme, whatever is chosen.
      data: SakinaTheme.night(platform: platform),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SakinaTheme.night(platform: platform).appBarTheme.systemOverlayStyle!,
        child: SakinaOnPicture(
          child: CallbackShortcuts(
            bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
            child: FocusScope(
              autofocus: true,
              child: Builder(builder: _page),
            ),
          ),
        ),
      ),
    );
  }

  /// A bar: one picture, as strong as everything that weakens it says.
  Widget _bar(Widget child) => FadeTransition(
        opacity: _strength,
        child: IgnorePointer(ignoring: _hidden, child: child),
      );

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final media = _scope.media;
    final repository = _scope.repository;
    final held = heldOf(media, _message);
    final here = held.held == Held.here || held.held == Held.sending;
    final file = held.file;
    final chat = repository.chats.where((chat) => chat.id == _message.chatId).firstOrNull;
    final author = _message.senderId == repository.selfId
        ? l10n.t('conversations.you')
        : personName(l10n,
            known: repository.nameOf(_message.senderId),
            user: memberOf(chat, _message.senderId));
    final offline = repository.line != LineState.fine;

    final header = ViewerHeader(
      title: author,
      sub: dayAndClock(l10n, _message.createdAt),
      onClose: _close,
      action: _video || !here || file == null
          ? null
          : ValueListenableBuilder<bool>(
              valueListenable: _enlarged,
              builder: (context, enlarged, _) => SakinaIconButton(
                icon: enlarged ? SakinaIcons.whole : SakinaIcons.larger,
                label: l10n.t(enlarged ? 'conversations.zoom_out' : 'conversations.zoom_in'),
                onPressed: () => _stage.currentState?.zoom(near: !enlarged),
              ),
            ),
    );

    final caption = _message.caption?.trim();
    final lost = held.held == Held.failed || held.held == Held.away && _arrived && offline
        ? l10n.t(offline
            ? 'conversations.no_download'
            : _video
                ? 'conversations.video_failed'
                : 'conversations.photo_failed')
        : null;

    Widget foot(Widget? player) => ViewerFoot(
          lost: lost,
          caption: lost == null && caption != null && caption.isNotEmpty ? caption : null,
          player: player,
          shown: here && file != null,
          // A photo that is on its way keeps the room of what can be done with it.
          actions: _video && (!here || file == null)
              ? const []
              : [
                  SakinaButton(
                    label: l10n.t('conversations.save'),
                    onPressed: file == null ? null : () => unawaited(_save(file)),
                  ),
                  SakinaButton(
                    label: l10n.t('conversations.forward'),
                    onPressed: () =>
                        unawaited(forwardMessages(context, _scope, [_message])),
                  ),
                ],
        );

    Widget stage(Widget picture, double aspect, double aside) => ViewerStage(
          key: _stage,
          view: _view,
          aspect: aspect,
          aside: aside,
          coming: widget.coming,
          source: widget.source,
          enlargeable: !_video && here && file != null,
          onPress: _press,
          onClose: _close,
          child: _grows && !widget.fades
              ? picture
              : FadeTransition(opacity: widget.coming, child: picture),
        );

    Widget middle() => Stack(
          fit: StackFit.expand,
          children: [
            if (held.held == Held.loading)
              Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: media.receivedOf(_message.mediaKey!),
                  builder: (context, received, _) => PlateButton(
                    label: '${l10n.t('kit.cancel')}. '
                        '${shareWords(l10n, received, _message.mediaSize)}',
                    onTap: () {
                      stopBringing(_scope, _message.mediaKey!);
                      _close();
                    },
                    child: MiddlePlate(
                      icon: SakinaIcons.close,
                      words: shareWords(l10n, received, _message.mediaSize),
                      widest: 320,
                      breathing: true,
                    ),
                  ),
                ),
              ),
            if (lost != null)
              Center(
                child: PlateButton(
                  label: '${l10n.t('kit.not_downloaded')}. ${l10n.t('kit.retry')}',
                  onTap: _bring,
                  child: MiddlePlate(
                    icon: SakinaIcons.failed,
                    words: l10n.t('kit.not_downloaded'),
                    widest: 320,
                  ),
                ),
              ),
          ],
        );

    Widget frame(Widget picture, double aspect, Widget? player) => Material(
          type: MaterialType.transparency,
          child: CustomPaint(
            painter: DarkPainter(_shade, palette.viewer),
            child: ViewerFrame(
              header: _bar(header),
              foot: _bar(foot(player)),
              stage: (context, room, above, below) {
                final aside =
                    ViewerView.asideIn(room, aspect, above: above, below: below);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    stage(picture, aspect, aside),
                    // What is said of the picture stands in the middle of it.
                    Transform.translate(
                      offset: Offset(0, aside),
                      child: FadeTransition(opacity: widget.coming, child: middle()),
                    ),
                  ],
                );
              },
            ),
          ),
        );

    final small = widget.small;
    // Unpacked for this page once it has arrived; until then the small one.
    ImageProvider? picture = small;
    if (!_video && file != null && _arrived) {
      final view = View.of(context);
      picture = ShownPicture.within(file, ShownPicture.pageBox(view.physicalSize));
    } else if (_video && _message.thumbKey != null && media.known(_message.thumbKey!) != null) {
      picture ??= FileImage(media.known(_message.thumbKey!)!);
    }

    final sized = _message.mediaWidth != null &&
        _message.mediaHeight != null &&
        _message.mediaWidth! > 0 &&
        _message.mediaHeight! > 0;
    Widget face(double aspect, {Widget? over}) => Semantics(
          image: true,
          label: l10n.t(_video ? 'kit.video' : 'kit.photo'),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: picture == null ? palette.theirs : palette.viewer),
              if (picture != null)
                Image(
                  image: picture,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                  errorBuilder: (context, error, trace) => Center(
                    child: Icon(SakinaIcons.photo, color: palette.onViewer),
                  ),
                ),
              if (over != null) over,
            ],
          ),
        );

    Widget framed(double aspect) => _video
        ? ViewerVideo(
            scope: _scope,
            file: _arrived ? file : null,
            aspect: aspect,
            builder: (context, surface, shape, player) =>
                frame(face(shape, over: surface), shape, player),
          )
        : frame(face(aspect), aspect, null);

    if (sized) return framed(_message.mediaWidth! / _message.mediaHeight!);
    // Nothing was sent about its shape: the picture itself says it.
    return _ShapeOf(picture: picture, builder: framed);
  }
}

/// The shape of a picture whose message did not say it.
class _ShapeOf extends StatefulWidget {
  const _ShapeOf({required this.picture, required this.builder});

  final ImageProvider? picture;
  final Widget Function(double aspect) builder;

  @override
  State<_ShapeOf> createState() => _ShapeOfState();
}

class _ShapeOfState extends State<_ShapeOf> {
  double _aspect = 1;
  ImageStream? _stream;
  late final _listener = ImageStreamListener(
    (info, synchronous) {
      final aspect = info.image.width / info.image.height;
      info.dispose();
      if (aspect == _aspect) return;
      if (synchronous) {
        _aspect = aspect;
      } else if (mounted) {
        setState(() => _aspect = aspect);
      }
    },
    onError: (error, trace) {},
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listen();
  }

  @override
  void didUpdateWidget(_ShapeOf old) {
    super.didUpdateWidget(old);
    if (old.picture != widget.picture) _listen();
  }

  void _listen() {
    final next = widget.picture?.resolve(createLocalImageConfiguration(context));
    if (next?.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = next?..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_aspect);
}
