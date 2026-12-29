// A photo, a video or a file before it goes: what it is, to whom, and what it
// costs to send.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';
import 'package:video_player/video_player.dart';

import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../media_service.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../glass.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../../person.dart';
import '../../../row.dart';
import '../../section.dart';
import '../media/chips.dart';
import '../media/file_name.dart';
import '../media/shown_picture.dart';
import 'limits.dart';
import 'without_place.dart';

/// Opens the page on which [picked] is seen before it is sent to [chatId].
/// [onSent] is given the clientId of what was put on its way.
Future<void> openSendPage(
  BuildContext context, {
  required SectionScope scope,
  required String chatId,
  required PickedMedia picked,
  int? replyToSeq,
  required ValueChanged<String> onSent,
}) =>
    Navigator.of(context).push<void>(SakinaPageRoute(
      builder: (_) => SendPage(
        scope: scope,
        chatId: chatId,
        picked: picked,
        replyToSeq: replyToSeq,
        onSent: onSent,
      ),
    ));

class SendPage extends StatefulWidget {
  const SendPage({
    super.key,
    required this.scope,
    required this.chatId,
    required this.picked,
    this.replyToSeq,
    required this.onSent,
  });

  final SectionScope scope;
  final String chatId;
  final PickedMedia picked;
  final int? replyToSeq;
  final ValueChanged<String> onSent;

  @override
  State<SendPage> createState() => _SendPageState();
}

class _SendPageState extends State<SendPage> {
  final _caption = TextEditingController();
  late final _captionFocus = FocusNode(onKeyEvent: _key);

  late final String _kind = MediaService.kindFor(widget.picked.mime);

  /// What can be sent: the small photo, or the only file there is.
  PickedMedia? _normal;

  /// The photo at its full size, where that is larger.
  PickedMedia? _full;
  bool _wantsFull = false;

  /// Why the picture cannot be sent at all.
  String? _unreadable;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (_kind == 'image') {
      WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_measure()));
    } else {
      _normal = widget.picked;
    }
  }

  @override
  void dispose() {
    _caption.dispose();
    _captionFocus.dispose();
    for (final made in [_normal, _full]) {
      _throwAway(made);
    }
    super.dispose();
  }

  /// Removes a file that was made here. What was chosen is not ours to remove,
  /// and what was sent has been taken away already.
  void _throwAway(PickedMedia? made) {
    if (made == null || made.file.path == widget.picked.file.path) return;
    unawaited(made.file.delete().then<void>((_) {}, onError: (Object _) {}));
  }

  /// Makes the two files, so that the sizes shown are theirs.
  Future<void> _measure() async {
    if (!mounted) return;
    final l10n = L10n.of(context);
    try {
      final small = await widget.scope.media.smaller(widget.picked);
      if (!mounted) return _throwAway(small);
      setState(() => _normal = small);
      if (small.file.path == widget.picked.file.path) return;
      final full = await fullSize(widget.picked);
      if (!mounted || full == null || full.size <= small.size) return _throwAway(full);
      setState(() => _full = full);
    } catch (err) {
      debugPrint('a photo was not measured (${err.runtimeType})');
      if (!mounted) return;
      setState(
          () => _unreadable = err is ApiException ? l10n.problem(err) : l10n.t('app.not_picked'));
    }
  }

  PickedMedia? get _chosen => _wantsFull ? _full : _normal;

  bool get _tooBig {
    final chosen = _chosen;
    return chosen != null && chosen.size > widget.scope.media.sizeLimit(chosen.mime);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final enter = event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (!enter || HardwareKeyboard.instance.isShiftPressed) return KeyEventResult.ignored;
    if (event is KeyDownEvent && !_caption.value.composing.isValid) unawaited(_send());
    return KeyEventResult.handled;
  }

  Future<void> _send() async {
    final chosen = _chosen;
    if (chosen == null || _tooBig || _sending) return;
    setState(() => _sending = true);
    final l10n = L10n.of(context);
    final caption = _caption.text.trim();
    final id = const Uuid().v4();
    try {
      await widget.scope.repository.sendAttachment(
        widget.chatId,
        chosen,
        caption: caption.isEmpty ? null : caption,
        replyToSeq: widget.replyToSeq,
        clientId: id,
      );
      widget.onSent(id);
      if (mounted) Navigator.of(context).pop();
    } catch (err) {
      debugPrint('a file was not put on its way (${err.runtimeType})');
      if (!mounted) return;
      setState(() => _sending = false);
      showSakinaSnack(context, err is ApiException ? l10n.problem(err) : l10n.t('app.not_kept'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final scope = widget.scope;
    final repository = scope.repository;
    final chat = repository.chats.where((chat) => chat.id == widget.chatId).firstOrNull;
    final name = chat == null
        ? ''
        : chatTitle(l10n, chat, selfId: repository.selfId, nameOf: repository.nameOf);
    final kindKey = switch (_kind) {
      'image' => 'kit.photo',
      'video' => 'kit.video',
      _ => 'kit.file',
    };
    final what = l10n.t(kindKey);

    return SakinaPage.fixed(
      title: SakinaTitle(
        name,
        sub: chat?.kind == 'group' ? l10n.n('people.n.members', chat!.memberCount) : what,
        face: chat == null ? null : SakinaFace.chat(scope: scope, chat: chat, name: name, size: 40),
      ),
      body: Builder(builder: _body),
      foot: Builder(builder: _foot),
    );
  }

  Widget _body(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final covered = MediaQuery.paddingOf(context);
    final side = SakinaPageSides.of(context);
    final chosen = _chosen;
    final wrong = _unreadable ??
        (_tooBig
            ? l10n.t('conversations.too_big', {
                'size': sizeWords(l10n, chosen!.size),
                'limit': sizeWords(l10n, widget.scope.media.sizeLimit(chosen.mime)),
              })
            : null);

    return SingleChildScrollView(
      padding: EdgeInsets.only(top: covered.top, bottom: covered.bottom + SakinaSpace.x16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(side, SakinaSpace.x8, side, 0),
            child: switch (_kind) {
              'image' => _Photo(picked: widget.picked),
              'video' => _Video(picked: widget.picked),
              _ => _FileCard(picked: widget.picked),
            },
          ),
          if (wrong != null)
            Padding(
              padding: EdgeInsets.fromLTRB(side, SakinaSpace.x12, side, 0),
              child: Semantics(
                liveRegion: true,
                child: Text(wrong, style: SakinaType.body.copyWith(color: palette.lossInk)),
              ),
            ),
          if (_kind == 'image' && _unreadable == null)
            Padding(
              // The rows keep the gutter of the page themselves.
              padding: EdgeInsets.symmetric(
                horizontal: math.max(0, side - SakinaLayout.of(context).gutter),
              ),
              child: SakinaGroup(
                foot: l10n.t('conversations.size_foot'),
                children: [
                  SakinaRadioRow<bool>(
                    title: l10n.t('conversations.size_normal',
                        {'size': _normal == null ? '…' : sizeWords(l10n, _normal!.size)}),
                    sub: l10n.t('conversations.size_normal_sub'),
                    value: false,
                    group: _wantsFull,
                    onChanged: _normal == null || _sending
                        ? null
                        : (value) => setState(() => _wantsFull = value),
                  ),
                  if (_full case final PickedMedia full)
                    SakinaRadioRow<bool>(
                      title: l10n.t('conversations.size_full', {'size': sizeWords(l10n, full.size)}),
                      sub: l10n.t('conversations.size_full_sub'),
                      value: true,
                      group: _wantsFull,
                      onChanged: _sending ? null : (value) => setState(() => _wantsFull = value),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _field({required bool apple, required BorderRadius radius, required Widget child}) =>
      apple ? SakinaGlass(borderRadius: radius, child: child) : child;

  Widget _foot(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final shape = SakinaShape.of(context);
    final apple = isApple(context);
    final media = MediaQuery.of(context);
    final side = SakinaFoot.sideOf(context);
    final chosen = _chosen;
    final blocked = _tooBig || _unreadable != null;
    // On an iPhone the one field of the page is glass.
    final radius = BorderRadius.circular(apple ? 22 : shape.control);
    OutlineInputBorder edge(Color? color) => OutlineInputBorder(
          borderRadius: radius,
          // The words stand where the field says, and not a gap further in.
          gapPadding: 0,
          borderSide: color == null ? BorderSide.none : BorderSide(color: color, width: 2),
        );

    final foot = Padding(
      padding: EdgeInsets.fromLTRB(
        side + media.padding.left,
        SakinaSpace.x8,
        side + media.padding.right,
        SakinaFoot.under(context, plain: SakinaSpace.x12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SakinaSpace.x8,
        children: [
          _field(
            apple: apple,
            radius: radius,
            child: TextField(
              controller: _caption,
              focusNode: _captionFocus,
              enabled: !blocked && !_sending,
              minLines: 1,
              maxLines: 4,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: const [UnitLimit(captionLimit)],
              style: SakinaType.body.copyWith(color: blocked ? palette.inkOff : palette.ink),
              decoration: InputDecoration(
                hintText: l10n.t('conversations.caption'),
                hintStyle: SakinaType.body.copyWith(
                  color: blocked ? palette.inkOff : SakinaGlass.quiet(context),
                ),
                isDense: true,
                filled: !apple,
                fillColor: palette.fieldBar,
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: apple ? 11 : 15),
                constraints: BoxConstraints(minHeight: apple ? 44 : 52),
                border: edge(null),
                enabledBorder: edge(null),
                disabledBorder: edge(null),
                focusedBorder: edge(palette.accent),
              ),
            ),
          ),
          SakinaButton(
            label: chosen == null
                ? l10n.t('kit.send')
                : l10n.t('conversations.send_size', {'size': sizeWords(l10n, chosen.size)}),
            kind: SakinaButtonKind.filled,
            busy: _sending,
            onPressed: chosen == null || blocked ? null : () => unawaited(_send()),
          ),
        ],
      ),
    );
    return apple ? foot : ColoredBox(color: palette.bar, child: foot);
  }
}

/// How large something is seen before it goes: whole, and never higher than a
/// photo that lies across the page, so that what is chosen under it is in sight.
Size _seen(PickedMedia picked, double room, {double dots = 0}) {
  final wide = picked.width, high = picked.height;
  final ratio = wide == null || high == null || high == 0 ? 1.0 : (wide / high).clamp(.5, 2.0);
  var width = math.min(room, room * 3 / 4 * ratio);
  // Never larger than its own pixels.
  if (dots > 0 && wide != null) width = math.min(width, wide / dots);
  return Size(width, width / ratio);
}

class _Photo extends StatelessWidget {
  const _Photo({required this.picked});

  final PickedMedia picked;

  static const double corner = 14;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final dots = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = _seen(picked, box.maxWidth, dots: dots);
        return Center(
          child: Semantics(
            image: true,
            label: l10n.t('kit.photo'),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(corner),
              child: SizedBox.fromSize(
                size: size,
                child: ColoredBox(
                  color: palette.theirsIn,
                  child: Image(
                    image: ShownPicture.covering(picked.file, size * dots),
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, trace) =>
                        Icon(SakinaIcons.photo, color: palette.ink2),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The first picture of a video, and how long it is.
class _Video extends StatefulWidget {
  const _Video({required this.picked});

  final PickedMedia picked;

  @override
  State<_Video> createState() => _VideoState();
}

class _VideoState extends State<_Video> {
  VideoPlayerController? _video;

  @override
  void initState() {
    super.initState();
    unawaited(_open(File(widget.picked.file.path)));
  }

  Future<void> _open(File file) async {
    final video = VideoPlayerController.file(file);
    try {
      await video.initialize();
    } catch (err) {
      // Where no first picture can be had there is the sign of a video.
      debugPrint('a video was not opened (${err.runtimeType})');
      unawaited(video.dispose());
      return;
    }
    if (!mounted) return unawaited(video.dispose());
    setState(() => _video = video);
  }

  @override
  void dispose() {
    unawaited(_video?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final picked = widget.picked;
    final length = picked.durationMs == null ? null : lengthWords(picked.durationMs!);
    return Center(
      child: Semantics(
      image: true,
      label: [l10n.t('kit.video'), if (length != null) length].join(' '),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_Photo.corner),
        child: _Whole(
          picked: picked,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: palette.theirsIn),
              if (_video case final VideoPlayerController video)
                VideoPlayer(video)
              else
                Icon(SakinaIcons.video, color: palette.ink2),
              if (length != null)
                Positioned(
                  top: PicturePlate.inset,
                  left: PicturePlate.inset,
                  child: ExcludeSemantics(child: LengthPlate(length)),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// Gives [child] the size [picked] is seen at.
class _Whole extends StatelessWidget {
  const _Whole({required this.picked, required this.child});

  final PickedMedia picked;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => SizedBox.fromSize(
          size: _seen(picked, box.maxWidth),
          child: child,
        ),
      );
}

/// A file has nothing to look at: its name and its size stand where a photo
/// would.
class _FileCard extends StatelessWidget {
  const _FileCard({required this.picked});

  final PickedMedia picked;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: palette.raised,
              borderRadius: BorderRadius.circular(isApple(context) ? 14 : 12),
            ),
            child: SizedBox.square(
              dimension: 44,
              child: Icon(SakinaIcons.file, color: palette.ink),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FileName(
                  picked.name,
                  style: SakinaType.body.copyWith(color: palette.ink, fontWeight: FontWeight.w500),
                ),
                Text(
                  sizeWords(l10n, picked.size),
                  style: SakinaType.num.copyWith(color: palette.ink2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
