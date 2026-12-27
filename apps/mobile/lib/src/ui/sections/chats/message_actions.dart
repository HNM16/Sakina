import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n.dart';
import '../../../layout.dart';
import '../../../motion.dart';
import '../../../theme.dart';

/// What a long press on a message can offer.
///
/// Only what works for the message pressed is shown: words can be copied where
/// there are words, a message that did not go can be sent again or deleted.
/// Forward and reactions are D2 and D5 in `docs/BACKLOG.md` and will slot in
/// beside these — the menu is built as a list so another entry costs nothing.
enum MessageAction { reply, copy, retry, delete }

/// A long-press menu that lifts the message off a blurred page.
///
/// The pattern is iOS's context menu and Telegram's message menu, and it is
/// worth copying precisely because it solves a real problem: it shows *which*
/// message the actions apply to. A plain bottom sheet loses that — you long-
/// press one bubble in a fast-moving group, the list scrolls, and the sheet is
/// now about a message you cannot see.
///
/// So the pressed bubble is redrawn in place over the blur, and everything else
/// recedes. With nothing to offer, nothing opens.
Future<MessageAction?> showMessageActions(
  BuildContext context, {
  required Widget bubble,
  required Rect anchor,
  required bool canReply,
  bool canCopy = true,
  bool canRetry = false,
  bool canDelete = false,
}) {
  final actions = [
    if (canReply) MessageAction.reply,
    if (canCopy) MessageAction.copy,
    if (canRetry) MessageAction.retry,
    if (canDelete) MessageAction.delete,
  ];
  if (actions.isEmpty) return Future.value();

  SakinaHaptics.pressed(context);

  return Navigator.of(context, rootNavigator: true).push<MessageAction>(
    _MessageActionsRoute(
      bubble: bubble,
      anchor: anchor,
      actions: actions,
      // Captured here: the route builds outside the caller's subtree, so
      // Theme, Directionality and L10n have to be carried across rather than
      // looked up on the other side.
      theme: Theme.of(context),
      l10n: L10n.of(context),
      reduced: SakinaMotion.reduced(context),
    ),
  );
}

class _MessageActionsRoute extends PopupRoute<MessageAction> {
  _MessageActionsRoute({
    required this.bubble,
    required this.anchor,
    required this.actions,
    required this.theme,
    required this.l10n,
    required this.reduced,
  });

  final Widget bubble;
  final Rect anchor;
  final List<MessageAction> actions;
  final ThemeData theme;
  final L10n l10n;
  final bool reduced;

  @override
  Color? get barrierColor => null; // the blur is the barrier

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => l10n.t('kit.close');

  @override
  Duration get transitionDuration =>
      reduced ? Duration.zero : SakinaMotion.travel;

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
      Animation<double> _) {
    return Theme(
      data: theme,
      child: _MessageActionsLayer(
        bubble: bubble,
        anchor: anchor,
        actions: actions,
        l10n: l10n,
        animation: animation,
      ),
    );
  }
}

class _MessageActionsLayer extends StatelessWidget {
  const _MessageActionsLayer({
    required this.bubble,
    required this.anchor,
    required this.actions,
    required this.l10n,
    required this.animation,
  });

  final Widget bubble;
  final Rect anchor;
  final List<MessageAction> actions;
  final L10n l10n;
  final Animation<double> animation;

  (IconData, String) _face(MessageAction action) => switch (action) {
        MessageAction.reply => (Icons.reply, l10n.t('kit.reply')),
        MessageAction.copy => (Icons.copy_outlined, l10n.t('conversations.copy')),
        MessageAction.retry => (Icons.refresh, l10n.t('kit.retry')),
        MessageAction.delete => (
            Icons.delete_outline,
            l10n.t('conversations.delete')
          ),
      };

  @override
  Widget build(BuildContext context) {
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final shape = SakinaShape.of(context);
    final screen = MediaQuery.of(context).size;
    final curved =
        CurvedAnimation(parent: animation, curve: SakinaMotion.settle);

    // The menu goes below the bubble when there is room and above when there is
    // not, so a message near the bottom of the screen does not push its own
    // menu off it.
    final rowHeight = math.max(SakinaLayout.tapTarget,
        MediaQuery.textScalerOf(context).scale(16) * 1.5 + 16);
    final menuHeight = actions.length * rowHeight;
    final below = anchor.bottom + 10;
    final fitsBelow =
        below + menuHeight < screen.height - layout.safeArea.bottom;
    final menuTop = fitsBelow ? below : anchor.top - menuHeight - 10;
    final highest = layout.safeArea.top + 8;
    final lowest = math.max(highest, screen.height - menuHeight - 8);

    return AnimatedBuilder(
      animation: curved,
      builder: (context, _) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: BackdropFilter(
                filter: ImageFilter.blur(
                  sigmaX: 14 * curved.value,
                  sigmaY: 14 * curved.value,
                ),
                child: ColoredBox(
                  // A tint under the blur. Blur alone does not separate a light
                  // bubble from a light page, and this menu has to work in both
                  // themes.
                  color: palette.scrim.withValues(
                      alpha: palette.scrim.a * curved.value.clamp(0.0, 1.0)),
                ),
              ),
            ),
          ),

          // The message itself, redrawn where it already was and lifted very
          // slightly. Any more scale and it stops being the same object.
          Positioned(
            left: anchor.left,
            top: anchor.top,
            width: anchor.width,
            child: Transform.scale(
              scale: 1 + 0.03 * curved.value,
              alignment: Alignment.center,
              // The chat's own text styles, with nothing painted behind.
              child: Material(
                type: MaterialType.transparency,
                child: IgnorePointer(child: bubble),
              ),
            ),
          ),

          Positioned(
            left: layout.gutter,
            right: layout.gutter,
            top: menuTop.clamp(highest, lowest),
            child: Opacity(
              opacity: curved.value.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.94 + 0.06 * curved.value,
                alignment:
                    fitsBelow ? Alignment.topCenter : Alignment.bottomCenter,
                child: Material(
                  color: palette.menu,
                  borderRadius: BorderRadius.circular(shape.control),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final action in actions)
                        InkWell(
                          onTap: () => Navigator.of(context).pop(action),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                                minHeight: SakinaLayout.tapTarget),
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: layout.gutter, vertical: 8),
                              child: Row(
                                children: [
                                  Icon(
                                    _face(action).$1,
                                    size: 20,
                                    color: action == MessageAction.delete
                                        ? palette.lossInk
                                        : palette.ink2,
                                  ),
                                  SizedBox(width: layout.gutter * 0.75),
                                  Expanded(
                                    child: Text(
                                      _face(action).$2,
                                      style: action == MessageAction.delete
                                          ? TextStyle(color: palette.lossInk)
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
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

/// Wraps a message so a long press opens [showMessageActions].
///
/// Measures its own position at press time rather than caching it, because in a
/// live conversation the list has almost certainly moved since it was built.
class LongPressActions extends StatefulWidget {
  const LongPressActions({
    super.key,
    required this.child,
    required this.canReply,
    required this.onReply,
    required this.copyText,
    this.onRetry,
    this.onDelete,
  });

  final Widget child;
  final bool canReply;
  final VoidCallback onReply;

  /// Null when there is nothing to copy — a photo with no caption.
  final String? copyText;

  /// Set for a message of mine that did not go.
  final VoidCallback? onRetry;
  final VoidCallback? onDelete;

  @override
  State<LongPressActions> createState() => _LongPressActionsState();
}

class _LongPressActionsState extends State<LongPressActions> {
  bool get _canCopy => widget.copyText?.isNotEmpty ?? false;

  bool get _offersSomething =>
      widget.canReply ||
      _canCopy ||
      widget.onRetry != null ||
      widget.onDelete != null;

  Future<void> _open() async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;

    final origin = box.localToGlobal(Offset.zero);
    final anchor = origin & box.size;

    final action = await showMessageActions(
      context,
      bubble: widget.child,
      anchor: anchor,
      canReply: widget.canReply,
      canCopy: _canCopy,
      canRetry: widget.onRetry != null,
      canDelete: widget.onDelete != null,
    );
    if (!mounted || action == null) return;

    switch (action) {
      case MessageAction.reply:
        widget.onReply();
      case MessageAction.retry:
        widget.onRetry?.call();
      case MessageAction.delete:
        widget.onDelete?.call();
      case MessageAction.copy:
        final text = widget.copyText;
        if (text != null && text.isNotEmpty) {
          await Clipboard.setData(ClipboardData(text: text));
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(L10n.of(context).t('conversations.copied'))),
            );
          }
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: _offersSomething ? _open : null,
      behavior: HitTestBehavior.opaque,
      child: widget.child,
    );
  }
}
