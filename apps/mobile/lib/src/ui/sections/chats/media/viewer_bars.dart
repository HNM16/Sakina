// The bars of the viewer. On Android they are dark bars; on an iPhone the
// picture runs on under them, and they are glass over a soft shade.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../text_size.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../glass.dart';
import '../../../icons.dart';
import '../../../notice.dart';

/// How strong the dark is that words lie on over a photo.
const double _shade = .7;

/// The way out, who sent it and when, and at most one thing to do.
class ViewerHeader extends StatelessWidget {
  const ViewerHeader({
    super.key,
    required this.title,
    required this.sub,
    required this.onClose,
    this.action,
  });

  final String title;
  final String sub;
  final VoidCallback onClose;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final edge = MediaQuery.paddingOf(context);
    final cap = apple ? SakinaTextSize.centredTitleCap : SakinaTextSize.headerCap;

    final words = Semantics(
      header: true,
      namesRoute: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: apple ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: SakinaTextSize.capped(context, cap),
            style: SakinaType.title.copyWith(color: palette.onViewer),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: SakinaTextSize.capped(context, SakinaTextSize.headerCap),
            style: SakinaType.sub.copyWith(color: palette.onViewer.withValues(alpha: .8)),
          ),
        ],
      ),
    );

    final back = SakinaIconButton(
      icon: apple ? SakinaIcons.backApple : SakinaIcons.back,
      label: L10n.of(context).t('kit.close'),
      onPressed: onClose,
      color: palette.onViewer,
    );
    // A button is 48 to a finger and drawn 44 on an iPhone, and only its sign is
    // drawn on Android: what is seen of it starts where every page starts.
    final side = SakinaPageSides.of(context) - (apple ? 2 : SakinaSpace.x12);
    final row = Padding(
      padding: EdgeInsets.fromLTRB(
        edge.left + side,
        edge.top + (apple ? SakinaSpace.x4 : 0),
        edge.right + side,
        apple ? SakinaSpace.x4 : 0,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: apple ? SakinaLayout.tapTarget : 56),
        child: Row(
          children: [
            SakinaPlateScope(plate: apple ? SakinaPlate.alone : null, child: back),
            const SizedBox(width: SakinaSpace.x4),
            Expanded(child: words),
            const SizedBox(width: SakinaSpace.x4),
            if (action != null)
              SakinaPlateScope(plate: apple ? SakinaPlate.alone : null, child: action!)
            else if (apple)
              // So that the words stay in the middle.
              const SizedBox(width: SakinaLayout.tapTarget),
          ],
        ),
      ),
    );

    return CustomPaint(
      painter: _Shade(palette.viewer, soft: apple ? 32 : 0, down: true),
      child: row,
    );
  }
}

/// The dark the bars stand on: whole on Android, and thinner on an iPhone, where
/// it runs out over the picture in the last [soft] pixels.
class _Shade extends CustomPainter {
  const _Shade(this.color, {required this.soft, required this.down});

  final Color color;
  final double soft;

  /// Whether it runs out downwards.
  final bool down;

  @override
  void paint(Canvas canvas, Size size) {
    if (soft == 0) {
      canvas.drawRect(Offset.zero & size, Paint()..color = color);
      return;
    }
    final dark = color.withValues(alpha: _shade);
    final all = Rect.fromLTRB(0, down ? 0 : -soft, size.width, size.height + (down ? soft : 0));
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: down ? Alignment.bottomCenter : Alignment.topCenter,
          end: down ? Alignment.topCenter : Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0), dark, dark],
          stops: [0, soft / all.height, 1],
        ).createShader(all),
    );
  }

  @override
  bool shouldRepaint(_Shade old) =>
      old.color != color || old.soft != soft || old.down != down;
}

/// What was written with it, the line of a video, and what can be done.
class ViewerFoot extends StatelessWidget {
  const ViewerFoot({
    super.key,
    this.lost,
    this.caption,
    this.player,
    this.actions = const [],
    this.shown = true,
  });

  /// Why it is not here.
  final String? lost;
  final String? caption;
  final Widget? player;
  final List<Widget> actions;

  /// Whether the [actions] can be seen. They keep their room until then, so that
  /// nothing jumps when the photo is here.
  final bool shown;

  /// The lines of a caption that are seen before it scrolls.
  static const int lines = 9;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final media = MediaQuery.of(context);
    final scale = media.textScaler;
    final words = SakinaType.body.copyWith(color: palette.onViewer);
    final sides = SakinaPageSides.of(context);
    final inner = apple ? SakinaSpace.x4 : SakinaSpace.x8;
    final side = apple || sides > SakinaSpace.x16 ? sides : SakinaSpace.x8;

    Widget said(Widget child) => Padding(
          padding: EdgeInsets.fromLTRB(inner, 0, inner, SakinaSpace.x12),
          child: child,
        );

    final column = Padding(
      padding: EdgeInsets.fromLTRB(
        side + media.padding.left,
        SakinaSpace.x12,
        side + media.padding.right,
        SakinaSpace.x12 + media.padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (lost != null)
            said(Semantics(liveRegion: true, child: Text(lost!, style: words))),
          if (caption != null)
            said(ConstrainedBox(
              constraints: BoxConstraints(
                // A long one does not take the picture.
                maxHeight: math.min(scale.scale(22) * lines, media.size.height / 3),
              ),
              child: SingleChildScrollView(child: Text(caption!, style: words)),
            )),
          if (player != null)
            Padding(
              padding: const EdgeInsets.only(bottom: SakinaSpace.x12),
              // On an iPhone the line and its button are one piece of glass.
              child: apple
                  ? SakinaGlass(
                      borderRadius: BorderRadius.circular(25),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(1, 1, 8, 1),
                        child: player,
                      ),
                    )
                  : player,
            ),
          if (actions.isNotEmpty)
            Visibility(
              visible: shown,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: LayoutBuilder(builder: (context, box) {
                // Side by side while both words fit, one over the other when
                // the text is large.
                final beside = box.maxWidth >=
                    actions.length * scale.scale(140) + (actions.length - 1) * SakinaSpace.x8;
                return Flex(
                  direction: beside ? Axis.horizontal : Axis.vertical,
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                      beside ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
                  spacing: SakinaSpace.x8,
                  children: [
                    for (final action in actions)
                      if (beside) Expanded(child: action) else action,
                  ],
                );
              }),
            ),
        ],
      ),
    );

    return CustomPaint(
      painter: _Shade(palette.viewer, soft: apple ? 40 : 0, down: false),
      child: SizedBox(width: double.infinity, child: column),
    );
  }
}

/// The bars of an iPhone lie over the stage, and the stage hears how much of it
/// they cover. On Android it has what is between them.
class ViewerFrame extends StatelessWidget {
  const ViewerFrame({
    super.key,
    required this.header,
    required this.foot,
    required this.stage,
  });

  final Widget header;
  final Widget foot;
  final Widget Function(BuildContext context, Size room, double above, double below) stage;

  @override
  Widget build(BuildContext context) => CustomMultiChildLayout(
        delegate: _FrameLayout(over: isApple(context)),
        children: [
          LayoutId(
            id: _Part.stage,
            child: LayoutBuilder(
              builder: (context, box) => switch (box) {
                _StageRoom(:final above, :final below) =>
                  stage(context, box.biggest, above, below),
                _ => const SizedBox.shrink(),
              },
            ),
          ),
          LayoutId(id: _Part.header, child: header),
          LayoutId(id: _Part.foot, child: foot),
        ],
      );
}

enum _Part { stage, header, foot }

class _StageRoom extends BoxConstraints {
  _StageRoom(super.size, this.above, this.below) : super.tight();

  final double above;
  final double below;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is _StageRoom &&
      other.above == above &&
      other.below == below;

  @override
  int get hashCode => Object.hash(super.hashCode, above, below);
}

class _FrameLayout extends MultiChildLayoutDelegate {
  _FrameLayout({required this.over});

  final bool over;

  @override
  void performLayout(Size size) {
    final wide = BoxConstraints(
      minWidth: size.width,
      maxWidth: size.width,
      maxHeight: size.height,
    );
    final above = layoutChild(_Part.header, wide).height;
    final below = layoutChild(_Part.foot, wide).height;
    layoutChild(
      _Part.stage,
      over
          ? _StageRoom(size, above, below)
          : _StageRoom(
              Size(size.width, math.max(0, size.height - above - below)), 0, 0),
    );
    positionChild(_Part.stage, Offset(0, over ? 0 : above));
    positionChild(_Part.header, Offset.zero);
    positionChild(_Part.foot, Offset(0, size.height - below));
  }

  @override
  bool shouldRelayout(_FrameLayout old) => old.over != over;
}
