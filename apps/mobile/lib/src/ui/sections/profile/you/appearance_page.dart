import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../session.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../bubble.dart';
import '../../../button.dart';
import '../../../glass.dart';
import '../../../page.dart';
import '../../../row.dart';
import '../../section.dart';

/// The size of words, and day or night.
///
/// While the slider is moved only the two sample messages change; the app takes
/// the size when the finger is lifted.
class AppearancePage extends StatefulWidget {
  const AppearancePage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

/// The steps of the slider: 1 to 5, from the usual size to one and a half.
const int _steps = 5;
const double _stepSize = (Session.largestText - Session.smallestText) / (_steps - 1);

double _scaleOf(int step) => Session.smallestText + (step - 1) * _stepSize;

int _stepOf(double scale) =>
    ((scale - Session.smallestText) / _stepSize).round().clamp(0, _steps - 1) + 1;

class _AppearancePageState extends State<AppearancePage> {
  static const _phone = 'phone';

  /// The hours of the two sample messages of the design.
  static final _mineAt = DateTime(2026, 1, 1, 20, 33);
  static final _theirsAt = DateTime(2026, 1, 1, 9, 2);

  /// The step chosen here, or null while nothing was touched: then the slider
  /// stands where the text is now.
  final _moved = ValueNotifier<int?>(null);

  late String _theme = widget.scope.themeId ?? _phone;

  @override
  void dispose() {
    _moved.dispose();
    super.dispose();
  }

  void _take(int step) {
    _moved.value = step;
    unawaited(widget.scope.onTextSizeChanged(_scaleOf(step)));
  }

  void _choose(String theme) {
    setState(() => _theme = theme);
    unawaited(
        widget.scope.onThemeChanged(theme == _phone ? null : theme));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return SakinaPage(
      title: SakinaTitle(l10n.t('you.appearance')),
      slivers: [
        SliverToBoxAdapter(
          child: _SizeSlider(
            moved: _moved,
            move: (step) => _moved.value = step,
            take: _take,
          ),
        ),
        SliverToBoxAdapter(
          child: _Samples(
            moved: _moved,
            mineAt: _mineAt,
            theirsAt: _theirsAt,
          ),
        ),
        SliverToBoxAdapter(
          child: SakinaGroup(
            title: l10n.t('you.theme'),
            children: [
              for (final theme in const [_phone, 'night', 'day'])
                SakinaRadioRow<String>(
                  title: l10n.t('you.theme.$theme'),
                  value: theme,
                  group: _theme,
                  onChanged: _choose,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// «А», the slider and «А».
class _SizeSlider extends StatelessWidget {
  const _SizeSlider({
    required this.moved,
    required this.move,
    required this.take,
  });

  final ValueNotifier<int?> moved;
  final ValueChanged<int> move;
  final ValueChanged<int> take;

  static const String _letter = 'А';

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);

    Widget letter(String label, TextStyle style, VoidCallback? onTap) =>
        SakinaPress(
          onTap: onTap,
          enabled: onTap != null,
          label: label,
          tone: apple ? palette.raised : palette.pressed,
          corner: SakinaLayout.tapTarget / 2,
          child: SizedBox.square(
            dimension: SakinaLayout.tapTarget,
            child: Center(
              child: Text(
                _letter,
                textScaler: TextScaler.noScaling,
                style: style.copyWith(
                  fontWeight: FontWeight.w600,
                  color: onTap == null ? palette.inkOff : palette.ink,
                ),
              ),
            ),
          ),
        );

    final theme = SliderTheme.of(context);
    final night = Theme.of(context).brightness == Brightness.dark;
    final look = apple
        ? theme.copyWith(
            trackHeight: 6,
            activeTrackColor: palette.switchOff,
            inactiveTrackColor: palette.switchOff,
            tickMarkShape: SliderTickMarkShape.noTickMark,
            overlayShape: SliderComponentShape.noOverlay,
            trackShape: const _AppleTrack(),
            thumbShape: _AppleThumb(
              fill: palette.paper,
              rim: night
                  ? palette.mountain
                  : palette.ink.withValues(alpha: .10),
              edge: night ? 1 : .5,
              shadows: SakinaGlass.shadowsOf(palette, dark: night),
            ),
          )
        : theme.copyWith(
            trackHeight: 16,
            trackShape: const GappedSliderTrackShape(),
            thumbShape: const HandleThumbShape(),
            thumbSize: const WidgetStatePropertyAll(Size(4, 44)),
            trackGap: 6,
            tickMarkShape: const RoundSliderTickMarkShape(tickMarkRadius: 2),
            overlayShape: SliderComponentShape.noOverlay,
            activeTrackColor: palette.ink,
            inactiveTrackColor: palette.pressed,
            activeTickMarkColor: palette.onAccent,
            inactiveTickMarkColor: palette.ink2,
            thumbColor: palette.ink,
          );

    final base = _stepOf(MediaQuery.textScalerOf(context).scale(16) / 16);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SakinaSpace.x4),
      child: ValueListenableBuilder<int?>(
        valueListenable: moved,
        builder: (context, chosen, _) {
          final step = chosen ?? base;
          return Row(
            children: [
              letter(
                l10n.t('you.size.smaller'),
                SakinaType.body,
                step > 1 ? () => take(step - 1) : null,
              ),
              Expanded(
                child: Padding(
                  // An iPhone's track runs nearly to the letters.
                  padding: EdgeInsets.symmetric(
                      horizontal: apple ? 0 : SakinaSpace.x12),
                  // One thing to a screen reader: its name and where it
                  // stands.
                  child: MergeSemantics(
                    child: Semantics(
                      label: l10n.t('you.size'),
                      child: SliderTheme(
                        data: look,
                        child: Slider(
                          min: 1,
                          max: _steps.toDouble(),
                          divisions: _steps - 1,
                          value: step.toDouble(),
                          onChanged: (value) => move(value.round()),
                          onChangeEnd: (value) => take(value.round()),
                          semanticFormatterCallback: (value) => l10n
                              .t('you.size.step', {'n': value.round()}),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              letter(
                l10n.t('you.size.larger'),
                SakinaType.large,
                step < _steps ? () => take(step + 1) : null,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Two messages on the ground of a chat, in the size the slider stands at.
class _Samples extends StatelessWidget {
  const _Samples({
    required this.moved,
    required this.mineAt,
    required this.theirsAt,
  });

  final ValueNotifier<int?> moved;
  final DateTime mineAt;
  final DateTime theirsAt;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: SakinaSpace.x8),
      child: ColoredBox(
        color: palette.chat,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: SakinaSpace.x8,
            vertical: SakinaSpace.x12,
          ),
          child: ValueListenableBuilder<int?>(
            valueListenable: moved,
            builder: (context, step, _) {
              Widget sample(String text, DateTime at, {required bool mine}) =>
                  SakinaBubble(
                    mine: mine,
                    child: SakinaBubbleBody(
                      child: SakinaWords(
                        text: TextSpan(text: text),
                        stamp: SakinaStamp(
                          time: clock(l10n, at),
                          mine: mine,
                          tick: mine ? TickState.read : null,
                        ),
                      ),
                    ),
                  );

              final media = MediaQuery.of(context);
              return MediaQuery(
                data: step == null
                    ? media
                    : media.copyWith(
                        textScaler: TextScaler.linear(_scaleOf(step))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  // Between two people more than between two messages of one.
                  spacing: 10,
                  children: [
                    sample(l10n.t('app.sample_mine'), mineAt, mine: true),
                    sample(l10n.t('app.sample_theirs'), theirsAt, mine: false),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The track of an iPhone: one line, which goes on under the knob where the knob
/// stands at an end.
class _AppleTrack extends SliderTrackShape with BaseSliderTrackShape {
  const _AppleTrack();

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final way = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final whole = Rect.fromLTRB(
      way.left - _AppleThumb._radius,
      way.top,
      way.right + _AppleThumb._radius,
      way.bottom,
    );
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(whole, Radius.circular(whole.height / 2)),
      Paint()..color = sliderTheme.activeTrackColor!,
    );
  }
}

/// The knob of an iPhone: a round piece of paper over the track.
class _AppleThumb extends SliderComponentShape {
  const _AppleThumb({
    required this.fill,
    required this.shadows,
    required this.rim,
    required this.edge,
  });

  final Color fill;
  final List<BoxShadow> shadows;

  /// At night the ground is as dark as the knob: a line says where it is.
  final Color rim;
  final double edge;

  static const double _radius = 14;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(_radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    for (final shadow in shadows) {
      canvas.drawCircle(center + shadow.offset, _radius, shadow.toPaint());
    }
    canvas
      ..drawCircle(center, _radius, Paint()..color = fill)
      ..drawCircle(
        center,
        _radius - edge / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = edge
          ..color = rim,
      );
  }
}
