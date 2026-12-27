/// The page with what [FrameCounter] counted, and the way to it.
library;

import 'package:flutter/material.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../phone.dart';
import '../theme.dart';
import '../ui/tab_bar.dart';
import 'demo_words.dart';
import 'frame_counter.dart';

/// The first screen of the app, and once somebody is signed in a small button
/// over it that opens the page.
class WithFrames extends StatelessWidget {
  const WithFrames({super.key, required this.counter, required this.child});

  final FrameCounter counter;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = SakinaPalette.of(context);
    final edges = MediaQuery.viewPaddingOf(context);
    final layout = SakinaLayout.of(context);
    final first = child;
    final bar = isApple(context)
        ? SakinaTabBar.covers(context)
        : SakinaTabBar.heightOf(context) + edges.bottom;

    return Stack(
      children: [
        Positioned.fill(child: first),
        if (first is! SakinaFirstPage || first.over != null)
          PositionedDirectional(
            start: layout.gutter + edges.left,
            bottom: bar + 20,
            child: Material(
              color: colors.menu,
              shape: StadiumBorder(side: BorderSide(color: colors.pressed)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  SakinaPageRoute<void>(
                    settings: const RouteSettings(name: framesPageName),
                    builder: (_) => FramesPage(counter: counter),
                  ),
                ),
                child: Container(
                  constraints: const BoxConstraints(minHeight: SakinaLayout.tapTarget),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  child: Text(
                    L10n.of(context).pick(demoWords, 'frames'),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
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
    final layout = SakinaLayout.of(context);
    final text = Theme.of(context).textTheme;
    final colors = SakinaPalette.of(context);
    String say(String key, [Map<String, Object> vars = const {}]) =>
        l10n.pick(demoWords, key, vars);

    return Scaffold(
      appBar: AppBar(title: Text(say('frames'))),
      body: ListenableBuilder(
        listenable: widget.counter,
        builder: (context, _) => ListView(
          padding: EdgeInsets.fromLTRB(
            layout.gutter,
            layout.gap,
            layout.gutter,
            layout.gap * 2 + MediaQuery.viewPaddingOf(context).bottom,
          ),
          children: [
            FutureBuilder<PhoneInfo>(
              future: _phone,
              builder: (context, phone) => Text(
                phone.data?.name ?? '',
                style: text.titleMedium,
              ),
            ),
            Text(
              say('frames_screen', {'n': widget.counter.refresh.round()}),
              style: text.bodyLarge,
            ),
            SizedBox(height: layout.gap * 2),
            for (final what in Movement.values)
              Padding(
                padding: EdgeInsets.only(bottom: layout.gap * 1.5),
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(say('frames_${what.name}'), style: text.titleMedium),
                      Text(
                        _result(widget.counter[what], say),
                        style: text.bodyMedium!.copyWith(color: colors.ink2),
                      ),
                    ],
                  ),
                ),
              ),
            Text(say('frames_then'), style: text.bodyLarge),
            SizedBox(height: layout.gap * 1.5),
            OutlinedButton(
              onPressed: widget.counter.clear,
              child: Text(say('frames_again')),
            ),
          ],
        ),
      ),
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
