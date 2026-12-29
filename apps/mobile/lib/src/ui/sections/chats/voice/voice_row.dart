// MOTION: GESTURE — the microphone grows under the finger, and the hint goes
// with it to the left.
// MOTION: НАФАС — the sign of the microphone breathes while it records.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../motion.dart';
import '../../../../phone.dart';
import '../../../../theme.dart';
import '../../../../voice/voice_desk.dart';
import '../../../../voice/voice_player.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../glass.dart';
import '../../../icons.dart';
import '../../../moving.dart';
import '../../../notice.dart';
import '../../../sheet.dart';
import '../../section.dart';
import '../send_button.dart';
import 'voice_bars.dart';

/// The row of the composer while a voice is in it.
///
/// At rest it is [resting], which places the microphone it is given. While
/// something is recorded, or waits to be listened to, this row lies over it;
/// [resting] stays in the tree, unseen, untouchable and unread, and keeps the
/// keyboard it had. The row is as high as it is at rest, and higher where large
/// words need it: it grows upwards, so what is under a finger stays there.
///
/// The microphone records from the moment it is pressed. Slid to the left the
/// recording is thrown away, slid up it goes on hands-free, as it does when the
/// finger leaves it at once; let go later it is sent. A screen reader and a
/// keyboard start it hands-free.
class VoiceRow extends StatefulWidget {
  const VoiceRow({
    super.key,
    required this.scope,
    required this.chatId,
    this.replyToSeq,
    this.onGlass = false,
    required this.resting,
    required this.onSent,
    this.onBusy,
  });

  final SectionScope scope;
  final String chatId;

  /// The message a voice sent from here answers.
  final int? replyToSeq;

  /// It stands on a piece of glass already, where there is no second one.
  final bool onGlass;
  final Widget Function(BuildContext context, Widget microphone) resting;

  /// Given the clientId of a voice message that has just been put on its way.
  final ValueChanged<String> onSent;

  /// Something is recorded or waits, or no longer.
  final ValueChanged<bool>? onBusy;

  @override
  State<VoiceRow> createState() => _VoiceRowState();
}

enum _Phase { rest, held, free, stopped }

/// Where the microphone stands in the row, from its lower right corner.
typedef _Spot = ({double right, double bottom, double side});

class _VoiceRowState extends State<VoiceRow> with TickerProviderStateMixin {
  VoiceDesk get _desk => widget.scope.voices.desk;

  /// Up by this much, and the finger may go.
  static const _lockAt = 64.0;

  /// To the left by a third of the width, and never more than this.
  static const _cancelAtMost = 140.0;

  /// The microphone under a finger on Android.
  static const _grown = 64.0;

  static const _side = SakinaLayout.tapTarget;
  static const _gap = SakinaSpace.x4;

  final _row = GlobalKey();

  _Phase _phase = _Phase.rest;
  _Spot _spot = (right: 0, bottom: 0, side: _side);

  /// The finger on the microphone, and where and when it came down: when by the
  /// phone, not by this app, which hears of a finger late while the microphone
  /// starts.
  int? _pointer;
  Offset _down = Offset.zero;
  Duration _downAt = Duration.zero;

  /// What the finger did before the recording was there.
  bool _released = false;
  bool _cancelled = false;
  bool _locked = false;
  Duration _heldFor = Duration.zero;

  /// How far the hint has gone with the finger.
  final _slid = ValueNotifier<double>(0);

  /// A row that has just come takes no presses for a moment.
  Timer? _guard;

  late final _grow = AnimationController(vsync: this);
  late final _breath = AnimationController(
    vsync: this,
    duration: SakinaMotion.nafas,
    value: 1,
    lowerBound: SakinaMotion.nafasFloor,
  );

  final _sendFocus = FocusNode(debugLabel: 'voice send');
  final _playFocus = FocusNode(debugLabel: 'voice play');
  bool _byKeys = false;

  Animation<double>? _covered;
  bool _toldBusy = false;
  LiveRecording? _watched;

  @override
  void initState() {
    super.initState();
    _desk.addListener(_changed);
    _phase = _phaseNow();
    _watch();
    _tellBusy();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final covered = RouteHere.of(context)?.secondaryAnimation;
    if (covered != _covered) {
      _covered?.removeStatusListener(_onCovered);
      _covered = covered?..addStatusListener(_onCovered);
    }
    _breathe();
  }

  @override
  void didUpdateWidget(VoiceRow old) {
    super.didUpdateWidget(old);
    if (old.scope.voices != widget.scope.voices) {
      old.scope.voices.desk.removeListener(_changed);
      _desk.addListener(_changed);
    }
    if (old.chatId != widget.chatId) {
      _putAway();
      _phase = _phaseNow();
      _watch();
      _tellBusy();
    }
  }

  @override
  void dispose() {
    _putAway();
    _covered?.removeStatusListener(_onCovered);
    _desk.removeListener(_changed);
    _watched?.silent.removeListener(_onSilent);
    _guard?.cancel();
    _grow.dispose();
    _breath.dispose();
    _slid.dispose();
    _sendFocus.dispose();
    _playFocus.dispose();
    super.dispose();
  }

  /// Another page lies over this one, or it is closing: what is recorded stops
  /// and waits, and what is listened to stops.
  void _putAway() {
    final desk = _desk;
    final voices = widget.scope.voices;
    final chat = widget.chatId;
    final live = desk.live;
    final bar = desk.barOf(chat);
    // Not now: the page is being built or torn down at this moment.
    if (live != null && desk.sameChat(live.chatId, chat)) scheduleMicrotask(desk.keep);
    if (bar != null && voices.now?.id == bar.id) scheduleMicrotask(voices.pause);
  }

  void _onCovered(AnimationStatus status) {
    if (status == AnimationStatus.forward) _putAway();
  }

  /// What the row draws: the recording, also while it is coming to its end.
  LiveRecording? get _recorded => _desk.live ?? _desk.closing;

  _Phase _phaseNow() {
    final live = _recorded;
    if (live != null && _desk.sameChat(live.chatId, widget.chatId)) {
      return live.held ? _Phase.held : _Phase.free;
    }
    return _desk.barOf(widget.chatId) == null ? _Phase.rest : _Phase.stopped;
  }

  void _changed() {
    if (!mounted) return;
    final next = _phaseNow();
    final old = _phase;
    _watch();
    setState(() => _phase = next);
    if (next == old) return;
    _breathe();
    _tellBusy();
    if (next == _Phase.free || next == _Phase.stopped) _guardNow();
    final l10n = L10n.of(context);
    final recording = next == _Phase.held || next == _Phase.free;
    if (recording && old != _Phase.held && old != _Phase.free) {
      Spoken.say(context, l10n.t('app.voice_recording'));
    } else if (next == _Phase.stopped && (old == _Phase.held || old == _Phase.free)) {
      Spoken.say(context, l10n.t('app.voice_stopped'));
    }
    if (_byKeys && next == _Phase.free) _focus(_sendFocus);
    if (_byKeys && next == _Phase.stopped) _focus(_playFocus);
    if (next == _Phase.rest) _byKeys = false;
  }

  void _focus(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) node.requestFocus();
    });
  }

  void _watch() {
    final live = _desk.live;
    if (identical(live, _watched)) return;
    _watched?.silent.removeListener(_onSilent);
    _watched = live;
    live?.silent.addListener(_onSilent);
  }

  void _onSilent() {
    if (mounted && (_watched?.silent.value ?? false)) {
      Spoken.say(context, L10n.of(context).t('app.voice_unheard'));
    }
  }

  void _tellBusy() {
    scheduleMicrotask(() {
      if (!mounted) return;
      final busy = _phase != _Phase.rest;
      if (busy == _toldBusy) return;
      _toldBusy = busy;
      widget.onBusy?.call(busy);
    });
  }

  void _guardNow() {
    _guard?.cancel();
    _guard = Timer(SakinaMotion.tapGuard, () {
      if (mounted) setState(() => _guard = null);
    });
  }

  void _breathe() {
    final recording = _phase == _Phase.held || _phase == _Phase.free;
    if (!recording || SakinaMotion.reduced(context)) {
      _breath
        ..stop()
        ..value = 1;
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  // ------------------------------------------------------------- the finger

  /// Where [microphone] is, so that what takes its place stands there.
  void _measure(BuildContext microphone) {
    final box = microphone.findRenderObject();
    final row = _row.currentContext?.findRenderObject();
    if (box is! RenderBox || row is! RenderBox || !box.hasSize || !row.hasSize) {
      return;
    }
    final at = box.localToGlobal(Offset.zero, ancestor: row);
    _spot = (
      right: math.max(0, row.size.width - at.dx - box.size.width),
      bottom: math.max(0, row.size.height - at.dy - box.size.height),
      side: box.size.width,
    );
  }

  void _press(PointerDownEvent event, BuildContext microphone) {
    if (_pointer != null || _desk.live != null) return;
    if (event.buttons != kPrimaryButton) return;
    _pointer = event.pointer;
    _down = event.position;
    _downAt = event.timeStamp;
    _released = _cancelled = _locked = false;
    _byKeys = false;
    _slid.value = 0;
    _measure(microphone);
    widget.scope.voices.touched();
    if (SakinaMotion.reduced(context)) {
      _grow.value = 1;
    } else {
      _grow.value = 0;
      _grow.animateTo(1, duration: SakinaMotion.quick, curve: SakinaMotion.settle);
    }
    unawaited(_begin(held: true));
  }

  /// Without a finger: a screen reader, a keyboard.
  void _activate(BuildContext microphone) {
    if (_pointer != null || _desk.live != null) return;
    _byKeys = true;
    _measure(microphone);
    widget.scope.voices.touched();
    unawaited(_begin(held: false));
  }

  Future<void> _begin({required bool held}) async {
    final desk = _desk;
    final started = await desk.begin(widget.chatId, held: held);
    if (!mounted) {
      if (started == VoiceStart.started) await desk.keep();
      return;
    }
    switch (started) {
      case VoiceStart.started:
        SakinaHaptics.pressed(context);
        if (_cancelled) {
          await _cancel();
        } else if (_released) {
          await _lift(_heldFor);
        } else if (_locked) {
          desk.lock();
        }
      case VoiceStart.refused:
        _pointer = null;
        await _explain();
      case VoiceStart.failed:
        _pointer = null;
        SakinaHaptics.failed(context);
      case VoiceStart.asked:
      case VoiceStart.busy:
        _pointer = null;
    }
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    final row = _row.currentContext?.findRenderObject();
    if (row is! RenderBox) return;
    final way = event.position - _down;
    final cancelAt = math.min(row.size.width / 3, _cancelAtMost);
    if (-way.dx >= cancelAt) {
      _pointer = null;
      SakinaHaptics.threshold(context);
      if (_desk.live == null) {
        _cancelled = true;
      } else {
        unawaited(_cancel());
      }
    } else if (-way.dy >= _lockAt) {
      _pointer = null;
      SakinaHaptics.threshold(context);
      _locked = true;
      _desk.lock();
    } else {
      _slid.value = math.min(0, way.dx) / 2;
    }
  }

  void _up(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    // A press the phone took away is not a finger letting go.
    final held = event is PointerCancelEvent
        ? Duration.zero
        : event.timeStamp - _downAt;
    if (_desk.live == null) {
      _released = true;
      _heldFor = held;
      return;
    }
    unawaited(_lift(held));
  }

  Future<void> _lift(Duration held) async {
    final live = _desk.live;
    if (live == null || !live.held) return;
    if (held < VoiceDesk.holdFor) return _desk.lock();
    await _sendLive();
  }

  // --------------------------------------------------------------- what ends it

  Future<void> _sendLive() async {
    final note = await _desk.finish();
    if (note != null) await _send(note);
  }

  Future<void> _send(VoiceNote note) async {
    final onSent = widget.onSent;
    final replyTo = widget.replyToSeq;
    final id = await _desk.send(note, replyToSeq: replyTo);
    if (id == null) {
      if (mounted) SakinaHaptics.failed(context);
      return;
    }
    if (mounted) Spoken.say(context, L10n.of(context).t('kit.tick.sent'));
    onSent(id);
  }

  /// Slid away.
  Future<void> _cancel() async {
    final note = await _desk.finish();
    if (note != null && mounted) _throwAway(note);
  }

  void _throwAway(VoiceNote note) {
    final desk = _desk;
    final keepFor = MediaQuery.accessibleNavigationOf(context)
        ? SakinaMotion.bringBack * 2
        : SakinaMotion.bringBack;
    if (!desk.throwAway(note, keepFor: keepFor)) return;
    final l10n = L10n.of(context);
    showSakinaSnack(
      context,
      l10n.t('app.voice_gone'),
      action: l10n.t('app.voice_back'),
      onAction: () => unawaited(desk.bringBack(note)),
      stays: SakinaMotion.bringBack,
    );
  }

  Future<void> _explain() {
    final l10n = L10n.of(context);
    return showSakinaSheet<void>(
      context,
      title: l10n.t('conversations.no_mic_title'),
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          SakinaLayout.of(context).gutter,
          0,
          SakinaLayout.of(context).gutter,
          SakinaSpace.x8,
        ),
        child: Text(
          l10n.t('conversations.no_mic_body'),
          style: SakinaType.body.copyWith(color: SakinaPalette.of(context).ink),
        ),
      ),
      actions: [
        Builder(
          builder: (context) => SakinaButton(
            label: l10n.t('conversations.open_settings'),
            kind: SakinaButtonKind.filled,
            onPressed: () {
              Navigator.of(context).pop();
              unawaited(Phone.openSettings());
            },
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------------------- the drawing

  @override
  Widget build(BuildContext context) {
    final busy = _phase != _Phase.rest;
    final microphone = _Microphone(
      onDown: _press,
      onMove: _move,
      onUp: _up,
      onActivate: _activate,
    );
    return Stack(
      key: _row,
      // The grown microphone reaches past the row.
      clipBehavior: Clip.none,
      alignment: Alignment.bottomLeft,
      children: [
        Visibility(
          visible: !busy,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          // The keyboard stays where it is; nothing hidden can be walked to.
          maintainFocusability: true,
          child: ExcludeFocusTraversal(
            excluding: busy,
            child: Builder(
              builder: (context) => widget.resting(context, microphone),
            ),
          ),
        ),
        if (busy) _over(context),
      ],
    );
  }

  Widget _over(BuildContext context) {
    final live = _recorded;
    final bar = _desk.barOf(widget.chatId);
    final spot = _spot;
    final apple = isApple(context);
    final Widget content;
    switch (_phase) {
      case _Phase.held:
        content = _recording(context, live!, held: true);
      case _Phase.free:
        content = _recording(context, live!, held: false);
      case _Phase.stopped:
        content = _stopped(context, bar!);
      case _Phase.rest:
        return const SizedBox.shrink();
    }
    final button = _phase == _Phase.held
        ? _held(context, spot)
        : IgnorePointer(
            ignoring: _guard != null,
            child: SendButton(
              focusNode: _sendFocus,
              onPressed: () => _phase == _Phase.stopped
                  ? unawaited(_send(bar!))
                  : unawaited(_sendLive()),
            ),
          );

    // Under a finger the microphone of Android is larger than its place.
    final grown = _phase == _Phase.held && !apple ? (_grown - spot.side) / 2 : 0.0;
    final aside = spot.right + spot.side + grown + _gap;
    const radius = BorderRadius.all(Radius.circular(SakinaIconButton.piece / 2));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (apple)
          // One piece behind everything beside the button, 44 high in a row
          // that is 48 to a finger.
          Positioned(
            left: _overhang,
            top: _overhang,
            bottom: _overhang,
            right: aside + _overhang,
            child: widget.onGlass
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: SakinaPalette.of(context)
                          .ink
                          .withValues(alpha: SakinaIconButton.fill(context)),
                      borderRadius: radius,
                    ),
                  )
                : const SakinaGlass(borderRadius: radius, child: SizedBox.expand()),
          ),
        Padding(
          padding: EdgeInsets.only(right: aside + (apple ? _overhang : 0)),
          child: ConstrainedBox(
            // One line of what is written, and the button beside its middle.
            constraints: BoxConstraints(minHeight: spot.side + 2 * spot.bottom),
            child: Center(heightFactor: 1, child: content),
          ),
        ),
        Positioned(
          right: spot.right,
          top: _phase == _Phase.stopped ? 0 : null,
          bottom: _phase == _Phase.stopped ? 0 : spot.bottom,
          width: spot.side,
          child: Center(
            heightFactor: 1,
            child: SizedBox.square(dimension: spot.side, child: button),
          ),
        ),
      ],
    );
  }

  /// What the place of a button reaches past its piece of glass.
  static const _overhang = 2.0;

  /// The microphone while the finger is on it.
  Widget _held(BuildContext context, _Spot spot) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final side = apple ? SakinaIconButton.piece : spot.side;
    return Center(
      child: RepaintBoundary(
        child: Moved.scaled(
          by: Tween<double>(begin: 1, end: apple ? 1.06 : _grown / side)
              .animate(_grow),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: palette.accent,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(
              dimension: side,
              child: Icon(SakinaIcons.recording, size: 24, color: palette.onAccent),
            ),
          ),
        ),
      ),
    );
  }

  /// The sign, the clock and the bars; while held with the hint, and in the
  /// place of the bars the words that nothing is heard. Words that have no room
  /// beside the clock stand over it, the whole row wide, and are never smaller.
  Widget _recording(BuildContext context, LiveRecording live, {required bool held}) {
    final palette = SakinaPalette.of(context);
    final l10n = L10n.of(context);
    final apple = isApple(context);
    final quiet = SakinaType.sub.copyWith(color: palette.ink2);

    final sign = FadeTransition(
      opacity: _breath,
      child: Icon(SakinaIcons.recording, size: _sign, color: palette.ink),
    );
    final clock = _Clock(seconds: live.seconds);
    final strip = ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(double.infinity, barsHigh),
          painter: StripPainter(
            levels: live.levels,
            color: palette.ink,
            // With less movement the same bars, drawn once a second.
            repaint: SakinaMotion.reduced(context) ? live.seconds : live.heard,
          ),
        ),
      ),
    );
    final slide = l10n.t('conversations.slide_cancel');
    final unheard = l10n.t('app.voice_unheard');

    // The words move under the finger and nothing else is painted.
    Widget hint({TextAlign align = TextAlign.center}) => RepaintBoundary(
          child: ClipRect(
            child: Moved.aside(
              on: _slid,
              by: (_) => Offset(_slid.value, 0),
              child: Text(slide, textAlign: align, style: quiet),
            ),
          ),
        );

    return ValueListenableBuilder<bool>(
      valueListenable: live.silent,
      builder: (context, silent, _) => LayoutBuilder(
        builder: (context, room) {
          const gap = SakinaSpace.x8;
          final left = apple ? SakinaSpace.x16 + _overhang : SakinaSpace.x8;
          final right = room.maxWidth > 260 ? SakinaSpace.x12 : SakinaSpace.x8;
          final free = room.maxWidth -
              left -
              _wordsWide(context, '00:00', SakinaType.row) -
              gap -
              (held ? right : _side);
          final hintWide = held ? _twoLineWidth(context, slide, quiet) : 0.0;
          final wordsWide = silent ? _twoLineWidth(context, unheard, quiet) : 0.0;
          bool fits(double wide, {bool sign = true}) =>
              wide <= free - (sign ? _sign + gap : 0);

          Widget beside = silent ? const SizedBox.shrink() : strip;
          Widget? over;
          var signed = true;
          if (silent) {
            final words = Text(unheard, textAlign: TextAlign.center, style: quiet);
            if (held && fits(wordsWide + gap + hintWide)) {
              beside = Row(
                spacing: gap,
                children: [
                  Expanded(child: words),
                  SizedBox(width: hintWide, child: hint()),
                ],
              );
            } else if (fits(wordsWide)) {
              beside = Center(heightFactor: 1, child: words);
            } else if (fits(wordsWide, sign: false)) {
              signed = false;
              beside = Center(heightFactor: 1, child: words);
            } else {
              over = Text(unheard, style: quiet);
            }
          } else if (held) {
            if (fits(_fewBars + gap + hintWide)) {
              beside = Row(
                spacing: gap,
                children: [
                  Expanded(child: strip),
                  SizedBox(width: hintWide, child: hint()),
                ],
              );
            } else {
              over = hint(align: TextAlign.start);
            }
          }

          final line = Padding(
            padding: EdgeInsets.only(left: left, right: held ? right : 0),
            child: Row(
              children: [
                Semantics(
                  container: true,
                  label: l10n.t('app.voice_recording'),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: gap,
                    children: [if (signed) sign, clock],
                  ),
                ),
                const SizedBox(width: gap),
                Expanded(
                  child: Padding(
                    // Two lines of it are as high as the row.
                    padding: EdgeInsets.symmetric(vertical: apple ? 4 : 0),
                    child: beside,
                  ),
                ),
                if (!held)
                  IgnorePointer(
                    ignoring: _guard != null,
                    child: SakinaIconButton(
                      icon: SakinaIcons.stop,
                      label: l10n.t('app.voice_stop'),
                      onPressed: () => unawaited(_desk.keep()),
                    ),
                  ),
              ],
            ),
          );
          if (over == null) return line;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                    left, apple ? SakinaSpace.x12 : SakinaSpace.x4, SakinaSpace.x12, 0),
                child: over,
              ),
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: _spot.side),
                child: Center(heightFactor: 1, child: line),
              ),
            ],
          );
        },
      ),
    );
  }

  static const double _sign = 24;

  /// The room of four bars.
  static const _fewBars = 16.0;

  Widget _stopped(BuildContext context, VoiceNote note) {
    final palette = SakinaPalette.of(context);
    final l10n = L10n.of(context);
    final apple = isApple(context);
    final voices = widget.scope.voices;

    Widget row(double wordsWide, double empty) => Row(
        children: [
          ListenableBuilder(
            listenable: voices,
            builder: (context, _) {
              final now = voices.now;
              final playing = now?.id == note.id && now!.playing;
              return SakinaPress(
                focusNode: _playFocus,
                onTap: () => unawaited(
                  voices.playFile(note.id, note.file, durationMs: note.durationMs),
                ),
                label: l10n.t(playing ? 'kit.pause' : 'kit.play'),
                // On glass the button is a fill of its own, on a bar a field.
                ground: apple
                    ? palette.ink.withValues(alpha: SakinaIconButton.fill(context))
                    : palette.fieldBar,
                tone: palette.pressed,
                corner: apple || playing ? _side / 2 : 12,
                held: SakinaShape.of(context).held,
                mark: apple ? const Size.square(36) : null,
                child: SizedBox.square(
                  dimension: _side,
                  child: Icon(
                    playing ? SakinaIcons.pause : SakinaIcons.play,
                    size: 24,
                    color: palette.ink,
                  ),
                ),
              );
            },
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                left: apple ? 6 : SakinaSpace.x8,
                right: SakinaSpace.x4,
              ),
              child: _KeptWave(voices: voices, note: note),
            ),
          ),
          _Delete(wide: wordsWide, onPressed: () => _throwAway(note)),
          SizedBox(width: empty),
        ],
      );

    final length = _wordsWide(context, lengthWords(note.durationMs), SakinaType.num);
    final delete = l10n.t('conversations.delete');
    final before = _side + SakinaSpace.x4 + (apple ? 6 : SakinaSpace.x8) + _Delete.sides;
    return IgnorePointer(
      ignoring: _guard != null,
      child: LayoutBuilder(
        builder: (context, room) {
          final free = room.maxWidth - before - length;
          final style = _Delete.styleOf(context);
          var words = _wordsWide(context, delete, style);
          if (words > free - _side) words = _twoLineWidth(context, delete, style);
          // Where Stop stood a moment ago. Nothing is put there, so that a
          // second press on Stop loses nothing.
          return row(words, (free - words).clamp(_stopSign, _side));
        },
      ),
    );
  }

  /// The place of Stop without the empty edge before its sign.
  static const _stopSign = 36.0;
}

/// How wide [words] are in one line.
double _wordsWide(BuildContext context, String words, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: words, style: DefaultTextStyle.of(context).style.merge(style)),
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
  )..layout();
  final width = painter.width.ceilToDouble();
  painter.dispose();
  return width;
}

/// The least width in which [words] stand in two lines with no word broken.
double _twoLineWidth(BuildContext context, String words, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(text: words, style: DefaultTextStyle.of(context).style.merge(style)),
    textScaler: MediaQuery.textScalerOf(context),
    textDirection: Directionality.of(context),
    maxLines: 2,
  )..layout();
  var width = painter.minIntrinsicWidth.ceilToDouble();
  painter.layout(maxWidth: width);
  while (painter.didExceedMaxLines) {
    painter.layout(maxWidth: ++width);
  }
  painter.dispose();
  return width;
}

/// The microphone that stands where Send stands when nothing is written.
class _Microphone extends StatelessWidget {
  const _Microphone({
    required this.onDown,
    required this.onMove,
    required this.onUp,
    required this.onActivate,
  });

  final void Function(PointerDownEvent event, BuildContext microphone) onDown;
  final ValueChanged<PointerMoveEvent> onMove;
  final ValueChanged<PointerEvent> onUp;
  final ValueChanged<BuildContext> onActivate;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final label = L10n.of(context).t('kit.record');
    final sign = Icon(SakinaIcons.mic, size: 24, color: palette.ink);
    return Builder(
      builder: (context) => Tooltip(
        message: label,
        excludeFromSemantics: true,
        // A held finger records; it does not ask for a tooltip.
        triggerMode: TooltipTriggerMode.manual,
        child: Semantics(
          container: true,
          button: true,
          label: label,
          onTap: () => onActivate(context),
          child: FocusableActionDetector(
            mouseCursor: SystemMouseCursors.click,
            actions: {
              ActivateIntent: CallbackAction<ActivateIntent>(
                onInvoke: (_) => onActivate(context),
              ),
              ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
                onInvoke: (_) => onActivate(context),
              ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) => onDown(event, context),
              onPointerMove: onMove,
              onPointerUp: onUp,
              onPointerCancel: onUp,
              // A finger held on it is not a long press of anything around.
              child: GestureDetector(
                excludeFromSemantics: true,
                onTap: () {},
                onLongPress: () {},
                child: SizedBox.square(
                  dimension: SakinaLayout.tapTarget,
                  // On the glass of an answer there is no second piece of it.
                  child: isApple(context) &&
                          SakinaPlateScope.of(context) == SakinaPlate.alone
                      ? Stack(
                          alignment: Alignment.center,
                          children: [
                            const SakinaGlass(
                              borderRadius: BorderRadius.all(
                                Radius.circular(SakinaIconButton.piece / 2),
                              ),
                              child: SizedBox.square(
                                dimension: SakinaIconButton.piece,
                              ),
                            ),
                            sign,
                          ],
                        )
                      : Center(child: sign),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «Удалить», in two lines where one is too wide.
class _Delete extends StatelessWidget {
  const _Delete({required this.wide, required this.onPressed});

  /// The room of its words.
  final double wide;
  final VoidCallback onPressed;

  /// What stands empty on both sides of the words.
  static const double sides = SakinaSpace.x4 * 2;

  static TextStyle styleOf(BuildContext context) =>
      SakinaType.row.copyWith(height: isApple(context) ? 1.25 : 1.2);

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final words = L10n.of(context).t('conversations.delete');
    return SakinaPress(
      onTap: onPressed,
      label: words,
      tone: palette.pressed,
      corner: SakinaShape.of(context).control,
      held: SakinaShape.of(context).held,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: SakinaLayout.tapTarget,
          minHeight: SakinaLayout.tapTarget,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: SakinaSpace.x4,
            vertical: apple ? SakinaSpace.x8 : 0,
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: SizedBox(
              width: wide,
              child: Text(
                words,
                textAlign: TextAlign.center,
                style: styleOf(context).copyWith(color: palette.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How long it has been recording.
class _Clock extends StatelessWidget {
  const _Clock({required this.seconds});

  final ValueNotifier<int> seconds;

  @override
  Widget build(BuildContext context) {
    final style = SakinaType.row.copyWith(
      color: SakinaPalette.of(context).ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return RepaintBoundary(
      child: ValueListenableBuilder<int>(
        valueListenable: seconds,
        builder: (context, seconds, _) => Text(
          lengthWords(seconds * 1000),
          maxLines: 1,
          softWrap: false,
          style: style,
        ),
      ),
    );
  }
}

/// The bars of the recording that waits, its length, and while it plays the
/// time that has gone.
class _KeptWave extends StatelessWidget {
  const _KeptWave({required this.voices, required this.note});

  final VoicePlayer voices;
  final VoiceNote note;

  double _share() {
    final now = voices.now;
    return now?.id == note.id ? now!.share : 0;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final changes = Listenable.merge([voices, voices.ticks]);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        ExcludeSemantics(
          child: RepaintBoundary(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 158),
              child: CustomPaint(
                size: const Size(double.infinity, barsHigh),
                painter: WavePainter(
                  loudness: note.loudness,
                  quiet: palette.theirsTrack,
                  played: palette.ink,
                  share: _share,
                  repaint: changes,
                ),
              ),
            ),
          ),
        ),
        RepaintBoundary(
          child: ListenableBuilder(
            listenable: changes,
            builder: (context, _) {
              final now = voices.now;
              final gone = now?.id == note.id ? now!.position.inMilliseconds : 0;
              return FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  lengthWords(gone > 0 ? gone : note.durationMs),
                  maxLines: 1,
                  softWrap: false,
                  style: SakinaType.num.copyWith(color: palette.ink2),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
