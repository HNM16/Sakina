// MOTION: GESTURE — the title of a page and the ground under its header follow
// the finger that scrolls; nothing moves by itself.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../layout.dart';
import '../motion.dart';
import '../text_size.dart';
import '../theme.dart';
import 'button.dart';
import 'field.dart';
import 'glass.dart';
import 'icons.dart';
import 'moving.dart';
import 'notice.dart';
import 'row.dart';

/// What a page stands on.
enum SakinaGround {
  /// Rows on the ground of the app.
  list,

  /// Messages, on the tone that is theirs.
  chat,

  /// One thing on an empty page. Its header never takes a tone of its own.
  plain,
}

/// The title of a page, and who or what the page is about.
@immutable
class SakinaTitle {
  const SakinaTitle(this.text, {this.sub, this.face, this.onTap, this.label});

  final String text;

  /// A line under it. What follows its last no-break space is never cut.
  final String? sub;

  /// Before the title, 40 high. On an iPhone the two stand on one piece of
  /// glass then, and the face is made smaller, on the narrowest phones more.
  final Widget? face;
  final VoidCallback? onTap;

  /// Said by a screen reader in place of [text] and [sub].
  final String? label;
}

/// A page of the app: its header, what is scrolled under it, and what stands at
/// its foot.
///
/// On Android the header is a bar on the ground of the page, which takes the
/// tone of a bar once something has scrolled under it. On an iPhone there is no
/// bar: the buttons are pieces of glass, the page runs on under them and only
/// thickens there. With [large] the title of the page is large; on an iPhone it
/// goes up with the page and a small one takes its place.
///
/// The [slivers] are scrolled by [controller], or by the page's own primary
/// controller when there is none, and are wide as one column on a wide screen.
/// Without a [leading] there is an arrow back when there is a page below.
///
/// [foot] is a [SakinaFoot], or something that draws its own ground and keeps
/// clear of `MediaQuery.paddingOf(context).bottom` itself, as the field of a
/// chat does. It stands over the keyboard. A bare [SakinaButton] is put on a
/// [SakinaFoot].
class SakinaPage extends StatelessWidget {
  const SakinaPage({
    super.key,
    required this.title,
    this.large = false,
    this.actions = const [],
    this.leading,
    this.banner,
    required List<Widget> this.slivers,
    this.foot,
    this.floating,
    this.controller,
    this.ground = SakinaGround.list,
  }) : body = null;

  /// For a [body] that scrolls by itself or does not scroll. What the header,
  /// the banner and the foot cover of it is in `MediaQuery.paddingOf(context)`.
  const SakinaPage.fixed({
    super.key,
    required this.title,
    this.actions = const [],
    this.leading,
    this.banner,
    required Widget this.body,
    this.foot,
    this.ground = SakinaGround.list,
  })  : large = false,
        slivers = null,
        floating = null,
        controller = null;

  final SakinaTitle title;
  final bool large;
  final List<Widget> actions;
  final Widget? leading;

  /// Under the header, over everything that is scrolled.
  final Widget? banner;
  final List<Widget>? slivers;
  final Widget? body;
  final Widget? foot;

  /// A [SakinaFab].
  final Widget? floating;
  final ScrollController? controller;
  final SakinaGround ground;

  /// What the last row keeps clear of a [SakinaFab]: its height, and the space
  /// over it and under it.
  static const double _floatingRoom = 88;

  @override
  Widget build(BuildContext context) => _PageFrame(page: this);
}

class _PageFrame extends StatefulWidget {
  const _PageFrame({required this.page});

  final SakinaPage page;

  @override
  State<_PageFrame> createState() => _PageFrameState();
}

class _PageFrameState extends State<_PageFrame> {
  /// How far the page has been scrolled from its beginning.
  final _gone = ValueNotifier<double>(0);

  /// How much of the end of the page a notice covers.
  final _room = ValueNotifier<double>(0);

  @override
  void dispose() {
    _gone.dispose();
    _room.dispose();
    super.dispose();
  }

  bool _scrolled(ScrollMetrics metrics) {
    if (metrics.axis != Axis.vertical || !metrics.hasPixels) return false;
    _gone.value = metrics.axisDirection == AxisDirection.up
        ? math.max(0, metrics.maxScrollExtent - metrics.pixels)
        : math.max(0, metrics.pixels - metrics.minScrollExtent);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final ground = switch (page.ground) {
      SakinaGround.chat => palette.chat,
      _ => palette.ground,
    };

    var foot = page.foot;
    if (foot is SakinaButton) foot = SakinaFoot(children: [foot]);

    final body = NotificationListener<ScrollMetricsNotification>(
      onNotification: (at) => at.depth == 0 && _scrolled(at.metrics),
      child: NotificationListener<ScrollNotification>(
        onNotification: (at) => at.depth == 0 && _scrolled(at.metrics),
        child: page.body ?? _Scrolled(page: page, room: _room),
      ),
    );

    // Every part is the same widget for every height of the keyboard, so that
    // the keyboard only gives them other places.
    final parts = [
      LayoutId(
        id: _Part.body,
        // Over what tells it of the bars, so that something that lights up in
        // the page is not a reason to lay the page out.
        child: RepaintBoundary(
          child: _UnderBars(
            // Behind the bars nothing of the page is a copy of them.
            child: RepaintBoundary(child: body),
          ),
        ),
      ),
      LayoutId(
        id: _Part.floor,
        child: SakinaFloor(room: _room),
      ),
      if (foot != null)
        LayoutId(
          id: _Part.foot,
          child: _FootGround(
            ground: ground,
            apple: apple,
            chat: page.ground == SakinaGround.chat,
            child: SakinaFootScope(child: foot),
          ),
        ),
      if (page.floating != null && !apple)
        LayoutId(
          id: _Part.floating,
          child: _Lifted(by: _room, child: page.floating!),
        ),
      LayoutId(
        id: _Part.top,
        child: _Top(page: page, gone: _gone, ground: ground),
      ),
    ];

    return _OverKeyboard(
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).appBarTheme.systemOverlayStyle ??
            SystemUiOverlayStyle.light,
        // For the tap on the clock of an iPhone, which goes to the top. The page
        // does the rest itself: a foot of a Scaffold stays under the keyboard.
        child: Scaffold(
          backgroundColor: ground,
          resizeToAvoidBottomInset: false,
          body: Builder(
            builder: (context) {
              final keyboard = _Keyboard.heightOf(context);
              final edge = MediaQuery.paddingOf(context);
              return CustomMultiChildLayout(
                delegate: _PageLayout(
                  apple: apple,
                  keyboard: keyboard,
                  end: keyboard > 0 ? 0 : edge.bottom,
                  side: math.max(
                        SakinaSpace.x16,
                        SakinaPageSides.of(context) - SakinaSpace.x16,
                      ) +
                      edge.right,
                ),
                children: parts,
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Tells the parts of a page how high the keyboard is in a way only those hear
/// of who ask for it. To everything else there is none: it is the page that
/// makes room for it.
class _OverKeyboard extends StatelessWidget {
  const _OverKeyboard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return _Keyboard(
      height: media.viewInsets.bottom,
      child: MediaQuery(
        data: media.copyWith(
          viewInsets: media.viewInsets.copyWith(bottom: 0),
          padding: media.padding.copyWith(
            bottom: math.max(media.padding.bottom, media.viewPadding.bottom),
          ),
        ),
        child: child,
      ),
    );
  }
}

enum _Asked { height, up }

class _Keyboard extends InheritedModel<_Asked> {
  const _Keyboard({required this.height, required super.child});

  final double height;

  static double heightOf(BuildContext context) =>
      InheritedModel.inheritFrom<_Keyboard>(context, aspect: _Asked.height)!.height;

  /// Whether there is one at all.
  static bool isUp(BuildContext context) =>
      (InheritedModel.inheritFrom<_Keyboard>(context, aspect: _Asked.up)?.height ?? 0) > 0;

  @override
  bool updateShouldNotify(_Keyboard old) => old.height != height;

  @override
  bool updateShouldNotifyDependent(_Keyboard old, Set<_Asked> asked) =>
      asked.contains(_Asked.height) && old.height != height ||
      asked.contains(_Asked.up) && (old.height > 0) != (height > 0);
}

enum _Part { body, floor, foot, floating, top }

/// How high the bars are is known once they are laid out, and the body is laid
/// out after them with that in its constraints.
class _BodyConstraints extends BoxConstraints {
  const _BodyConstraints({
    required super.maxWidth,
    required super.maxHeight,
    required this.top,
    required this.bottom,
  }) : super(minWidth: maxWidth, minHeight: maxHeight);

  final double top;
  final double bottom;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is _BodyConstraints &&
      other.top == top &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(super.hashCode, top, bottom);
}

class _PageLayout extends MultiChildLayoutDelegate {
  _PageLayout({
    required this.apple,
    required this.keyboard,
    required this.end,
    required this.side,
  });

  final bool apple;
  final double keyboard;

  /// What the phone itself, or the bar of tabs, covers of the end.
  final double end;

  /// From the right edge to the floating button.
  final double side;

  @override
  void performLayout(Size size) {
    final wide = BoxConstraints.tightFor(width: size.width);
    final top = layoutChild(
      _Part.top,
      wide.copyWith(maxHeight: size.height),
    ).height;
    positionChild(_Part.top, Offset.zero);

    final bottom = math.max(0.0, size.height - keyboard);
    var foot = 0.0;
    if (hasChild(_Part.foot)) {
      foot = layoutChild(
        _Part.foot,
        wide.copyWith(maxHeight: math.max(0, bottom - top)),
      ).height;
      positionChild(_Part.foot, Offset(0, bottom - foot));
    }
    final floor = foot > 0 ? bottom - foot : bottom - end;
    layoutChild(_Part.floor, wide.copyWith(maxHeight: 0));
    positionChild(_Part.floor, Offset(0, floor));
    if (hasChild(_Part.floating)) {
      final button = layoutChild(_Part.floating, BoxConstraints.loose(size));
      positionChild(
        _Part.floating,
        Offset(
          size.width - side - button.width,
          floor - SakinaSpace.x16 - button.height,
        ),
      );
    }

    // On an iPhone the page runs on under both, on Android it lies between.
    final from = apple ? 0.0 : top;
    final to = apple ? bottom : bottom - foot;
    layoutChild(
      _Part.body,
      _BodyConstraints(
        maxWidth: size.width,
        maxHeight: math.max(0, to - from),
        top: apple ? top : 0,
        bottom: foot > 0 ? (apple ? foot : 0) : end,
      ),
    );
    positionChild(_Part.body, Offset(0, from));
  }

  @override
  bool shouldRelayout(_PageLayout old) =>
      old.apple != apple ||
      old.keyboard != keyboard ||
      old.end != end ||
      old.side != side;
}

/// Tells the body what the bars cover of it.
class _UnderBars extends StatelessWidget {
  const _UnderBars({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final bars = constraints as _BodyConstraints;
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
                  padding: media.padding.copyWith(
                    top: bars.top,
                    bottom: bars.bottom,
                  ),
                ),
            child: child,
          );
        },
      );
}

/// The scrolled part of a page: the room of the bars, and the slivers between.
class _Scrolled extends StatelessWidget {
  const _Scrolled({required this.page, required this.room});

  final SakinaPage page;
  final ValueNotifier<double> room;

  @override
  Widget build(BuildContext context) {
    final covered = MediaQuery.paddingOf(context);
    final gutter = SakinaLayout.of(context).gutter;
    final aside = math.max(0.0, SakinaPageSides.of(context) - gutter);
    final floats = page.floating != null && !isApple(context);

    // The room of the bars is given here, once.
    return MediaQuery.removePadding(
      context: context,
      removeTop: true,
      removeBottom: true,
      child: CustomScrollView(
        controller: page.controller,
        primary: page.controller == null,
        slivers: [
          SliverPadding(padding: EdgeInsets.only(top: covered.top)),
          for (final sliver in page.slivers!)
            _InSight(
              bars: covered,
              sliver: aside > 0
                  ? SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: aside),
                      sliver: sliver,
                    )
                  : sliver,
            ),
          SliverToBoxAdapter(
            child: ValueListenableBuilder<double>(
              valueListenable: room,
              builder: (context, room, _) => SizedBox(
                height: covered.bottom +
                    room +
                    (floats ? SakinaPage._floatingRoom : SakinaSpace.x8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What is brought into view, the caret of a field or what a screen reader
/// stands on, comes to where no bar covers it.
class _InSight extends SingleChildRenderObjectWidget {
  const _InSight({required this.bars, required Widget sliver})
      : super(child: sliver);

  final EdgeInsets bars;

  @override
  _RenderSliverInSight createRenderObject(BuildContext context) =>
      _RenderSliverInSight(bars, SakinaMotion.duration(context));

  @override
  void updateRenderObject(BuildContext context, _RenderSliverInSight renderObject) =>
      renderObject
        ..bars = bars
        .._duration = SakinaMotion.duration(context);
}

class _RenderSliverInSight extends RenderProxySliver {
  _RenderSliverInSight(this.bars, this._duration);

  EdgeInsets bars;

  /// Whoever asks says whether it goes there or is there; how long the way
  /// takes is the page's. None where no movement is wanted.
  Duration _duration;

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    final part = rect ?? (descendant is RenderBox ? descendant.paintBounds : null);
    super.showOnScreen(
      descendant: descendant,
      rect: part == null
          ? null
          : Rect.fromLTRB(
              part.left,
              part.top - bars.top,
              part.right,
              part.bottom + bars.bottom,
            ),
      duration: duration == Duration.zero ? Duration.zero : _duration,
      curve: SakinaMotion.settle,
    );
  }
}

/// Goes up by as much as a notice needs, without being laid out for it.
class _Lifted extends StatelessWidget {
  const _Lifted({required this.by, required this.child});

  final ValueNotifier<double> by;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
        valueListenable: by,
        builder: (context, by, child) =>
            Transform.translate(offset: Offset(0, -by), child: child),
        child: child,
      );
}

/// The buttons at the foot of a page, under one another.
class SakinaFoot extends StatelessWidget {
  const SakinaFoot({super.key, this.raised = false, required this.children});

  /// On Android it takes the tone of a bar, for a page that runs on under it:
  /// that shows where the page ends. On an iPhone every page thickens there.
  final bool raised;
  final List<Widget> children;

  /// The most an iPhone keeps free for the line one goes home with.
  static const double _homeLine = 34;

  /// How much is free under the last of them: by the home line of an iPhone, and
  /// [plain] over the edge of an Android phone.
  static double under(BuildContext context, {double plain = SakinaSpace.x16}) {
    final media = MediaQuery.of(context);
    final end = media.padding.bottom;
    if (!isApple(context)) return plain + end;
    // Over the keys, and on a phone that has no room to spare, by less.
    final close = _Keyboard.isUp(context) || media.size.height <= 400;
    // What covers more than the home line does is the bar with the tabs.
    if (end > _homeLine) return end + SakinaSpace.x12;
    return close ? SakinaSpace.x8 : math.max(SakinaSpace.x16, end - 6);
  }

  /// How far from the sides they stand: with the rows of the page, and on an
  /// iPhone never nearer than 16.
  static double sideOf(BuildContext context) => isApple(context)
      ? math.max(SakinaSpace.x16, SakinaPageSides.of(context))
      : SakinaPageSides.of(context);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final side = sideOf(context);
    final foot = Padding(
      padding: EdgeInsets.fromLTRB(
        side + media.padding.left,
        SakinaSpace.x8,
        side + media.padding.right,
        under(context),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: SakinaSpace.x8,
        children: children,
      ),
    );
    return raised && !isApple(context)
        ? ColoredBox(color: SakinaPalette.of(context).bar, child: foot)
        : foot;
  }
}

/// What a foot stands on: the ground of the page, which on an iPhone thickens
/// over it, since the page runs on there.
class _FootGround extends StatelessWidget {
  const _FootGround({
    required this.ground,
    required this.apple,
    required this.chat,
    required this.child,
  });

  final Color ground;
  final bool apple;

  /// What stands at the foot of a chat is glass, and the chat is seen between
  /// its pieces: only the strip by the home line thickens.
  final bool chat;
  final Widget child;

  static const double _over = 20;

  /// How high that strip is, from the lower edge of the screen.
  static double homeLine(double end) => math.max(SakinaSpace.x8, end - 10) + 22;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Over a keyboard there is no line of the phone to keep clear of.
    final end = _Keyboard.isUp(context) ? 0.0 : media.padding.bottom;
    final strip = apple && chat ? homeLine(end) : null;
    return CustomPaint(
      painter: _EdgePainter(
        color: ground,
        from: apple ? -_over : 0,
        soft: apple ? strip ?? _over : 0,
        strip: strip,
        down: false,
      ),
      child: MediaQuery(
        data: media.copyWith(
          padding: media.padding.copyWith(top: 0, bottom: end),
        ),
        child: child,
      ),
    );
  }
}

/// Paints [color] over a bar and lets it go in [soft] pixels at one end.
class _EdgePainter extends CustomPainter {
  _EdgePainter({
    required this.color,
    required this.from,
    required this.soft,
    required this.down,
    this.strip,
    this.gone,
  }) : super(repaint: gone);

  final Color color;

  /// How far it reaches past the bar; negative over it, positive under it.
  final double from;
  final double soft;

  /// It is so high and stands on the lower edge, whatever the bar is.
  final double? strip;

  /// It hangs from the top of the screen, and is gone at its lower end.
  final bool down;

  /// Null: it is always there. Otherwise it comes over the first 16 pixels.
  final ValueNotifier<double>? gone;

  static const double _comes = 16;

  @override
  void paint(Canvas canvas, Size size) {
    final strength =
        gone == null ? 1.0 : (gone!.value / _comes).clamp(0.0, 1.0).toDouble();
    if (strength == 0) return;
    final box = down
        ? Rect.fromLTRB(0, 0, size.width, size.height + from)
        : Rect.fromLTRB(
            0,
            strip == null ? from : size.height - strip!,
            size.width,
            size.height,
          );
    final full = color.withValues(alpha: color.a * strength);
    final paint = Paint();
    if (soft == 0) {
      paint.color = full;
    } else {
      final clear = color.withValues(alpha: 0);
      final part = (soft / box.height).clamp(0.0, 1.0).toDouble();
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: down ? [full, full, clear] : [clear, full, full],
        stops: down ? [0, 1 - part, 1] : [0, part, 1],
      ).createShader(box);
    }
    canvas.drawRect(box, paint);
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.color != color ||
      old.from != from ||
      old.soft != soft ||
      old.strip != strip ||
      old.down != down ||
      old.gone != gone;
}

/// The header of a page and the banner under it.
class _Top extends StatelessWidget {
  const _Top({required this.page, required this.gone, required this.ground});

  final SakinaPage page;
  final ValueNotifier<double> gone;
  final Color ground;

  @override
  Widget build(BuildContext context) {
    final banner = page.banner == null
        ? null
        : MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: page.banner!,
          );
    return isApple(context)
        ? _AppleTop(page: page, gone: gone, ground: ground, banner: banner)
        : _AndroidTop(page: page, gone: gone, ground: ground, banner: banner);
  }
}

/// The header with the banner under it.
Widget _with(Widget header, Widget? banner) => banner == null
    ? header
    : Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [header, banner],
      );

/// The arrow back, where there is a page to go back to.
Widget? _leadingOf(BuildContext context, SakinaPage page) {
  if (page.leading != null) return page.leading;
  if (!(RouteHere.of(context)?.impliesAppBarDismissal ?? false)) return null;
  return SakinaIconButton(
    icon: isApple(context) ? SakinaIcons.backApple : SakinaIcons.back,
    label: L10n.of(context).t('kit.back'),
    onPressed: () => Navigator.of(context).maybePop(),
  );
}

/// The words of a title, and those under it.
class _TitleWords extends StatelessWidget {
  const _TitleWords({
    required this.title,
    required this.style,
    required this.cap,
    required this.quiet,
    this.centred = false,
    this.tight = false,
  });

  final SakinaTitle title;
  final TextStyle style;
  final double cap;
  final Color quiet;
  final bool centred;

  /// The two lines stand closer: beside a face.
  final bool tight;

  bool get _alone =>
      title.sub == null && title.face == null && style != SakinaType.large;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            centred ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(
            title.text,
            // The words of the app itself are never cut: on the narrowest
            // phones, in large letters, some of them need two lines.
            maxLines: _alone ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            textAlign: centred ? TextAlign.center : null,
            textScaler: SakinaTextSize.capped(context, cap),
            style: style.copyWith(
              color: SakinaPalette.of(context).ink,
              // An iPhone's header does not grow: two lines stand closer in it.
              height: centred && _alone ? 1.2 : null,
            ),
          ),
          if (title.sub != null)
            SakinaLine(
              title.sub!,
              textScaler:
                  SakinaTextSize.capped(context, SakinaTextSize.headerCap),
              style: SakinaType.sub
                  .copyWith(color: quiet, height: tight ? 1.3 : null),
            ),
        ],
      );
}

/// What a screen reader makes of a title: the name of the page, and something
/// to press when it opens a page of its own.
class _TitleMeaning extends StatelessWidget {
  const _TitleMeaning({required this.title, required this.child});

  final SakinaTitle title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        namesRoute: Theme.of(context).platform != TargetPlatform.iOS,
        label: title.label,
        excludeSemantics: title.label != null,
        child: child,
      );
}

class _AndroidTop extends StatefulWidget {
  const _AndroidTop({
    required this.page,
    required this.gone,
    required this.ground,
    required this.banner,
  });

  final SakinaPage page;
  final ValueNotifier<double> gone;
  final Color ground;
  final Widget? banner;

  @override
  State<_AndroidTop> createState() => _AndroidTopState();
}

class _AndroidTopState extends State<_AndroidTop>
    with SingleTickerProviderStateMixin {
  /// 0 on the ground of the page, 1 in the tone of a bar.
  late final _tone = AnimationController(vsync: this, value: _wanted);

  double get _wanted => switch (widget.page.ground) {
        SakinaGround.chat => 1,
        SakinaGround.plain => 0,
        SakinaGround.list => widget.gone.value > 0 ? 1 : 0,
      };

  @override
  void initState() {
    super.initState();
    widget.gone.addListener(_look);
  }

  @override
  void didUpdateWidget(_AndroidTop old) {
    super.didUpdateWidget(old);
    if (old.gone != widget.gone) {
      old.gone.removeListener(_look);
      widget.gone.addListener(_look);
    }
    _look();
  }

  double _going = -1;

  void _look() {
    final to = _wanted;
    if (to == _going || (_going < 0 && to == _tone.value)) return;
    _going = to;
    if (SakinaMotion.reduced(context)) {
      _tone.value = to;
    } else {
      _tone.animateTo(
        to,
        duration: SakinaMotion.base,
        curve: SakinaMotion.settle,
      );
    }
  }

  @override
  void dispose() {
    widget.gone.removeListener(_look);
    _tone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    final palette = SakinaPalette.of(context);
    final media = MediaQuery.of(context);
    final gutter = SakinaPageSides.of(context);
    final wide = gutter > SakinaLayout.of(context).gutter;
    final leading = _leadingOf(context, page);
    final title = page.title;

    Widget words = _TitleWords(
      title: title,
      style: page.large
          ? SakinaType.large
          : title.face != null
              ? SakinaType.row
              : SakinaType.title,
      cap: page.large ? SakinaTextSize.largeTitleCap : SakinaTextSize.headerCap,
      quiet: palette.ink2,
      tight: title.face != null,
    );
    if (title.face != null) {
      words = Row(
        spacing: SakinaSpace.x8,
        children: [
          ExcludeSemantics(child: title.face),
          Expanded(child: words),
        ],
      );
    }
    words = _TitleMeaning(title: title, child: words);
    if (title.onTap != null) {
      words = SakinaPress(
        onTap: title.onTap,
        tone: palette.pressed,
        corner: SakinaShape.of(context).control,
        held: SakinaShape.of(context).held,
        minimum: 0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: SakinaLayout.tapTarget),
          child: Align(
            alignment: Alignment.centerLeft,
            heightFactor: 1,
            child: words,
          ),
        ),
      );
    }

    // The arrow and the buttons have 12 of air round their icon, so on the
    // column of a wide screen they stand that much outside it.
    final side = wide ? gutter - SakinaSpace.x12 : SakinaSpace.x4;
    return CustomPaint(
      painter: _TonePainter(
        tone: _tone,
        ground: widget.ground,
        bar: palette.bar,
      ),
      child: SakinaBarTone(
          tone: _tone,
          child: _with(
              Padding(
                padding: EdgeInsets.only(
                  top: media.padding.top,
                  left: side + media.padding.left,
                  right: side + media.padding.right,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight:
                        SakinaLayout.barHeightFor(media.size, apple: false),
                  ),
                  child: Row(
                    children: [
                      if (leading != null) leading,
                      if (leading == null)
                        SizedBox(width: gutter - side)
                      else if (title.face == null)
                        const SizedBox(width: SakinaSpace.x4),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: SakinaSpace.x4),
                          child: words,
                        ),
                      ),
                      if (page.actions.isEmpty)
                        SizedBox(width: gutter - side)
                      else ...[
                        if (title.face == null)
                          const SizedBox(width: SakinaSpace.x4),
                        ...page.actions,
                      ],
                    ],
                  ),
                ),
              ),
              widget.banner)),
    );
  }
}

class _TonePainter extends CustomPainter {
  _TonePainter({required this.tone, required this.ground, required this.bar})
      : super(repaint: tone);

  final Animation<double> tone;
  final Color ground;
  final Color bar;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Color.lerp(ground, bar, tone.value)!,
      );

  @override
  bool shouldRepaint(_TonePainter old) =>
      old.tone != tone || old.ground != ground || old.bar != bar;
}

class _AppleTop extends StatelessWidget {
  const _AppleTop({
    required this.page,
    required this.gone,
    required this.ground,
    required this.banner,
  });

  final SakinaPage page;
  final ValueNotifier<double> gone;
  final Color ground;
  final Widget? banner;

  static const double _largeHeight = 64;
  static const double _side = 16;
  static const double _gap = 8;

  /// A button is this much larger to a finger than the piece that is drawn.
  static const double _air =
      (SakinaLayout.tapTarget - SakinaIconButton.piece) / 2;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final media = MediaQuery.of(context);
    final gutter = SakinaPageSides.of(context);
    final side = math.max(_side, gutter);
    final quiet = SakinaGlass.quiet(context);
    final title = page.title;
    final leading = _leadingOf(context, page);
    final onGlass = title.face != null;

    final lead = leading == null
        ? null
        : SakinaPlateScope(plate: SakinaPlate.alone, child: leading);
    final end = _Pieces(actions: page.actions);
    // What the buttons take past the pieces they are drawn as.
    final endAir = _air * page.actions.length;
    final endWidth = page.actions.isEmpty
        ? 0.0
        : SakinaIconButton.piece * page.actions.length;

    final small = _TitleMeaning(
      title: title,
      child: _TitleWords(
        title: title,
        style: SakinaType.title,
        cap: SakinaTextSize.centredTitleCap,
        quiet: quiet,
        centred: true,
      ),
    );

    final Widget row;
    if (onGlass) {
      row = Row(
        children: [
          if (lead != null) ...[lead, const SizedBox(width: _gap - _air)],
          Expanded(child: _Who(title: title, quiet: quiet)),
          if (page.actions.isNotEmpty) ...[
            SizedBox(width: _gap - endAir),
            end,
          ],
        ],
      );
    } else {
      row = Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (page.large)
            Positioned.fill(
              right: endWidth + _gap,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _Goes(
                  gone: gone,
                  large: true,
                  still: SakinaMotion.reduced(context),
                  child: _TitleMeaning(
                    title: title,
                    child: _TitleWords(
                      title: SakinaTitle(title.text),
                      style: SakinaType.large,
                      cap: SakinaTextSize.largeTitleCap,
                      quiet: quiet,
                    ),
                  ),
                ),
              ),
            ),
          Positioned.fill(
            child: _Middle(
              start: lead == null ? 0 : SakinaIconButton.piece + _gap,
              end: endWidth == 0 ? 0 : endWidth + _gap,
              child: page.large
                  ? ExcludeSemantics(
                      child: _Goes(
                        gone: gone,
                        large: false,
                        still: SakinaMotion.reduced(context),
                        child: small,
                      ),
                    )
                  : title.onTap == null
                      ? small
                      : SakinaPress(
                          onTap: title.onTap,
                          tone: palette.ink.withValues(
                              alpha: SakinaIconButton.fill(context)),
                          corner: SakinaIconButton.piece / 2,
                          minimum: SakinaLayout.tapTarget,
                          child: small,
                        ),
            ),
          ),
          // What a finger finds goes past the drawn piece on both sides.
          if (lead != null)
            Positioned(
              left: -_air,
              top: 0,
              bottom: 0,
              child: Center(widthFactor: 1, child: lead),
            ),
          Positioned(
            right: -endAir,
            top: 0,
            bottom: 0,
            child: Center(widthFactor: 1, child: end),
          ),
        ],
      );
    }

    final under = onGlass
        ? SakinaSpace.x4
        : title.sub != null
            ? 18.0
            : 14.0;
    final height = page.large ? _largeHeight : SakinaLayout.barHeight;

    return CustomPaint(
      painter: _EdgePainter(
        color: ground,
        from: under,
        // Where every word stands on glass the page is seen between the pieces
        // and only goes towards the phone's own clock.
        soft: onGlass && !MediaQuery.highContrastOf(context)
            ? double.infinity
            : under,
        down: true,
        gone: page.ground == SakinaGround.chat ? null : gone,
      ),
      child: _with(
          Padding(
            padding: EdgeInsets.only(top: media.padding.top),
            child: ClipRect(
              // The large title goes away under the clock, not over it. What a
              // piece of glass throws under itself is not cut.
              clipper: const _FromTop(),
              child: ConstrainedBox(
                // Beside a face the two lines may need more in large letters.
                constraints: BoxConstraints(
                  minHeight: height,
                  maxHeight: onGlass ? double.infinity : height,
                ),
                child: Padding(
                  padding: EdgeInsets.only(
                    left: (onGlass
                            ? side - (lead == null ? 0 : _air)
                            : page.large && lead == null
                                ? gutter
                                : side) +
                        media.padding.left,
                    right:
                        (onGlass ? side - endAir : side) + media.padding.right,
                  ),
                  child: row,
                ),
              ),
            ),
          ),
          banner),
    );
  }
}

class _FromTop extends CustomClipper<Rect> {
  const _FromTop();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, 0, size.width * 2, size.height + 60);

  @override
  bool shouldReclip(_FromTop old) => false;
}

/// The buttons of an iPhone's header: one is a round piece of glass, two and
/// more share a piece.
class _Pieces extends StatelessWidget {
  const _Pieces({required this.actions});

  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    if (actions.length == 1) {
      return SakinaPlateScope(plate: SakinaPlate.alone, child: actions.single);
    }
    const air = _AppleTop._air;
    final aside = air * actions.length;
    return Stack(
      children: [
        Positioned.fill(
          left: aside,
          right: aside,
          top: air,
          bottom: air,
          child: const SakinaGlass(
            borderRadius:
                BorderRadius.all(Radius.circular(SakinaIconButton.piece / 2)),
            child: SizedBox.expand(),
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (index, action) in actions.indexed)
              SakinaPlateScope(
                plate: SakinaPlate.shared,
                // Each is 48 to a finger, and drawn 44 from the next.
                lean: air * (actions.length - 1 - index * 2),
                child: action,
              ),
          ],
        ),
      ],
    );
  }
}

/// Who a chat is with, on a piece of glass that takes the room between the
/// arrow and the buttons.
class _Who extends StatelessWidget {
  const _Who({required this.title, required this.quiet});

  final SakinaTitle title;
  final Color quiet;

  static const double _narrow = 360;
  static const double _face = 36;
  static const double _smallFace = 32;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final narrow = MediaQuery.sizeOf(context).width < _narrow;
    final corners = BorderRadius.circular(SakinaIconButton.piece / 2);
    final face = narrow ? _smallFace : _face;

    final words = Padding(
      padding: narrow
          ? const EdgeInsets.fromLTRB(6, 2, 10, 2)
          : const EdgeInsets.fromLTRB(4, 2, 14, 2),
      child: Row(
        spacing: SakinaSpace.x8,
        children: [
          ExcludeSemantics(
            child: SizedBox.square(
              dimension: face,
              child: FittedBox(child: title.face),
            ),
          ),
          Expanded(
            child: _TitleWords(
              title: title,
              style: SakinaType.row,
              cap: SakinaTextSize.headerCap,
              quiet: quiet,
              tight: true,
            ),
          ),
        ],
      ),
    );

    // 44 is drawn, 48 can be hit.
    return SakinaPress(
      onTap: title.onTap,
      button: title.onTap != null,
      grow: 1.02,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: _AppleTop._air),
        child: SakinaGlass(
          borderRadius: corners,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(minHeight: SakinaIconButton.piece),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: palette.ink),
              child: _TitleMeaning(title: title, child: words),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts a title in the middle of the header where there is room for it there,
/// and otherwise as near to it as what stands beside it allows.
class _Middle extends StatelessWidget {
  const _Middle({
    required this.start,
    required this.end,
    required this.child,
  });

  final double start;
  final double end;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomSingleChildLayout(
        delegate: _MiddleLayout(start, end),
        child: child,
      );
}

class _MiddleLayout extends SingleChildLayoutDelegate {
  const _MiddleLayout(this.start, this.end);

  final double start;
  final double end;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(0, constraints.maxWidth - start - end),
        maxHeight: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
        ((size.width - childSize.width) / 2)
            .clamp(start, math.max(start, size.width - end - childSize.width))
            .toDouble(),
        (size.height - childSize.height) / 2,
      );

  @override
  bool shouldRelayout(_MiddleLayout old) =>
      old.start != start || old.end != end;
}

/// A title that goes or comes as the page is scrolled. It is painted higher and
/// fainter: it is neither built nor laid out again for that.
class _Goes extends SingleChildRenderObjectWidget {
  const _Goes({
    required this.gone,
    required this.large,
    required this.still,
    required super.child,
  });

  final ValueNotifier<double> gone;

  /// The large one, which goes, and not the small one, which comes.
  final bool large;

  /// The one takes the place of the other, and nothing moves.
  final bool still;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGoes(gone, large: large, still: still);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderGoes)
        ..gone = gone
        ..large = large
        ..still = still;
}

class _RenderGoes extends RenderProxyBox {
  _RenderGoes(this._gone, {required bool large, required bool still})
      : _large = large,
        _still = still;

  ValueNotifier<double> _gone;
  set gone(ValueNotifier<double> value) {
    if (value == _gone) return;
    if (attached) {
      _gone.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _gone = value;
    markNeedsPaint();
  }

  bool _large;
  set large(bool value) {
    if (value == _large) return;
    _large = value;
    markNeedsPaint();
  }

  bool _still;
  set still(bool value) {
    if (value == _still) return;
    _still = value;
    markNeedsPaint();
  }

  /// The large one has gone by here, in pixels, and is out of the way.
  static const double _way = 44;
  static const double _switches = 32;

  double get _strength {
    final gone = _gone.value;
    if (_still) return (gone < _switches) == _large ? 1 : 0;
    if (!_large) return ((gone - 28) / 24).clamp(0.0, 1.0).toDouble();
    final left = ((36 - gone) / 24).clamp(0.0, 1.0).toDouble();
    return left * left;
  }

  double get _up => _large && !_still ? -math.min(_gone.value, _way) : 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _gone.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _gone.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final alpha = (_strength * 255).round();
    if (alpha == 0 || child == null) return;
    final at = offset + Offset(0, _up);
    if (alpha == 255) {
      context.paintChild(child!, at);
    } else {
      context.pushOpacity(
        Offset.zero,
        alpha,
        (context, _) => context.paintChild(child!, at),
      );
    }
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) =>
      transform.translateByDouble(0, _up, 0, 1);

  @override
  bool hitTestSelf(Offset position) => false;
}
