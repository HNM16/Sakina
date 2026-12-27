// MOTION: GESTURE — the list goes to the end with what its reader has written.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../../models.dart';
import '../../../motion.dart';

/// The messages of a chat, built from the newest upwards.
///
/// The end of the conversation is where the list begins, so a chat opens at its
/// newest message without knowing how high the others are, the keyboard comes up
/// under it, and only what can be seen is ever built.
///
/// Somebody who reads further up stays where they are. What comes meanwhile is
/// put into a part of its own below them, which grows downwards: [_from] is the
/// message the two parts meet at. At the end there is one part again.
class ConversationList extends StatefulWidget {
  const ConversationList({
    super.key,
    required this.messages,
    required this.itemBuilder,
    required this.onOlder,
    this.header,
  });

  /// Oldest first. A list that has changed is a new list.
  final List<Message> messages;

  /// The row of the message with this place in [messages]. Its key is the
  /// message's `clientId`.
  final Widget Function(BuildContext context, int index) itemBuilder;

  /// The oldest message is near. Called again and again while it is.
  final VoidCallback onOlder;

  /// Stands above the oldest message.
  final Widget? header;

  @override
  State<ConversationList> createState() => ConversationListState();
}

class ConversationListState extends State<ConversationList> {
  /// This near the end the reader is at the end, and this near the oldest
  /// message the ones before it are asked for.
  static const double _near = 160;

  static const double _edge = 8;

  static const _headerKey = ValueKey('header');

  final _controller = ScrollController();
  final _before = GlobalKey();
  GlobalKey _after = GlobalKey();
  static const _center = ValueKey('before');

  bool _atEnd = true;

  /// The reader has moved since [_atEnd] was settled.
  bool _moved = false;

  /// The last message of the upper part, or null when all are in it.
  String? _from;

  /// How many messages are in the upper part.
  late int _above = widget.messages.length;

  /// The places of the messages by their ids, read when somebody asks.
  Map<String, int>? _places;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onScroll() {
    final position = _controller.position;
    // Only a finger decides it again. What comes in at either end moves the
    // ends, not the reader.
    if (position.userScrollDirection != ScrollDirection.idle) _moved = true;
    if (position.maxScrollExtent - position.pixels <= _near) widget.onOlder();
  }

  @override
  void didUpdateWidget(ConversationList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.messages, widget.messages)) return;
    _places = null;
    // Not while it moves: how far away the end is, is known once what came into
    // view has been laid out.
    if (_moved && _controller.hasClients) {
      final position = _controller.position;
      _atEnd = position.pixels - position.minScrollExtent < _near;
    }
    _moved = false;
    if (_atEnd || !_controller.hasClients) {
      _join();
    } else {
      _hold(oldWidget.messages);
    }
  }

  // ------------------------------------------------------------------- the end

  /// One part, with its end in view.
  void _join() {
    final from = _from;
    _from = null;
    _above = widget.messages.length;
    if (!_controller.hasClients) return;
    final position = _controller.position;
    if (from != null) {
      position.correctPixels(math.max(0, position.pixels - position.minScrollExtent));
    }
    if (!position.isScrollingNotifier.value) position.correctPixels(0);
  }

  /// Goes to the newest message, from wherever the reader is, and stays there
  /// with those that follow.
  void toEnd() {
    _atEnd = true;
    _moved = false;
    if (!_controller.hasClients) return;
    final position = _controller.position;
    // From far up only the last of the way is seen, so that no more is built
    // than is looked at.
    final way = math.min(
      position.pixels - position.minScrollExtent,
      position.viewportDimension,
    );
    if (_from != null) {
      setState(() {
        _from = null;
        _above = widget.messages.length;
      });
      position.correctPixels(way);
    } else if (way < position.pixels) {
      position.jumpTo(way);
    }
    if (way <= 0) return;
    if (SakinaMotion.reduced(context)) {
      position.jumpTo(0);
      return;
    }
    unawaited(position.animateTo(
      0,
      duration: SakinaMotion.travel,
      curve: SakinaMotion.settle,
    ));
  }

  // ----------------------------------------------------------- somebody further up

  /// Leaves every message that is on the screen where it stands.
  void _hold(List<Message> old) {
    final now = widget.messages;
    final place = _placeOf(_from);
    final above = _from == null ? now.length : (place ?? -1) + 1;

    var same = above > 0;
    // The one that holds the others: the lowest that can be seen, or else the
    // nearest to what can. Rows far out of sight can still be built, and what
    // stood between them and the reader may be what has changed.
    ({String id, double under, double off})? held;
    for (final row in _rows()) {
      final was = row.above ? _above - 1 - row.index : _above + row.index;
      if (was < 0 || was >= old.length) continue; // the header
      final id = old[was].clientId;
      final would = row.above ? above - 1 - row.index : above + row.index;
      same = same && would >= 0 && would < now.length && now[would].clientId == id;
      if (_placeOf(id) == null) continue;
      if (held == null ||
          row.off < held.off ||
          row.off == held.off && row.under < held.under) {
        held = (id: id, under: row.under, off: row.off);
      }
    }
    if (same) {
      _above = above;
    } else if (held != null) {
      _from = held.id;
      _above = _placeOf(held.id)! + 1;
      // Everything below it is out of sight and is counted from another message
      // now, so none of what was measured there holds.
      _after = GlobalKey();
      _controller.position.correctPixels(-held.under);
    } else {
      // Nothing of what was read is left.
      _atEnd = true;
      _join();
    }
  }

  /// The rows that are built, how far each one's lower edge is above the lower
  /// edge of the list, and how far the row is out of sight.
  Iterable<({bool above, int index, double under, double off})> _rows() sync* {
    final position = _controller.position;
    final pixels = position.pixels;
    for (final above in [true, false]) {
      final list = (above ? _before : _after).currentContext?.findRenderObject();
      if (list is! RenderSliverMultiBoxAdaptor) continue;
      final padding = above && _from == null ? _edge : 0.0;
      for (var row = list.firstChild; row != null; row = list.childAfter(row)) {
        final at = list.childScrollOffset(row);
        if (at == null) continue;
        final height = row.size.height;
        final under = above ? padding + at - pixels : -(at + height) - pixels;
        yield (
          above: above,
          index: list.indexOf(row),
          under: under,
          off: math.max(
            0,
            math.max(-(under + height), under - position.viewportDimension),
          ),
        );
      }
    }
  }

  int? _placeOf(String? id) => id == null ? null : (_places ??= {
        for (final (place, message) in widget.messages.indexed) message.clientId: place,
      })[id];

  // -------------------------------------------------------------------------------

  int? _find(Key key, {required bool above}) {
    if (key == _headerKey) return above ? _above : null;
    final place = key is ValueKey<String> ? _placeOf(key.value) : null;
    if (place == null || (place < _above) != above) return null;
    return above ? _above - 1 - place : place - _above;
  }

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    final below = widget.messages.length - _above;

    // Keeping what is out of sight alive costs memory on a phone that has
    // little of it, and buys nothing: it is cheap to build from what is held.
    return CustomScrollView(
      controller: _controller,
      reverse: true,
      center: _center,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.only(bottom: _from == null ? 0 : _edge),
          sliver: SliverList.builder(
            key: _after,
            itemCount: below,
            addAutomaticKeepAlives: false,
            findChildIndexCallback: (key) => _find(key, above: false),
            itemBuilder: (context, index) =>
                widget.itemBuilder(context, _above + index),
          ),
        ),
        SliverPadding(
          key: _center,
          padding: EdgeInsets.only(top: _edge, bottom: _from == null ? _edge : 0),
          sliver: SliverList.builder(
            key: _before,
            itemCount: _above + (header == null ? 0 : 1),
            addAutomaticKeepAlives: false,
            findChildIndexCallback: (key) => _find(key, above: true),
            itemBuilder: (context, index) => index == _above
                ? KeyedSubtree(key: _headerKey, child: header!)
                : widget.itemBuilder(context, _above - 1 - index),
          ),
        ),
      ],
    );
  }
}
