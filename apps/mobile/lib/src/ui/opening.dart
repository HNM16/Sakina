// MOTION: ЧАРХ — black and white change places while the app is got ready.
// MOTION: PAGE — the two halves of the mark pull the first page open.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../text_size.dart';
import '../theme.dart';
import 'button.dart';
import 'foot_words.dart';
import 'icons.dart';
import 'motion_primitives.dart';
import 'notice.dart';
import 'page.dart';
import 'sections/sections.dart';
import 'skeletons.dart';
import 'tab_bar.dart';
import 'themes/themes.dart';

/// What has to be read before the app can be shown, and how far that is.
///
/// It is read once. When it fails it is read again only when somebody asks.
class SakinaStart<T extends Object> extends ChangeNotifier {
  SakinaStart(this._read) {
    unawaited(_go());
  }

  final Future<T> Function() _read;
  final _first = Completer<void>();

  /// What was read, and null until then.
  T? got;

  /// The last try came to nothing.
  bool failed = false;

  bool _reading = false;

  /// Done when the first try is over, however it went.
  Future<void> get tried => _first.future;

  /// A try that is still under way is not begun a second time: two of them
  /// would open the same files.
  void again() {
    if (_reading || got != null) return;
    failed = false;
    unawaited(_go());
  }

  Future<void> _go() async {
    _reading = true;
    try {
      got = await _read();
    } catch (err, stack) {
      failed = true;
      FlutterError.reportError(FlutterErrorDetails(exception: err, stack: stack));
    } finally {
      _reading = false;
      if (!_first.isCompleted) _first.complete();
      notifyListeners();
    }
  }
}

/// How the app looks before anything is read but its few settings.
class OpeningLook {
  const OpeningLook({this.theme, this.language, this.textSize, this.knownPerson = false});

  final String? theme;
  final String? language;
  final double? textSize;

  /// Somebody is signed in on this phone, so it is their chats that come.
  final bool knownPerson;
}

/// The first thing on the screen: the mark, in the place where the phone's own
/// launch picture has it, and then the app.
///
/// The mark pours until the app is ready, and for [SakinaMotion.openingLimit]
/// at the most. Then its halves pull the page open. When the app was not ready
/// the page behind them is the chat list with its rows still to come, and says
/// so; after [SakinaMotion.openingPatience] it says that Sakina did not open.
///
/// With reduced motion the mark stands still and the pages change at once.
class SakinaOpening<T extends Object> extends StatefulWidget {
  const SakinaOpening({
    super.key,
    required this.start,
    required this.look,
    required this.builder,
  });

  final SakinaStart<T> start;
  final OpeningLook look;
  final Widget Function(BuildContext context, T got) builder;

  /// As large as in the launch pictures, see tools/android/make-icons.mjs.
  static const double mark = 84;

  @override
  State<SakinaOpening<T>> createState() => _SakinaOpeningState<T>();
}

/// What the mark does.
enum _Doing { pours, gathers, parts, flies, gone }

class _SakinaOpeningState<T extends Object> extends State<SakinaOpening<T>>
    with TickerProviderStateMixin {
  /// A round of the mark, for as long as it pours.
  late final _round =
      AnimationController(vsync: this, duration: SakinaMotion.charkhRound);

  /// The way of what comes after it.
  late final _way = AnimationController(vsync: this);
  late final _step = Listenable.merge([_round, _way]);

  final _seats = _Seats();

  _Doing _doing = _Doing.pours;

  /// How far the ink had run when the mark was called to rest.
  double _left = 0;

  /// Where the mark flies to.
  Rect? _seat;

  /// The app, built once: it is a whole tree, and nothing here changes it.
  Widget? _app;

  Timer? _limit;
  Timer? _patience;
  bool _late = false;
  bool _lost = false;

  /// The page that waited still lies over the app, which is not drawn yet.
  bool _covers = false;

  SakinaStart<T> get _start => widget.start;

  @override
  void initState() {
    super.initState();
    _start.addListener(_heard);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _begin();
    });
  }

  @override
  void dispose() {
    _start.removeListener(_heard);
    _limit?.cancel();
    _patience?.cancel();
    _round.dispose();
    _way.dispose();
    _seats.dispose();
    super.dispose();
  }

  /// The mark is on the screen; from here the time counts.
  void _begin() {
    if (_start.got != null || _start.failed) return _heard();
    if (!SakinaMotion.reduced(context)) _round.repeat();
    _limit = Timer(SakinaMotion.openingLimit, () => _turnTo(() => _late = true));
    _patience = Timer(SakinaMotion.openingPatience, () => _turnTo(() => _lost = true));
  }

  void _heard() {
    if (!mounted) return;
    if (_start.got == null && !_start.failed) return;
    _limit?.cancel();
    _patience?.cancel();
    if (_start.failed) return _turnTo(() => _lost = true);
    _turnTo(() => _covers = _late || _lost);
    if (_covers) _whenDrawn(() => setState(() => _covers = false));
  }

  /// Puts another page behind the mark and, when it is drawn, opens it.
  void _turnTo(VoidCallback what) {
    setState(what);
    if (_doing != _Doing.pours) return;
    _whenDrawn(() => unawaited(_open()));
  }

  /// The first frame of a page is the heavy one, and the frame after it has what
  /// was left for later. [then] comes when both are done.
  void _whenDrawn(VoidCallback then) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) then();
        })
        ..scheduleFrame();
    });
  }

  Future<void> _open() async {
    if (!mounted || _doing != _Doing.pours) return;
    if (SakinaMotion.reduced(context)) return _done();

    _left = PouringMark.pouredAt(_round.value);
    _round.stop();
    _doing = _Doing.gathers;
    if (_left != _left.roundToDouble()) await _go(SakinaMotion.openingGather);
    if (!mounted) return;

    // On a page that says why there is no app the mark stays where it is.
    if (_start.got == null && !(_late && widget.look.knownPerson)) return _done();

    _seat = _start.got == null ? null : _seats.taken();
    if (_seat != null) {
      _doing = _Doing.flies;
      await _go(SakinaMotion.openingFlight + SakinaMotion.openingAfter);
    } else {
      _doing = _Doing.parts;
      await _go(SakinaMotion.openingParts);
    }
    _done();
  }

  Future<void> _go(Duration time) async {
    _way.duration = time;
    await _way.forward(from: 0).orCancel.catchError((_) {});
  }

  void _done() {
    if (!mounted) return;
    _seats.away = false;
    setState(() => _doing = _Doing.gone);
  }

  void _again() {
    setState(() {
      _late = _lost = false;
      _doing = _Doing.pours;
      _round.value = 0;
      _seats.away = true;
    });
    _start.again();
    _begin();
  }

  @override
  Widget build(BuildContext context) {
    final got = _start.got;
    final option = SakinaThemes.byId(widget.look.theme) ??
        (MediaQuery.platformBrightnessOf(context) == Brightness.dark
            ? SakinaThemes.systemDark
            : SakinaThemes.systemLight);
    final theme = SakinaThemes.of(option);
    final palette = theme.extension<SakinaPalette>()!;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (got != null)
            RepaintBoundary(
              key: const ValueKey('app'),
              child: _app ??= _SeatsScope(
                seats: _seats,
                child: widget.builder(context, got),
              ),
            ),
          if (got == null || _covers)
            RepaintBoundary(
              key: const ValueKey('waits'),
              child: _late || _lost
                  ? _Behind(
                      look: widget.look,
                      theme: theme,
                      child: _lost
                          ? _NotOpened(onRetry: _again)
                          : widget.look.knownPerson
                              ? const _ChatsToCome()
                              : const _Standing(),
                    )
                  : ColoredBox(color: palette.ground),
            ),
          if (_doing != _Doing.gone)
            IgnorePointer(
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: theme.appBarTheme.systemOverlayStyle!,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _OpeningPainter(
                      step: _step,
                      state: this,
                      ground: palette.ground,
                      ink: palette.accent,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The ground with the mark on it, on the way from the one page to the other.
class _OpeningPainter extends CustomPainter {
  _OpeningPainter({
    required Listenable step,
    required this.state,
    required this.ground,
    required this.ink,
  }) : super(repaint: step);

  final _SakinaOpeningState<Object> state;
  final Color ground;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: SakinaOpening.mark,
      height: SakinaOpening.mark,
    );
    final way = state._way.value;
    final rest = state._left.roundToDouble();

    void half(SakinaMarkHalf half, Rect box) =>
        SakinaMark.paint(canvas, box, ink: ink, poured: rest, half: half);

    switch (state._doing) {
      case _Doing.pours:
        canvas.drawColor(ground, BlendMode.src);
        SakinaMark.paint(
          canvas,
          box,
          ink: ink,
          poured: PouringMark.pouredAt(state._round.value),
        );

      case _Doing.gathers:
        final near = SakinaMotion.settle.transform(way);
        canvas.drawColor(ground, BlendMode.src);
        SakinaMark.paint(
          canvas,
          box,
          ink: ink,
          poured: state._left + (rest - state._left) * near,
        );

      case _Doing.parts:
        final far =
            SakinaMotion.openingCurve.transform(way) * (size.height + box.height) / 2;
        final middle = size.height / 2;
        final paint = Paint()..color = ground;
        canvas
          ..drawRect(Rect.fromLTRB(0, -far, size.width, middle - far), paint)
          ..drawRect(
            Rect.fromLTRB(0, middle + far, size.width, size.height + far),
            paint,
          );
        half(SakinaMarkHalf.above, box.translate(0, -far));
        half(SakinaMarkHalf.below, box.translate(0, far));

      case _Doing.flies:
        final all = SakinaMotion.openingFlight + SakinaMotion.openingAfter;
        final now = way * all.inMicroseconds;
        double after(Duration wait, Duration time, Curve curve) => curve.transform(
              ((now - wait.inMicroseconds) / time.inMicroseconds).clamp(0.0, 1.0),
            );
        // The name comes up when the halves are nearly beside it.
        final page = after(
          SakinaMotion.openingAfter * 3,
          SakinaMotion.openingParts,
          SakinaMotion.settle,
        );
        canvas.drawColor(ground.withValues(alpha: 1 - page), BlendMode.srcOver);
        for (final (wait, part) in [
          (SakinaMotion.openingAfter, SakinaMarkHalf.below),
          (Duration.zero, SakinaMarkHalf.above),
        ]) {
          final way = after(wait, SakinaMotion.openingFlight, SakinaMotion.flightCurve);
          half(part, Rect.lerp(box, state._seat, way)!);
        }

      case _Doing.gone:
        break;
    }
  }

  @override
  bool shouldRepaint(_OpeningPainter old) => true;
}

// ---------------------------------------------------------------------------
// The mark's place on the first page
// ---------------------------------------------------------------------------

/// The mark of the page that comes first on a new phone. The one that opens the
/// app flies here, and until it is there this place is empty.
class OpeningSeat extends StatefulWidget {
  const OpeningSeat({super.key, required this.child});

  /// A [SakinaMark].
  final Widget child;

  @override
  State<OpeningSeat> createState() => _OpeningSeatState();
}

class _OpeningSeatState extends State<OpeningSeat> {
  _Seats? _seats;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _seats = context.getInheritedWidgetOfExactType<_SeatsScope>()?.seats;
    _seats?.seat = this;
  }

  @override
  void dispose() {
    if (_seats?.seat == this) _seats?.seat = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seats = _seats;
    if (seats == null) return widget.child;
    return ListenableBuilder(
      listenable: seats,
      builder: (context, child) => Opacity(opacity: seats.away ? 0 : 1, child: child),
      child: widget.child,
    );
  }
}

class _Seats extends ChangeNotifier {
  _OpeningSeatState? seat;

  /// The mark is still on its way.
  bool get away => _away;
  bool _away = true;
  set away(bool value) {
    if (value == _away) return;
    _away = value;
    notifyListeners();
  }

  /// Where the mark goes on the screen, and null when nobody waits for it.
  Rect? taken() {
    final box = seat?.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

class _SeatsScope extends InheritedWidget {
  const _SeatsScope({required this.seats, required super.child});

  final _Seats seats;

  @override
  bool updateShouldNotify(_SeatsScope old) => old.seats != seats;
}

// ---------------------------------------------------------------------------
// What stands behind it while there is no app
// ---------------------------------------------------------------------------

/// A page in the colours, the language and the letters of the app.
class _Behind extends StatelessWidget {
  const _Behind({required this.look, required this.theme, required this.child});

  final OpeningLook look;
  final ThemeData theme;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final language = look.language;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      themeAnimationStyle: AnimationStyle.noAnimation,
      localizationsDelegates: localizationDelegates,
      supportedLocales: L10n.supportedLocales,
      locale: language == null ? null : Locale(language),
      builder: (context, child) => SakinaReduceMotion(
        child: SakinaTextSize(choice: look.textSize, child: child!),
      ),
      home: child,
    );
  }
}

/// The chat list as it will stand, with its rows still to come.
class _ChatsToCome extends StatelessWidget {
  const _ChatsToCome();

  static const int _rows = 8;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    // Drawn as they will be, and not for a finger: there is nothing to open yet.
    Widget icon(IconData icon) => SizedBox.square(
          dimension: 48,
          child: Icon(icon, size: 24, color: palette.ink),
        );
    final apple = isApple(context);
    final media = MediaQuery.of(context);
    final covers = SakinaTabBar.covers(context);
    return AbsorbPointer(
      child: Scaffold(
        extendBody: apple,
        body: MediaQuery(
          data: media.copyWith(
            padding: media.padding.copyWith(bottom: covers),
            viewPadding: media.viewPadding.copyWith(bottom: covers),
          ),
          child: SakinaPage(
            large: true,
            title: SakinaTitle(l10n.t('kit.tab.chats')),
            actions: [
              icon(SakinaIcons.search),
              if (apple) icon(SakinaIcons.newChat),
            ],
            slivers: const [
              SliverToBoxAdapter(child: ChatListSkeleton(rows: _rows, says: false)),
            ],
            foot: SakinaFoot(
              raised: true,
              children: [FootWords(title: l10n.t('kit.loading'))],
            ),
          ),
        ),
        bottomNavigationBar: ExcludeSemantics(
          child: SakinaTabBar(
            tabs: [
              for (final section in sakinaSections)
                SakinaTab(
                  id: section.id,
                  icon: section.icon,
                  selectedIcon: section.selectedIcon,
                  label: l10n.t(section.labelKey),
                ),
            ],
            current: 0,
            position: kAlwaysDismissedAnimation,
            onTap: (_) {},
            small: const AlwaysStoppedAnimation(false),
            onOpen: () {},
          ),
        ),
      ),
    );
  }
}

/// The mark in the middle of the page and something under it. It is where the
/// mark was that moved.
class _UnderMark extends StatelessWidget {
  const _UnderMark({required this.children, this.foot});

  final List<Widget> children;
  final Widget? foot;

  @override
  Widget build(BuildContext context) {
    final side = SakinaPageSides.of(context);
    final foot = this.foot;
    return Scaffold(
      backgroundColor: SakinaPalette.of(context).ground,
      body: LayoutBuilder(
        builder: (context, room) => Stack(
          children: [
            const Positioned.fill(
              child: Center(
                child: ExcludeSemantics(child: SakinaMark(size: SakinaOpening.mark)),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: (room.maxHeight + SakinaOpening.mark) / 2 + SakinaSpace.x16,
              bottom: 0,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.symmetric(horizontal: side),
                      child: Semantics(
                        container: true,
                        liveRegion: true,
                        child: Column(spacing: SakinaSpace.x8, children: children),
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        side,
                        SakinaSpace.x8,
                        side,
                        SakinaSpace.x16,
                      ),
                      child: foot ?? const SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nobody is signed in, so no chats are coming.
class _Standing extends StatelessWidget {
  const _Standing();

  @override
  Widget build(BuildContext context) => _UnderMark(
        children: [
          Text(
            L10n.of(context).t('kit.loading'),
            textAlign: TextAlign.center,
            style: SakinaType.body.copyWith(color: SakinaPalette.of(context).ink2),
          ),
        ],
      );
}

/// What is on the phone could not be read.
class _NotOpened extends StatelessWidget {
  const _NotOpened({required this.onRetry});

  final VoidCallback onRetry;

  /// Words of one sentence stay together on a tablet.
  static const double _measure = 420;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    return _UnderMark(
      foot: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _measure),
        child: SakinaButton(
          label: l10n.t('kit.retry'),
          kind: SakinaButtonKind.filled,
          onPressed: onRetry,
        ),
      ),
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.t('opening.failed.title'),
            textAlign: TextAlign.center,
            textScaler: SakinaTextSize.capped(context, SakinaTextSize.largeTitleCap),
            style: SakinaType.title.copyWith(color: palette.ink),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _measure),
          child: Text(
            l10n.t('opening.failed.body'),
            textAlign: TextAlign.center,
            style: SakinaType.body.copyWith(color: palette.ink2),
          ),
        ),
      ],
    );
  }
}
