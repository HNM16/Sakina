/// The page with what [FrameCounter] counted, and the way to it.
library;

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../phone.dart';
import '../theme.dart';
import '../ui/button.dart';
import '../ui/page.dart';
import '../ui/tab_bar.dart';
import 'demo_words.dart';
import 'frame_counter.dart';

/// The first screen of the app, and once somebody is signed in a small button in
/// the bar of the tabs that opens the page. It stands where the bar itself is
/// empty, so it lies over nothing: between the two tabs, or beside the bar of an
/// iPhone.
class WithFrames extends StatelessWidget {
  const WithFrames({super.key, required this.counter, required this.child});

  final FrameCounter counter;
  final Widget child;

  static const double _side = SakinaLayout.tapTarget;

  /// The bar of an iPhone with its two tabs.
  static const double _capsule = 264;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final edges = MediaQuery.viewPaddingOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final height = SakinaTabBar.heightOf(context);
    final apple = isApple(context);
    final under = apple ? SakinaTabBar.covers(context) - height : edges.bottom;
    final beside = (width - _capsule) / 2 - _side - SakinaSpace.x4;
    final first = child;

    return Stack(
      children: [
        Positioned.fill(child: first),
        if (first is! SakinaFirstPage || first.over != null)
          PositionedDirectional(
            end: apple && beside >= 0 ? beside : (width - _side) / 2,
            bottom: under + (height - _side) / 2,
            child: SakinaPress(
              onTap: () => Navigator.of(context).push(
                SakinaPageRoute<void>(
                  settings: const RouteSettings(name: framesPageName),
                  builder: (_) => FramesPage(counter: counter),
                ),
              ),
              label: L10n.of(context).pick(demoWords, 'frames'),
              tone: palette.pressed,
              corner: _side / 2,
              child: SizedBox.square(
                dimension: _side,
                child: CustomPaint(painter: _Bars(palette.ink2)),
              ),
            ),
          ),
      ],
    );
  }
}

/// Three frames, one of them longer than the others.
class _Bars extends CustomPainter {
  const _Bars(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final foot = size.height / 2 + 8;
    for (final (index, high) in const [8.0, 16.0, 11.0].indexed) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          size.width / 2 - 8 + index * 6,
          foot - high,
          size.width / 2 - 4 + index * 6,
          foot,
          const Radius.circular(1.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Bars old) => old.color != color;
}

class FramesPage extends StatefulWidget {
  const FramesPage({super.key, required this.counter});

  final FrameCounter counter;

  @override
  State<FramesPage> createState() => _FramesPageState();
}

class _FramesPageState extends State<FramesPage> {
  late final Future<PhoneInfo> _phone = Phone.about();

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final body = SakinaType.body.copyWith(color: palette.ink);
    final name = SakinaType.row.copyWith(color: palette.ink);
    String say(String key, [Map<String, Object> vars = const {}]) =>
        l10n.pick(demoWords, key, vars);

    return SakinaPage(
      title: SakinaTitle(say('frames')),
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(
            horizontal: SakinaLayout.of(context).gutter,
            vertical: SakinaSpace.x8,
          ),
          sliver: SliverToBoxAdapter(
            child: ListenableBuilder(
              listenable: widget.counter,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FutureBuilder<PhoneInfo>(
                    future: _phone,
                    builder: (context, phone) =>
                        Text(phone.data?.name ?? '', style: name),
                  ),
                  Text(
                    say('frames_screen', {'n': widget.counter.refresh.round()}),
                    style: body,
                  ),
                  const SizedBox(height: SakinaSpace.x24),
                  for (final what in Movement.values)
                    Padding(
                      padding: const EdgeInsets.only(bottom: SakinaSpace.x16),
                      child: MergeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(say('frames_${what.name}'), style: name),
                            Text(
                              _result(widget.counter[what], say),
                              style:
                                  SakinaType.sub.copyWith(color: palette.ink2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Text(say('frames_then'), style: body),
                  const SizedBox(height: SakinaSpace.x24),
                  SakinaButton(
                    label: say('frames_again'),
                    onPressed: widget.counter.clear,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _result(
    MovementFrames? seen,
    String Function(String key, [Map<String, Object> vars]) say,
  ) {
    if (seen == null) return say('frames_none');
    final rate = seen.rate;
    return [
      if (rate != null) say('frames_rate', {'n': rate.round()}),
      say('frames_missed', {
        'missed': seen.missed,
        'all': seen.frames + seen.missed,
        'ms': (seen.longest.inMicroseconds / 1000).round(),
      }),
    ].join('\n');
  }
}
