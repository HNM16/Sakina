// MOTION: ENTRANCE — a row that a new message takes up the list arrives at its
// place: it only moves, once, and nothing is laid out on the way.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../../l10n.dart';
import '../../../../models.dart';
import '../../../../motion.dart';
import '../../../icons.dart';
import '../../section.dart';
import 'chat_menu.dart';
import 'chat_row.dart';
import 'list_actions.dart';
import 'swipe_row.dart';

/// The order of the list: the pinned first, then by the last message or what
/// was last typed. In the archive nothing is pinned.
List<ChatSummary> chatOrder(
  Iterable<ChatSummary> chats,
  Draft? Function(String chatId) draftOf, {
  bool pins = true,
}) {
  int at(ChatSummary chat) {
    final said = chat.lastMessage?.createdAt.millisecondsSinceEpoch ?? 0;
    final typed = draftOf(chat.id)?.at.millisecondsSinceEpoch ?? 0;
    return math.max(said, typed);
  }

  final keyed = [for (final chat in chats) (chat, at(chat))];
  keyed.sort((a, b) {
    if (pins && a.$1.pinned != b.$1.pinned) return a.$1.pinned ? -1 : 1;
    final later = b.$2.compareTo(a.$2);
    return later != 0 ? later : a.$1.id.compareTo(b.$1.id);
  });
  return [for (final entry in keyed) entry.$1];
}

/// Keeps the order rows had when a finger came: none of them changes places
/// under it. One that leaves the list leaves at once, and a new one waits.
class StillOrder {
  int _fingers = 0;
  List<String> _order = const [];

  /// Something waits for the finger to be lifted.
  bool _held = false;

  List<ChatSummary> apply(List<ChatSummary> sorted) {
    var shown = sorted;
    _held = false;
    if (_fingers > 0 && _order.isNotEmpty) {
      final now = {for (final chat in sorted) chat.id: chat};
      shown = [
        for (final id in _order)
          if (now[id] != null) now[id]!,
      ];
      _held = shown.length != sorted.length;
      for (var i = 0; !_held && i < shown.length; i++) {
        _held = shown[i].id != sorted[i].id;
      }
    }
    _order = [for (final chat in shown) chat.id];
    return shown;
  }
}

/// Counts the fingers on what is under it, and builds it again when the last one
/// is lifted and something was waiting for that.
class StillUnderFinger extends StatefulWidget {
  const StillUnderFinger({super.key, required this.builder});

  final Widget Function(BuildContext context, StillOrder still) builder;

  @override
  State<StillUnderFinger> createState() => _StillUnderFingerState();
}

class _StillUnderFingerState extends State<StillUnderFinger> {
  final _still = StillOrder();

  void _lifted(PointerEvent event) {
    _still._fingers = math.max(0, _still._fingers - 1);
    if (_still._fingers == 0 && _still._held) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _still._fingers += 1,
        onPointerUp: _lifted,
        onPointerCancel: _lifted,
        child: Builder(
          builder: (context) => widget.builder(context, _still),
        ),
      );
}

/// The rows of the list, or of the archive.
///
/// A row is built again only when what it shows changes: a message that comes
/// builds its chat's row and no other.
class ChatSliver extends StatefulWidget {
  const ChatSliver({
    super.key,
    required this.scope,
    required this.chats,
    this.archived = false,
    this.picked,
    this.onToggle,
    this.onPickMore,
  });

  final SectionScope scope;

  /// In the order they stand in.
  final List<ChatSummary> chats;

  /// These are the chats put aside.
  final bool archived;

  /// The chosen ones while chats are being chosen, null otherwise.
  final Set<String>? picked;
  final void Function(String chatId)? onToggle;

  /// Starts choosing several, with this one chosen.
  final void Function(String chatId)? onPickMore;

  @override
  State<ChatSliver> createState() => _ChatSliverState();
}

class _ChatSliverState extends State<ChatSliver>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(vsync: this, value: 1);

  /// How high each row was last laid out, and from how far off each one that
  /// is on its way comes.
  final _heights = <String, double>{};
  final _from = <String, double>{};

  final _rows = <String, (ChatRowData, Widget)>{};

  /// As far as a row is seen to come. One from far down comes from just beyond
  /// the screen.
  static const double _farthest = 640;

  Map<String, int> _places(List<ChatSummary> chats) =>
      {for (var i = 0; i < chats.length; i++) chats[i].id: i};

  List<double> _tops(List<ChatSummary> chats) {
    var at = 0.0;
    return [
      for (final chat in chats)
        (at += _heights[chat.id] ?? ListChatRow.least) -
            (_heights[chat.id] ?? ListChatRow.least),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A row that was kept says its words in the language it was built in.
    _rows.clear();
  }

  @override
  void didUpdateWidget(ChatSliver old) {
    super.didUpdateWidget(old);
    _look(old.chats, widget.chats);
  }

  /// Sets on their way the rows that changed places with others. A row that
  /// only closes up after one that left does not move.
  void _look(List<ChatSummary> before, List<ChatSummary> after) {
    final were = _places(before);
    final still = [
      for (final chat in after)
        if (were.containsKey(chat.id)) were[chat.id]!,
    ];
    var changed = false;
    for (var i = 1; i < still.length; i++) {
      if (still[i] < still[i - 1]) changed = true;
    }
    if (!changed || SakinaMotion.reduced(context)) return;

    final oldTops = _tops(before);
    final newTops = _tops(after);
    _from.clear();
    for (var i = 0; i < after.length; i++) {
      final was = were[after[i].id];
      if (was == null) continue;
      final off = (oldTops[was] - newTops[i]).clamp(-_farthest, _farthest);
      if (off.abs() > .5) _from[after[i].id] = off;
    }
    _move.duration = SakinaMotion.travel;
    _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  ChatSummary? _chat(String id) =>
      widget.scope.repository.chats.where((chat) => chat.id == id).firstOrNull;

  void _tap(String id) {
    if (widget.picked != null) {
      widget.onToggle!(id);
    } else {
      widget.scope.pages.chat(context, widget.scope, id);
    }
  }

  void _hold(BuildContext pressed, String id) {
    if (widget.picked != null) return widget.onToggle!(id);
    final chat = _chat(id);
    if (chat == null) return;
    showChatMenu(
      pressed,
      widget.scope,
      chat,
      onPickMore:
          widget.onPickMore == null ? null : () => widget.onPickMore!(id),
    );
  }

  /// The row of [chat]: the one it had when nothing in it changed.
  Widget _row(L10n l10n, ChatSummary chat) {
    final data = ChatRowData.of(
      l10n,
      widget.scope.repository,
      chat,
      archived: widget.archived,
      picked: widget.picked?.contains(chat.id),
    );
    final held = _rows[chat.id];
    if (held != null && held.$1 == data) return held.$2;

    final id = chat.id;
    final actions = ListActions.of(context, widget.scope);
    final selecting = data.picked != null;
    final row = _Moved(
      key: ValueKey(id),
      id: id,
      move: _move,
      from: _from,
      heights: _heights,
      child: SwipeRow(
        icon: widget.archived ? SakinaIcons.unarchive : SakinaIcons.archive,
        label: l10n.t(widget.archived
            ? 'conversations.from_archive'
            : 'conversations.to_archive'),
        enabled: !selecting,
        onAct: () => widget.archived
            ? actions.bringBack([id])
            : actions.putAside([id]),
        child: ListChatRow(
          data: data,
          photos: widget.scope.photos,
          onTap: () => _tap(id),
          onHold: (pressed) => _hold(pressed, id),
          actions: selecting
              ? null
              : {
                  for (final item in actions.itemsFor(
                    id: id,
                    archived: widget.archived,
                    pinned: chat.pinned,
                    muted: chat.muted,
                    unread: chat.unread > 0,
                    canLeave: data.canLeave,
                    channel: data.channel,
                    onPickMore: widget.onPickMore == null
                        ? null
                        : () => widget.onPickMore!(id),
                  ))
                    CustomSemanticsAction(label: item.label): item.onTap,
                },
        ),
      ),
    );
    _rows[id] = (data, row);
    return row;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final chats = widget.chats;
    final places = _places(chats);
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) => _row(l10n, chats[index]),
        childCount: chats.length,
        addAutomaticKeepAlives: false,
        findChildIndexCallback: (key) =>
            key is ValueKey<String> ? places[key.value] : null,
      ),
    );
  }
}

/// Paints its row where it was and lets it come to where it is.
class _Moved extends SingleChildRenderObjectWidget {
  const _Moved({
    super.key,
    required this.id,
    required this.move,
    required this.from,
    required this.heights,
    required super.child,
  });

  final String id;
  final Animation<double> move;
  final Map<String, double> from;
  final Map<String, double> heights;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMoved(id, move, from, heights);
}

class _RenderMoved extends RenderProxyBox {
  _RenderMoved(this._id, this._move, this._from, this._heights);

  final String _id;
  final Animation<double> _move;
  final Map<String, double> _from;
  final Map<String, double> _heights;

  double get _off => _move.value >= 1
      ? 0
      : (_from[_id] ?? 0) * (1 - SakinaMotion.settle.transform(_move.value));

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _move.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _move.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void performLayout() {
    super.performLayout();
    _heights[_id] = size.height;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      super.paint(context, offset.translate(0, _off));

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.translateByDouble(0, _off, 0, 1);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintOffset(
        offset: Offset(0, _off),
        position: position,
        hitTest: (result, at) => super.hitTestChildren(result, position: at),
      );
}
