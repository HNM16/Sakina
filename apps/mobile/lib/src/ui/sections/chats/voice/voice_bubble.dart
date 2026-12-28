// MOTION: НАФАС — the sign in the button breathes while the voice is on its way,
// there or here.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../network.dart';
import '../../../../settings.dart';
import '../../../../theme.dart';
import '../../../../voice/voice_player.dart';
import '../../../../when.dart';
import '../../../bubble.dart';
import '../../../button.dart';
import '../../../icons.dart';
import '../../../motion_primitives.dart';
import '../../section.dart';
import 'voice_bars.dart';

/// A voice message inside its bubble: the button, the bars with the part that
/// has been played, under them its length or how far it has got, and the
/// [stamp] of the message.
///
/// The conversation gives the bubble round it, and what a press beside the
/// button and the bars does.
class VoiceBubble extends StatefulWidget {
  const VoiceBubble({
    super.key,
    required this.scope,
    required this.message,
    required this.mine,
    required this.stamp,
  });

  final SectionScope scope;
  final Message message;
  final bool mine;
  final Widget stamp;

  @override
  State<VoiceBubble> createState() => _VoiceBubbleState();
}

class _VoiceBubbleState extends State<VoiceBubble> {
  Message get _message => widget.message;
  MediaService get _media => widget.scope.media;
  VoicePlayer get _voices => widget.scope.voices;

  /// The file that waits to be sent is on this phone.
  bool _waits = false;

  /// Brought by itself once; a failure is not asked again by itself.
  bool _asked = false;

  late Listenable _around = _listen();

  Listenable _listen() => Listenable.merge([
        widget.scope.voices,
        widget.scope.media.loading,
        widget.scope.repository,
        widget.scope.network,
      ]);

  @override
  void initState() {
    super.initState();
    widget.scope.network.addListener(_mayBring);
    widget.scope.use.addListener(_mayBring);
    widget.scope.media.loading.addListener(_mayBring);
    unawaited(_look());
  }

  @override
  void didUpdateWidget(VoiceBubble old) {
    super.didUpdateWidget(old);
    if (old.message.clientId != _message.clientId) _asked = false;
    if (old.message.here != _message.here ||
        old.message.mediaKey != _message.mediaKey ||
        old.message.clientId != _message.clientId) {
      unawaited(_look());
    }
    _around = _listen();
  }

  @override
  void dispose() {
    widget.scope.network.removeListener(_mayBring);
    widget.scope.use.removeListener(_mayBring);
    widget.scope.media.loading.removeListener(_mayBring);
    super.dispose();
  }

  Future<void> _look() async {
    final name = _message.here;
    final waits = name != null && await _media.waiting(name) != null;
    if (!mounted) return;
    if (waits != _waits) setState(() => _waits = waits);
    _mayBring();
  }

  /// On Wi-Fi, or where the person chose it, a voice is brought as it is seen.
  void _mayBring() {
    final key = _message.mediaKey;
    if (_asked ||
        _waits ||
        key == null ||
        _media.stateOf(key) != LoadState.absent ||
        !widget.scope.use.mayLoadByItself(LoadSort.voice)) {
      return;
    }
    _asked = true;
    // What did not come is shown by the button.
    _media
        .load(key, sort: LoadSort.voice, bytes: _message.mediaSize)
        .then<void>((_) {}, onError: (Object _) {})
        .ignore();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _around,
        builder: (context, _) => _draw(context),
      );

  Widget _draw(BuildContext context) {
    final l10n = L10n.of(context);
    final ink = BubbleInk.of(context, mine: widget.mine);
    final message = _message;
    final key = message.mediaKey;
    final repository = widget.scope.repository;

    final state = key == null ? LoadState.absent : _media.stateOf(key);
    final here = _waits || state == LoadState.here;
    final uploading =
        widget.mine && message.state == MessageState.pending && message.here != null;
    final now = _voices.now;
    final current =
        now != null && now.id == message.clientId && now.chatId == message.chatId;
    final playing = current && now.playing;
    final loading = current ? now.loading : !here && state == LoadState.loading;
    final failed = current && now.failed || !here && state == LoadState.failed;
    final away = !here && !uploading;
    final length = message.durationMs ?? 0;
    final size = sizeWords(l10n, message.mediaSize);

    final (icon, label, press) = switch (null) {
      _ when uploading => (
          SakinaIcons.close,
          '${l10n.t('kit.cancel')}. ${l10n.t('kit.uploading', {'size': size})}',
          () => unawaited(repository.discard(message.chatId, message.clientId)),
        ),
      _ when loading => (
          SakinaIcons.play,
          // The one that was asked for is taken back. One that comes by itself
          // is asked for: it sounds as soon as it is here.
          current
              ? '${l10n.t('kit.cancel')}. ${message.mediaSize > 0 ? size : l10n.t('kit.loading')}'
              : '${l10n.t('kit.play')}. ${l10n.t('kit.loading')}',
          () => unawaited(_voices.toggle(message)),
        ),
      _ when failed => (
          SakinaIcons.failed,
          '${l10n.t('kit.not_downloaded')}. ${l10n.t('kit.retry')}',
          () => unawaited(_voices.toggle(message)),
        ),
      _ => (
          playing ? SakinaIcons.pause : SakinaIcons.play,
          playing
              ? l10n.t('kit.pause')
              : away
                  ? l10n.t('kit.download', {'size': size})
                  : l10n.t('kit.play'),
          () => unawaited(_voices.toggle(message)),
        ),
    };

    final breathes = loading ||
        uploading && widget.scope.network.kind != NetworkKind.none;
    final unheard = !playing && !repository.isHeard(message);

    String facts() {
      if (failed) return l10n.t('kit.retry');
      final place = _voices.placeOf(message);
      if (place > 0) return lengthWords(place);
      if (away && message.mediaSize > 0) return '${lengthWords(length)}, $size';
      return lengthWords(length);
    }

    final apple = isApple(context);
    final scaler = MediaQuery.textScalerOf(context);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 224 + scaler.scale(36)),
      child: Row(
        children: [
          SakinaApart(
            child: SakinaPress(
              onTap: press,
              label: label,
              ground: ink.within,
              tone: Color.lerp(ink.within, ink.ink, .18),
              corner: apple
                  ? SakinaShape.of(context).control
                  : playing
                      ? 22
                      : 12,
              held: SakinaShape.of(context).held,
              mark: const Size.square(44),
              child: SizedBox.square(
                dimension: SakinaLayout.tapTarget,
                child: Breathing(
                  waiting: breathes,
                  child: Icon(icon, size: 24, color: ink.ink),
                ),
              ),
            ),
          ),
          const SizedBox(width: SakinaSpace.x8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              // The bars take a press over all the height there is for it.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: SakinaLayout.tapTarget),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Wave(
                          voices: _voices,
                          message: message,
                          quiet: ink.track,
                          played: ink.ink,
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          spacing: 6,
                          children: [
                            Expanded(
                              child: Row(
                                spacing: 6,
                                children: [
                                  Flexible(
                                    child: _Facts(
                                      voices: _voices,
                                      words: facts,
                                      style: SakinaType.num.copyWith(color: ink.ink2),
                                    ),
                                  ),
                                  if (unheard)
                                    Semantics(
                                      label: l10n.t('kit.unheard'),
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: SakinaPalette.of(context).accent,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const SizedBox.square(dimension: 8),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            widget.stamp,
                          ],
                        ),
                      ],
                    ),
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: _widest),
                          child: _Scrubber(voices: _voices, message: message),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The widest the bars are drawn.
const double _widest = 158;

/// The bars, with the part that has been played.
class _Wave extends StatelessWidget {
  const _Wave({
    required this.voices,
    required this.message,
    required this.quiet,
    required this.played,
  });

  final VoicePlayer voices;
  final Message message;
  final Color quiet;
  final Color played;

  double _share() {
    final length = message.durationMs ?? 0;
    return length <= 0 ? 0 : voices.placeOf(message) / length;
  }

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _widest),
          child: Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: RepaintBoundary(
              child: CustomPaint(
                size: const Size(double.infinity, barsHigh),
                painter: WavePainter(
                  loudness: message.waveform,
                  quiet: quiet,
                  played: played,
                  share: _share,
                  repaint: Listenable.merge([voices, voices.ticks]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Lies over the bars and moves through the message: by a press, by a finger
/// drawn along it, and without either in steps of five seconds.
class _Scrubber extends StatelessWidget {
  const _Scrubber({required this.voices, required this.message});

  final VoicePlayer voices;
  final Message message;

  /// A step for a screen reader and for the arrow keys.
  static const _step = 5000;

  void _moveBy(int ms) {
    final length = message.durationMs ?? 0;
    if (length <= 0) return;
    voices.moveTo(message, (voices.placeOf(message) + ms) / length);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final length = message.durationMs ?? 0;
    return _ListensTo(
      // The words said of it change once a second, not twenty times.
      listenable: voices.ticks,
      read: () => voices.placeOf(message) ~/ 1000,
      builder: (context, second) {
        final place = second * 1000;
        String words(int ms) => lengthWords(ms.clamp(0, length));
        return Semantics(
          container: true,
          slider: true,
          label: l10n.t('kit.voice'),
          value: '${words(place)} / ${words(length)}',
          increasedValue: '${words(place + _step)} / ${words(length)}',
          decreasedValue: '${words(place - _step)} / ${words(length)}',
          onIncrease: () => _moveBy(_step),
          onDecrease: () => _moveBy(-_step),
          child: FocusableActionDetector(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(_step),
              SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-_step),
            },
            actions: {
              _StepIntent: CallbackAction<_StepIntent>(
                onInvoke: (intent) => _moveBy(intent.ms),
              ),
            },
            mouseCursor: SystemMouseCursors.click,
            child: Builder(
              builder: (context) {
                void at(double x) {
                  final box = context.findRenderObject()! as RenderBox;
                  voices.moveTo(message, x / box.size.width);
                }

                return GestureDetector(
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (tap) => at(tap.localPosition.dx),
                  onHorizontalDragStart: (drag) => at(drag.localPosition.dx),
                  onHorizontalDragUpdate: (drag) => at(drag.localPosition.dx),
                  child: const SizedBox.expand(),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.ms);

  final int ms;
}

/// The length, or how far it has got: built again only when the words change.
class _Facts extends StatelessWidget {
  const _Facts({required this.voices, required this.words, required this.style});

  final VoicePlayer voices;
  final String Function() words;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: _ListensTo(
          listenable: voices.ticks,
          read: words,
          builder: (context, words) => Text(words, style: style),
        ),
      );
}

/// Builds again when what [read] gives is not what was built, and only then.
class _ListensTo<T> extends StatefulWidget {
  const _ListensTo({
    required this.listenable,
    required this.read,
    required this.builder,
  });

  final Listenable listenable;
  final T Function() read;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<_ListensTo<T>> createState() => _ListensToState<T>();
}

class _ListensToState<T> extends State<_ListensTo<T>> {
  late T _built;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_heard);
  }

  @override
  void didUpdateWidget(_ListensTo<T> old) {
    super.didUpdateWidget(old);
    if (old.listenable != widget.listenable) {
      old.listenable.removeListener(_heard);
      widget.listenable.addListener(_heard);
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_heard);
    super.dispose();
  }

  void _heard() {
    if (widget.read() != _built) setState(() {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _built = widget.read());
}
