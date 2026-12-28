// MOTION: GESTURE — the list goes to the end, or to a message, because its
// reader pressed for it.
// MOTION: ENTRANCE — a message of one's own comes up out of the field, and what
// stood there goes up with it as one block. Nothing else in a chat moves.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../../models.dart';
import '../../../motion.dart';
import '../../../still.dart';
import '../../../theme.dart';

/// Where a chat opens when it is not at its newest message, or where it is taken
/// to. A new one takes the list there.
@immutable
class ConversationStart {
  /// The top of the row stands under the upper edge, but for the first [gap] of
  /// it: that much of the row is empty.
  const ConversationStart.top(this.id, {this.gap = 0}) : middle = false;

  /// The message stands in the middle.
  const ConversationStart.middle(this.id)
      : middle = true,
        gap = 0;

  /// The `clientId` of the message.
  final String id;
  final bool middle;
  final double gap;
}

/// The messages of a chat, built from the newest upwards.
///
/// The end of the conversation is where the list begins, so a chat opens at its
/// newest message without knowing how high the others are, the keyboard comes up
/// under it, and only what can be seen is ever built.
///
/// Somebody who reads further up stays where they are. What comes meanwhile is
/// put into a part of its own below them, which grows downwards: [_from] is the
/// message the two parts meet at. At the end there is one part again. A chat
/// that opens at an old message has the two parts from the beginning.
class ConversationList extends StatefulWidget {
  const ConversationList({
    super.key,
    required this.messages,
    required this.itemBuilder,
    required this.onOlder,
    this.header,
    this.start,
    this.more = false,
    this.onNewer,
    this.onSeen,
    this.away,
    this.rises,
    this.covered = EdgeInsets.zero,
    this.note,
    this.noteHeight = 0,
  });

  /// Oldest first. A list that has changed is a new list.
  final List<Message> messages;

  /// The row of the message with this place in [messages].
  final Widget Function(BuildContext context, int index) itemBuilder;

  /// The oldest message is near. Called again and again while it is.
  final VoidCallback onOlder;

  /// Stands above the oldest message.
  final Widget? header;

  /// Null: at the newest message.
  final ConversationStart? start;

  /// There are newer messages than the last of these, and they are not here.
  /// The end of the list is then not the end of the chat, and nobody is held at
  /// it.
  final bool more;

  /// The last of these is near while there are [more].
  final VoidCallback? onNewer;

  /// The place of the lowest message that is on the screen, whenever it may have
  /// become another one.
  final ValueChanged<int>? onSeen;

  /// Told whether the reader is far enough from the newest message to want a way
  /// back to it.
  final ValueNotifier<bool>? away;

  /// Whether a message that has just come at the end is the reader's own, sent
  /// from here: it comes up out of the field, and the list goes to it.
  final bool Function(Message message)? rises;

  /// What lies over the list at its edges.
  final EdgeInsets covered;

  /// Stands under the newest message and does not take part in its rise: the
  /// message comes up from behind it.
  final Widget? note;

  /// How high [note] is.
  final double noteHeight;

  @override
  State<ConversationList> createState() => ConversationListState();
}

class ConversationListState extends State<ConversationList>
    with SingleTickerProviderStateMixin {
  /// This near the end the reader is at the end: what comes takes them along.
  static const double _near = 24;

  /// This near the oldest message, or the newest that is here, the ones beyond
  /// it are asked for. It is more on a tall phone.
  static const double _soon = 160;

  /// This far from the end the way back to it is offered.
  static const double _far = 160;

  static const double _edge = 8;

  static const _headerKey = ValueKey('header');

  /// No message has it: all of them are in the lower part.
  static const _none = '';

  late final _controller = _Controller(this);
  final _before = GlobalKey();
  GlobalKey _after = GlobalKey();
  final _center = GlobalKey();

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
    _rising = AnimationController(vsync: this, duration: SakinaMotion.rise)
      ..addListener(_onRise)
      ..addStatusListener((status) {
        if (status.isCompleted) _up = false;
      });
    _onItsWay = Crossing(_rising, small: true);
    final start = widget.start;
    if (start != null && _splitAt(start.id)) _placing = _Placing(start);
  }

  bool _fresh = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_fresh) return;
    _fresh = false;
    if (_placing != null || SakinaMotion.reduced(context)) return;
    // The first message of a chat: nothing stood there before it.
    if (_risen(const []) case final last?) _riseFrom = (id: last, top: null);
  }

  @override
  void dispose() {
    _onItsWay.dispose();
    _rising.dispose();
    _controller.dispose();
    super.dispose();
  }

  ScrollPosition? get _position =>
      _controller.hasClients ? _controller.position : null;

  void _onScroll() {
    // Only a finger decides it again. What comes in at either end moves the
    // ends, not the reader.
    if (_controller.position.userScrollDirection != ScrollDirection.idle) {
      _moved = true;
    }
  }

  @override
  void didUpdateWidget(ConversationList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _follow(oldWidget);
    // What is written grows over the end, and takes the messages up with it.
    // Where the list is in one part its end is where it counts from, and it goes
    // by itself.
    final grown = _room - _under;
    if (grown != 0 && _from != null && _placing == null) {
      _position?.correctBy(-grown);
    }
  }

  void _follow(ConversationList oldWidget) {
    final start = widget.start;
    final asked = start != null && !identical(start, oldWidget.start);
    if (identical(oldWidget.messages, widget.messages)) {
      if (asked) _placeAt(start);
      return;
    }
    _places = null;
    // Not while it moves: how far away the end is, is known once what came into
    // view has been laid out.
    final position = _position;
    if (_moved && position != null) {
      _atEnd = position.pixels - position.minScrollExtent < _near;
    }
    _moved = false;
    if (asked && _placeAt(start)) return;
    if (_goingTo case final going? when _placeAt(going)) return;

    final risen = _risen(oldWidget.messages);
    if (risen != null) {
      _rise(oldWidget.messages, risen);
    } else if (position == null || _atEnd && !widget.more && !oldWidget.more) {
      final came = widget.messages.lastOrNull?.clientId !=
          oldWidget.messages.lastOrNull?.clientId;
      // What arrives while one's own comes up does not wait for it.
      if (came) _stay();
      if (!_up) _join();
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
    final position = _position;
    if (position == null) return;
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
    _goingTo = null;
    final position = _position;
    if (position == null || _up || _riseFrom != null) return;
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

  // ------------------------------------------------------------------ the rise

  late final AnimationController _rising;

  /// What lies under this page waits until a message is in its place.
  late final Crossing _onItsWay;

  /// One's own is coming up.
  bool _up = false;

  /// How far the block still had to go when it set out.
  double _way = 0;

  /// A row that stood there before, and how far its upper edge was from the upper
  /// edge of the list. Null: none did.
  ({String id, double? top})? _riseFrom;

  /// The last of the reader's own that have come at the end since [old].
  String? _risen(List<Message> old) {
    final rises = widget.rises;
    if (rises == null) return null;
    final now = widget.messages;
    final last = old.lastOrNull?.clientId;
    for (var place = now.length - 1; place >= 0; place--) {
      if (now[place].clientId == last) return null;
      if (rises(now[place])) return now[place].clientId;
    }
    return null;
  }

  void _rise(List<Message> old, String risen) {
    final position = _position;
    final still = position == null || SakinaMotion.reduced(context);
    ({String id, double? top})? stood;
    // From further up it goes there in one step: a reader sees what they wrote
    // at once, and nothing of what they had not looked at.
    if (!still && (_up || position.pixels - position.minScrollExtent < _near)) {
      // The lowest that is still there: all of them go up by the same.
      double? lowest;
      for (final row in _rows()) {
        final was = row.above ? _above - 1 - row.index : _above + row.index;
        if (was < 0 || was >= old.length || lowest != null && row.under >= lowest) continue;
        final id = old[was].clientId;
        if (_placeOf(id) == null) continue;
        lowest = row.under;
        stood = (
          id: id,
          top: position.viewportDimension - row.under - row.height,
        );
      }
      // The first message of a chat comes up by its own height.
      if (stood == null && old.isEmpty) stood = (id: risen, top: null);
    }
    _stay();
    _atEnd = true;
    _goingTo = null;
    if (position != null && position.isScrollingNotifier.value) position.jumpTo(position.pixels);
    _join();
    _riseFrom = stood;
  }

  /// Ends the rise. Where the list stands is said by whoever asks.
  void _stay() {
    _up = false;
    _riseFrom = null;
    _rising.stop();
  }

  void _onRise() {
    final position = _position;
    if (position is! _Position) return;
    position.put(_way * (1 - SakinaMotion.settle.transform(_rising.value)));
  }

  // ----------------------------------------------------------- somebody further up

  /// Leaves every message that is on the screen where it stands.
  void _hold(List<Message> old) {
    _stay();
    final now = widget.messages;
    final place = _placeOf(_from);
    final above = _from == null ? now.length : (place ?? -1) + 1;

    var same = above > 0 || _from == _none;
    // The one that holds the others: the lowest that can be seen, or else the
    // nearest to what can. Rows far out of sight can still be built, and what
    // stood between them and the reader may be what has changed.
    ({String id, double under, double off, bool above, int index})? held;
    final changed = <({bool above, int index})>[];
    for (final row in _rows()) {
      final was = row.above ? _above - 1 - row.index : _above + row.index;
      if (was < 0 || was >= old.length) continue; // the header
      final id = old[was].clientId;
      final would = row.above ? above - 1 - row.index : above + row.index;
      same = same && would >= 0 && would < now.length && now[would].clientId == id;
      if (same && !identical(now[would], old[was])) {
        changed.add((above: row.above, index: row.index));
      }
      if (_placeOf(id) == null) continue;
      if (held == null ||
          row.off < held.off ||
          row.off == held.off && row.under < held.under) {
        held = (id: id, under: row.under, off: row.off, above: row.above, index: row.index);
      }
    }
    // One that has changed can have another height. Between the reader and where
    // the parts meet that would move what they see.
    final standing = held;
    if (same &&
        standing != null &&
        !changed.any((row) => row.above == standing.above && row.index < standing.index)) {
      _above = above;
    } else if (held != null) {
      _from = held.id;
      _above = _placeOf(held.id)! + 1;
      // Everything below it is out of sight and is counted from another message
      // now, so none of what was measured there holds.
      _after = GlobalKey();
      _controller.position.correctPixels(-held.under);
    } else if (same) {
      _above = above;
    } else {
      // Nothing of what was read is left.
      _atEnd = true;
      _join();
    }
  }

  // --------------------------------------------------------------- at a message

  _Placing? _placing;

  /// On the way to a message that can be seen from here.
  ConversationStart? _goingTo;

  /// The two parts meet above the message with this [id].
  bool _splitAt(String id) {
    final place = _placeOf(id);
    if (place == null) return false;
    _from = place == 0 ? _none : widget.messages[place - 1].clientId;
    _above = place;
    _after = GlobalKey();
    _atEnd = false;
    return true;
  }

  bool _placeAt(ConversationStart start) {
    if (!_splitAt(start.id)) return false;
    _stay();
    _goingTo = null;
    _moved = false;
    final position = _position;
    if (position != null && position.isScrollingNotifier.value) {
      position.jumpTo(position.pixels);
    }
    _placing = _Placing(start);
    return true;
  }

  /// Takes the reader to the message with this [id], and says whether it is here.
  ///
  /// One that is near is gone to. From further away only the last of the way is
  /// seen.
  bool show(String id) {
    final position = _position;
    if (position == null || _placeOf(id) == null) return false;
    _atEnd = false;
    _moved = false;
    final start = ConversationStart.middle(id);
    final still = SakinaMotion.reduced(context);
    for (final row in _rows()) {
      final place = row.above ? _above - 1 - row.index : _above + row.index;
      if (place >= widget.messages.length || widget.messages[place].clientId != id) continue;
      final top = position.viewportDimension - row.under - row.height;
      final to = (position.pixels + _topFor(start, row.height, position.viewportDimension) - top)
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      if (still) {
        position.jumpTo(to);
      } else {
        _travel(position, start, to);
      }
      return true;
    }
    final older = _placeOf(id)! < _above - 1;
    setState(() {
      _splitAt(id);
      _placing = _Placing(start, from: still ? 0 : (older ? -.5 : .5));
    });
    position.jumpTo(position.pixels);
    return true;
  }

  void _travel(ScrollPosition position, ConversationStart start, double to) {
    if ((to - position.pixels).abs() < 1) return;
    _goingTo = start;
    unawaited(position
        .animateTo(to, duration: SakinaMotion.travel, curve: SakinaMotion.settle)
        .whenComplete(() {
      if (identical(_goingTo, start)) _goingTo = null;
    }));
  }

  /// How far under the upper edge of the list the row of [start] begins.
  double _topFor(ConversationStart start, double height, double room) {
    final covered = widget.covered;
    final first = covered.top + _edge;
    if (!start.middle) return first - start.gap;
    final middle = (covered.top + room - covered.bottom) / 2;
    return math.max(first, middle - height / 2);
  }

  // ------------------------------------------------------------ while laying out

  /// Where the list wants to stand once what is in it has been measured. Null
  /// when it stands where it is.
  double? _wanted(double least, double most, double room) {
    final from = _riseFrom;
    if (from != null) {
      final id = from.id;
      double? way;
      for (final row in _rows()) {
        final place = row.above ? _above - 1 - row.index : -1;
        if (place < 0 || place >= widget.messages.length) continue;
        if (widget.messages[place].clientId != id) continue;
        // Its upper edge, were the list at its end.
        final top = room - (row.under + _controller.position.pixels - least) - row.height;
        way = from.top == null ? row.height : from.top! - top;
      }
      _riseFrom = null;
      _way = way == null || way <= .5 ? 0 : way;
      if (_way == 0) return null;
      _up = true;
      _soonAfter(() {
        if (_up) unawaited(_rising.forward(from: 0));
      });
      return least + _way;
    }
    final placing = _placing;
    if (placing == null || placing.tries > 4) return null;
    placing.tries++;
    double height = 0;
    for (final row in _rows()) {
      if (!row.above && row.index == 0) height = row.height;
    }
    final at = _topFor(placing.start, height, room) - room;
    final to = at.clamp(least, most);
    _holding = true;
    placing.at = to;
    return (to + placing.from * room).clamp(least, most);
  }

  /// The position stands where it was put, whatever the edges are by now.
  bool _holding = false;

  bool get _keeps => _holding || _up;

  /// Called at the end of every layout of the list.
  void _laidOut() {
    _holding = _placing != null || _riseFrom != null;
    if (_looks) return;
    _looks = true;
    _soonAfter(_look);
  }

  bool _looks = false;

  void _soonAfter(VoidCallback what) =>
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) what();
      });

  /// What can be seen now, and what is near.
  void _look() {
    _looks = false;
    final position = _position;
    if (position == null || !position.hasContentDimensions) return;

    final placing = _placing;
    if (placing != null) {
      _placing = null;
      _holding = false;
      final at = placing.at;
      if (placing.from != 0 && at != null) {
        _travel(position, placing.start, at);
      } else if (!widget.more && position.pixels - position.minScrollExtent < 1) {
        _atEnd = true;
      }
    }

    final below = position.pixels - position.minScrollExtent;
    widget.away?.value = widget.more || below > _far && !_up;
    final soon = math.max(_soon, position.viewportDimension);
    if (position.maxScrollExtent - position.pixels <= soon) widget.onOlder();
    if (widget.more && below <= soon) widget.onNewer?.call();

    final seen = widget.onSeen;
    if (seen == null) return;
    int? lowest;
    final covered = widget.covered;
    final room = position.viewportDimension;
    for (final row in _rows()) {
      final place = row.above ? _above - 1 - row.index : _above + row.index;
      if (place < 0 || place >= widget.messages.length) continue;
      final top = room - row.under - row.height;
      final whole = row.under >= covered.bottom - 1;
      // One that is higher than the screen is seen once it fills most of it.
      final most = top <= (covered.top + room - covered.bottom) / 2;
      final here = row.under + row.height > covered.bottom && top < room - covered.bottom;
      if (!here || !whole && !most || row.under >= room - covered.top) continue;
      if (lowest == null || place > lowest) lowest = place;
    }
    if (lowest != null) seen(lowest);
  }

  /// What [_wanted] has to know when the upper part is shorter than the screen:
  /// there is no more above than there is.
  double _most(double least, double room) {
    final upper = _center.currentContext?.findRenderObject();
    if (upper is! RenderSliver) return 0;
    return math.max(least, math.min(0, (upper.geometry?.scrollExtent ?? 0) - room));
  }

  /// The rows that are built, how far each one's lower edge is above the lower
  /// edge of the list, and how far the row is out of sight.
  Iterable<({bool above, int index, double under, double height, double off})> _rows() sync* {
    final position = _controller.position;
    final pixels = position.pixels;
    final room = position.viewportDimension;
    for (final above in [true, false]) {
      final list = (above ? _before : _after).currentContext?.findRenderObject();
      if (list is! RenderSliverMultiBoxAdaptor) continue;
      final padding = above && _from == null ? _under : 0.0;
      for (var row = list.firstChild; row != null; row = list.childAfter(row)) {
        final at = list.childScrollOffset(row);
        if (at == null) continue;
        final height = _RenderMeasured.of(row);
        final under = above ? padding + at - pixels : -(at + height) - pixels;
        yield (
          above: above,
          index: list.indexOf(row),
          under: under,
          height: height,
          off: math.max(0, math.max(-(under + height), under - room)),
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

  Widget _measured(BuildContext context, int place) => _Measured(
        key: ValueKey(widget.messages[place].clientId),
        child: widget.itemBuilder(context, place),
      );

  /// The room under the newest message when it was last laid out.
  double _under = _edge;

  double get _noted => widget.note == null ? 0 : widget.noteHeight;

  /// The room that has to be there now.
  double get _room => _edge + widget.covered.bottom + _noted;

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    final below = widget.messages.length - _above;
    _under = _room;

    // Keeping what is out of sight alive costs memory on a phone that has
    // little of it, and buys nothing: it is cheap to build from what is held.
    final list = CustomScrollView(
      controller: _controller,
      reverse: true,
      center: _center,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.only(bottom: _from == null ? 0 : _under),
          sliver: SliverList.builder(
            key: _after,
            itemCount: below,
            addAutomaticKeepAlives: false,
            findChildIndexCallback: (key) => _find(key, above: false),
            itemBuilder: (context, index) => _measured(context, _above + index),
          ),
        ),
        SliverPadding(
          key: _center,
          padding: EdgeInsets.only(
            top: _edge + widget.covered.top,
            bottom: _from == null ? _under : 0,
          ),
          sliver: SliverList.builder(
            key: _before,
            itemCount: _above + (header == null ? 0 : 1),
            addAutomaticKeepAlives: false,
            findChildIndexCallback: (key) => _find(key, above: true),
            itemBuilder: (context, index) => index == _above
                ? _Measured(key: _headerKey, child: header!)
                : _measured(context, _above - 1 - index),
          ),
        ),
      ],
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        list,
        if (widget.note case final note?)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _under,
            child: IgnorePointer(
              child: Flow(
                delegate: _WithTheEnd(this),
                children: [
                  // On the ground of the page, so that nothing shines through
                  // while a message comes up from behind it.
                  ColoredBox(
                    color: SakinaPalette.of(context).chat,
                    child: Align(alignment: Alignment.topCenter, child: note),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Knows how high a row is while the list is still being laid out, when nobody
/// may ask it for its size.
class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({super.key, required super.child});

  @override
  _RenderMeasured createRenderObject(BuildContext context) => _RenderMeasured();
}

class _RenderMeasured extends RenderProxyBox {
  double _height = 0;

  @override
  void performLayout() {
    super.performLayout();
    _height = size.height;
  }

  /// The height of the row that a child of the list is or holds.
  static double of(RenderObject? row) {
    var at = row;
    while (at is RenderProxyBox && at is! _RenderMeasured) {
      at = at.child;
    }
    return at is _RenderMeasured ? at._height : 0;
  }
}

/// A message the list is to stand at, until it has been laid out there.
class _Placing {
  _Placing(this.start, {this.from = 0});

  final ConversationStart start;

  /// How far from it the way begins that is seen, in heights of the screen.
  final double from;

  /// Where it stands then.
  double? at;
  int tries = 0;
}

/// Keeps the note under the newest message as the list is moved, and where it is
/// while a message comes up from behind it.
class _WithTheEnd extends FlowDelegate {
  _WithTheEnd(this.list) : super(repaint: list._controller);

  final ConversationListState list;

  @override
  void paintChildren(FlowPaintingContext context) {
    final position = list._position;
    final away = position == null || !position.hasContentDimensions || list._up
        ? 0.0
        : position.pixels - position.minScrollExtent;
    // Out of sight there is nothing to paint.
    if (away >= context.size.height) return;
    context.paintChild(0, transform: Matrix4.translationValues(0, away, 0));
  }

  @override
  bool shouldRepaint(_WithTheEnd oldDelegate) => oldDelegate.list != list;
}

class _Controller extends ScrollController {
  _Controller(this.list);

  final ConversationListState list;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) =>
      _Position(
        list,
        physics: physics,
        context: context,
        oldPosition: oldPosition,
      );
}

/// Lets the list say where it stands once its rows have been measured, in the
/// same frame.
class _Position extends ScrollPositionWithSingleContext {
  _Position(
    this.list, {
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  final ConversationListState list;

  /// Stands there without counting as a scroll, so that nobody who listens for
  /// one hears of it.
  void put(double at) {
    correctPixels(at);
    notifyListeners();
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final most = maxScrollExtent > 0
        ? maxScrollExtent
        : list._most(minScrollExtent, viewportDimension);
    final wanted = list._wanted(minScrollExtent, most, viewportDimension);
    if (wanted != null && (wanted - pixels).abs() > .01) {
      correctPixels(wanted);
      return false;
    }
    final fits = super.applyContentDimensions(minScrollExtent, most);
    if (fits) list._laidOut();
    return fits;
  }

  @override
  bool correctForNewDimensions(ScrollMetrics oldPosition, ScrollMetrics newPosition) =>
      list._keeps || super.correctForNewDimensions(oldPosition, newPosition);

  @override
  void goBallistic(double velocity) =>
      list._keeps && velocity == 0 ? goIdle() : super.goBallistic(velocity);

  @override
  void beginActivity(ScrollActivity? newActivity) {
    // A finger takes over from where the message has come to.
    if (newActivity is DragScrollActivity) list._stay();
    super.beginActivity(newActivity);
  }
}
