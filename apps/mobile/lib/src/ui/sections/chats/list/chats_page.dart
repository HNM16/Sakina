// The first page of Sakina: the chats.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../motion.dart';
import '../../../../still.dart';
import '../../../../text_size.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../mark_refresh.dart';
import '../../../empty_state.dart';
import '../../../icons.dart';
import '../../../indicators.dart';
import '../../../moving.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../person.dart';
import '../../../row.dart';
import '../../../skeletons.dart';
import '../../section.dart';
import '../first/first_list.dart';
import '../first/restoring_list.dart';
import 'archive_page.dart';
import 'chat_sliver.dart';
import 'list_actions.dart';

/// The chats of this account, with the ones put aside behind the first row.
class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  Set<String>? _picked;

  SectionScope get _scope => widget.scope;

  StreamSubscription<Object?>? _notices;

  @override
  void initState() {
    super.initState();
    _notices = _scope.repository.notices.listen(_heard);
  }

  @override
  void didUpdateWidget(ChatsPage old) {
    super.didUpdateWidget(old);
    if (old.scope.repository == _scope.repository) return;
    unawaited(_notices?.cancel());
    _notices = _scope.repository.notices.listen(_heard);
  }

  @override
  void dispose() {
    unawaited(_notices?.cancel());
    super.dispose();
  }

  /// A chat this person is no longer in had something of theirs that did not get
  /// out: it is said wherever they are, and the words can still be taken.
  void _heard(Map<String, dynamic> frame) {
    if (frame['t'] != 'unsent_left' || !mounted) return;
    final left = frame['d'] as Map;
    final l10n = L10n.of(context);
    final name = left['name'] as String?;
    final words = left['words'] as String;
    showSakinaSnack(
      context,
      l10n.t('app.unsent_left', {
        'name': personName(l10n, known: name),
      }),
      action: words.isEmpty ? null : l10n.t('conversations.copy'),
      onAction: words.isEmpty
          ? null
          : () => unawaited(Clipboard.setData(ClipboardData(text: words))),
      stays: SakinaMotion.bringBack,
    );
  }

  void _toggle(String id) => setState(() {
        final picked = {..._picked!};
        if (!picked.remove(id)) picked.add(id);
        _picked = picked.isEmpty ? null : picked;
      });

  void _pickFrom(String id) => setState(() => _picked = {id});

  void _endPicking() => setState(() => _picked = null);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: _scope.tab,
      // Back ends the choice before it does anything else.
      builder: (context, tab, child) => PopScope(
        canPop: _picked == null || tab != 'chats',
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _picked != null) _endPicking();
        },
        child: child!,
      ),
      child: StillUnderFinger(
        builder: (context, still) => BuildsWhenStill(
          listenable: _scope.repository,
          builder: (context) => _page(context, still),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, StillOrder still) {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final all = repository.chats;
    final apple = isApple(context);

    if (all.isEmpty && !repository.loading && !repository.firstLoadFailed) {
      _picked = null;
      return FirstList(scope: _scope);
    }
    // Somebody who comes back waits for their chats, and that page says itself
    // when nothing comes.
    if (all.isEmpty &&
        (repository.loading || repository.firstLoadFailed) &&
        repository.arrival?.newcomer == false) {
      return RestoringList(scope: _scope);
    }

    final aside = [for (final chat in all) if (chat.archived) chat];
    final chats = still.apply(chatOrder(
      [for (final chat in all) if (!chat.archived) chat],
      repository.draftOf,
    ));

    var picked = _picked;
    if (picked != null) {
      final here = {for (final chat in chats) chat.id};
      if (!here.containsAll(picked)) picked = picked.intersection(here);
      _picked = picked = picked.isEmpty ? null : picked;
      // The last of the chosen is gone: Back is the system's own again.
      if (picked == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
      }
    }

    final kind = all.isEmpty
        ? repository.loading
            ? _Shows.loading
            : _Shows.failed
        : chats.isEmpty
            ? _Shows.asideOnly
            : _Shows.chats;
    _chats = chats;
    _unreadAside = aside.where((chat) => chat.unread > 0).length;

    return KeptPage(
      of: (l10n, apple, kind, picked, aside.isNotEmpty),
      make: () => _put(context, kind, picked, aside: aside.isNotEmpty),
    );
  }

  /// What the rows are of, read by them each time they are built.
  List<ChatSummary> _chats = const [];
  int _unreadAside = 0;

  Widget _put(
    BuildContext context,
    _Shows kind,
    Set<String>? picked, {
    required bool aside,
  }) {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final apple = isApple(context);
    final fab = SakinaFab(
      icon: SakinaIcons.edit,
      label: l10n.t('conversations.new_chat'),
      onPressed: () => _scope.pages.newChat(context, _scope),
    );
    final line = !aside
        ? null
        : SliverToBoxAdapter(
            child: Turning(
              (_) => _ArchiveLine(
                unread: _unreadAside,
                onTap: picked != null ? null : _openArchive,
              ),
            ),
          );

    // One button for one action: where it stands in the middle, the round one is
    // not drawn.
    Widget? floating = switch (kind) {
      _Shows.loading || _Shows.chats => fab,
      _Shows.failed || _Shows.asideOnly => null,
    };
    final slivers = switch (kind) {
      _Shows.loading => const [SliverToBoxAdapter(child: _Loading())],
      _Shows.failed => [
          SliverToBoxAdapter(child: _NotLoaded(onRetry: repository.resync)),
        ],
      _Shows.asideOnly => [
          MarkRefresh(onRefresh: repository.resync),
          if (line != null) line,
          SliverToBoxAdapter(
            child: EmptyState(
              title: l10n.t('conversations.all_archived_title'),
              body: l10n.t('conversations.all_archived_body'),
              action: SakinaButton(
                label: l10n.t('conversations.new_chat'),
                kind: SakinaButtonKind.filled,
                wide: false,
                onPressed: () => _scope.pages.newChat(context, _scope),
              ),
            ),
          ),
        ],
      _Shows.chats => [
          if (picked == null) MarkRefresh(onRefresh: repository.resync),
          if (line != null) line,
          Turning(
            key: const ValueKey('rows'),
            (_) => ChatSliver(
              key: const ValueKey('chats'),
              scope: _scope,
              chats: _chats,
              picked: picked,
              onToggle: _toggle,
              onPickMore: _pickFrom,
            ),
          ),
        ],
    };

    // The room the round button had stays while chats are chosen, or the end
    // of the list would jump.
    if (picked != null && floating != null) {
      floating = Visibility(
        visible: false,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: floating,
      );
    }

    return SakinaPage(
      // While chats are chosen the header is as tall, so that no row moves.
      large: true,
      title: SakinaTitle(picked == null ? l10n.t('kit.tab.chats') : ''),
      leading: picked == null
          ? null
          : _Picking(count: picked.length, onClose: _endPicking),
      actions: picked == null
          ? [
              SakinaIconButton(
                icon: SakinaIcons.search,
                label: l10n.t('kit.search'),
                onPressed: () => _scope.pages.search(context, _scope),
              ),
              if (apple)
                SakinaIconButton(
                  icon: SakinaIcons.newChat,
                  label: l10n.t('conversations.new_chat'),
                  onPressed: () => _scope.pages.newChat(context, _scope),
                ),
            ]
          : _pickedActions(context, picked),
      banner: ConnectionBanner(repository: repository),
      floating: floating,
      slivers: slivers,
    );
  }

  List<Widget> _pickedActions(BuildContext context, Set<String> picked) {
    final l10n = L10n.of(context);
    void act(void Function(ListActions actions, List<String> ids) what) {
      final ids = [
        for (final chat in _chats)
          if (picked.contains(chat.id)) chat.id,
      ];
      final actions = ListActions.of(context, _scope);
      _endPicking();
      what(actions, ids);
    }

    return [
      SakinaIconButton(
        icon: SakinaIcons.read,
        label: l10n.t('conversations.mark_read'),
        onPressed: () => act((actions, ids) => actions.markRead(ids)),
      ),
      SakinaIconButton(
        icon: SakinaIcons.archive,
        label: l10n.t('conversations.to_archive'),
        onPressed: () => act((actions, ids) => actions.putAside(ids)),
      ),
    ];
  }

  void _openArchive() {
    Navigator.of(context).push<void>(
      SakinaPageRoute<void>(builder: (_) => ArchivePage(scope: _scope)),
    );
  }
}

/// What the list of chats shows.
enum _Shows { loading, failed, asideOnly, chats }

/// The cross and the count, in the place of the title.
class _Picking extends StatelessWidget {
  const _Picking({required this.count, required this.onClose});

  final int count;
  final VoidCallback onClose;

  /// How many buttons stand at the other end, and what they and the sides of
  /// the header take.
  static const _buttons = 2;
  static const _sides = 44.0;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final media = MediaQuery.of(context);
    final palette = SakinaPalette.of(context);
    final words = l10n.t('conversations.picked', {'n': count});
    final style = SakinaType.row.copyWith(color: palette.ink);
    final scaler = SakinaTextSize.capped(context, SakinaTextSize.headerCap);
    final room = math.max(
      SakinaLayout.tapTarget,
      math.min(media.size.width, SakinaLayout.readableColumnWidth) -
          media.padding.horizontal -
          _buttons * SakinaLayout.tapTarget -
          (isApple(context) ? _sides : SakinaSpace.x16),
    );

    final painter = TextPainter(
      text: TextSpan(
        text: words,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    // Words are never cut: where they do not fit, the number stands alone.
    final fits = painter.width <= room - SakinaLayout.tapTarget - SakinaSpace.x4;
    painter.dispose();

    return SizedBox(
      width: room,
      child: Row(
        spacing: SakinaSpace.x4,
        children: [
          SakinaIconButton(
            icon: SakinaIcons.close,
            label: l10n.t('kit.cancel'),
            onPressed: onClose,
          ),
          Expanded(
            child: Semantics(
              header: true,
              liveRegion: true,
              label: words,
              excludeSemantics: true,
              child: Text(
                fits ? words : '$count',
                maxLines: 1,
                textScaler: scaler,
                style: style,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The row that leads to the chats put aside, with how many of them have
/// something unread.
class _ArchiveLine extends StatelessWidget {
  const _ArchiveLine({required this.unread, required this.onTap});

  final int unread;

  /// Null while chats are chosen: the line stays, so that no row moves.
  final VoidCallback? onTap;

  static const double _least = 52;

  /// The word starts where the names start.
  static const double _cell = 52;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final on = onTap != null;
    final name = l10n.t('conversations.archive');
    return SakinaPress(
      onTap: onTap,
      enabled: on,
      tone: apple ? palette.raised : palette.pressed,
      held: apple ? null : SakinaShape.of(context).held,
      label: unread == 0
          ? name
          : '$name, ${l10n.t('kit.unread_chats', {'n': unread})}',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _least),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: SakinaLayout.of(context).gutter,
            vertical: SakinaSpace.x8,
          ),
          child: Row(
            spacing: SakinaSpace.x12,
            children: [
              SizedBox(
                width: _cell,
                child: Icon(
                  SakinaIcons.archive,
                  size: 24,
                  color: on ? palette.mountain : palette.inkOff,
                ),
              ),
              Expanded(
                child: SakinaLine(
                  name,
                  style: SakinaType.body
                      .copyWith(color: on ? palette.ink : palette.inkOff),
                ),
              ),
              if (unread > 0) UnreadBadge(count: unread, quiet: true),
              // It leads nowhere while chats are chosen.
              if (apple && on)
                Icon(SakinaIcons.onward, size: 20, color: palette.mountain),
            ],
          ),
        ),
      ),
    );
  }
}

/// Eight rows to come. They stand still for a second before they breathe: most
/// lists are here by then.
class _Loading extends StatefulWidget {
  const _Loading();

  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading> {
  late final Timer _quiet;
  bool _breathes = false;

  @override
  void initState() {
    super.initState();
    _quiet = Timer(
      SakinaMotion.onceASecond,
      () => setState(() => _breathes = true),
    );
  }

  @override
  void dispose() {
    _quiet.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TickerMode(
        enabled: _breathes,
        // Made anew, so that the breath begins where the stillness was.
        child: ChatListSkeleton(key: ValueKey(_breathes), rows: 8),
      );
}

/// There is no list on the phone and the first one did not come.
class _NotLoaded extends StatefulWidget {
  const _NotLoaded({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  State<_NotLoaded> createState() => _NotLoadedState();
}

class _NotLoadedState extends State<_NotLoaded> {
  bool _busy = false;

  Future<void> _retry() async {
    final l10n = L10n.of(context);
    setState(() => _busy = true);
    try {
      await widget.onRetry();
    } catch (err) {
      if (mounted) showSakinaSnack(context, l10n.problem(err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final gutter = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        gutter,
        SakinaSpace.x40,
        gutter,
        SakinaSpace.x24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: SakinaSpace.x24,
        children: [
          Text(
            l10n.t('app.first_list_failed'),
            style: SakinaType.body.copyWith(color: palette.ink),
          ),
          SakinaButton(
            label: l10n.t('kit.retry'),
            wide: false,
            busy: _busy,
            onPressed: _retry,
          ),
        ],
      ),
    );
  }
}
