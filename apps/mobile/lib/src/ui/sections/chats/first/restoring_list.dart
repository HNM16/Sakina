import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../socket_client.dart';
import '../../../button.dart';
import '../../../foot_words.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../skeletons.dart';
import '../../section.dart';

/// The list of chats while it comes from the server for the first time.
///
/// It is the page the list will stand on: the same header, and the rows to come
/// where its rows will be. What is said about it stands at the foot, and is what
/// is true: they are coming, there is no internet, or our server does not
/// answer. The rows breathe only while they are coming.
///
/// One answer brings all of them, so there is nothing to count on the way.
class RestoringList extends StatefulWidget {
  const RestoringList({super.key, required this.scope});

  final SectionScope scope;

  /// How long our server has to answer before the page says that it does not.
  static const silentAfter = Duration(seconds: 10);

  static const int _rows = 8;

  @override
  State<RestoringList> createState() => _RestoringListState();
}

class _RestoringListState extends State<RestoringList> {
  Timer? _patience;

  /// [RestoringList.silentAfter] has passed without an answer.
  bool _silent = false;
  bool _busy = false;

  /// What the repository said last: an answer can come, and the server has
  /// said something.
  bool _reachable = false;
  bool _connected = false;

  ChatRepository get _repository => widget.scope.repository;

  @override
  void initState() {
    super.initState();
    _repository.addListener(_look);
    _look();
  }

  @override
  void didUpdateWidget(RestoringList old) {
    super.didUpdateWidget(old);
    if (old.scope.repository == _repository) return;
    old.scope.repository.removeListener(_look);
    _repository.addListener(_look);
    _reachable = _connected = false;
    _look();
  }

  @override
  void dispose() {
    _repository.removeListener(_look);
    _patience?.cancel();
    super.dispose();
  }

  /// The wait is counted from when an answer could come: anew when the
  /// connection is back, and when the server has first said something.
  void _look() {
    final reachable = _repository.line == LineState.fine;
    final connected = _repository.connection == SocketStatus.connected;
    if (!reachable) {
      _patience?.cancel();
      _silent = false;
    } else if (!_reachable || (connected && !_connected)) {
      _wait();
    }
    _reachable = reachable;
    _connected = connected;
  }

  void _wait() {
    _patience?.cancel();
    _silent = false;
    _patience = Timer(RestoringList.silentAfter, () {
      if (mounted) setState(() => _silent = true);
    });
  }

  Future<void> _retry() async {
    final l10n = L10n.of(context);
    setState(() {
      _busy = true;
      if (_reachable) _wait();
    });
    try {
      await _repository.resync();
    } catch (err) {
      if (mounted) showSakinaSnack(context, l10n.problem(err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _repository,
        builder: _page,
      );

  Widget _page(BuildContext context, Widget? _) {
    final l10n = L10n.of(context);
    final scope = widget.scope;
    final line = _repository.line;
    final offline = line == LineState.noInternet;
    final silent = line == LineState.noServer || (line == LineState.fine && _silent);
    final coming = !offline && !silent;

    return SakinaPage(
      large: true,
      title: SakinaTitle(l10n.t('kit.tab.chats')),
      actions: [
        SakinaIconButton(
          icon: SakinaIcons.search,
          label: l10n.t('kit.search'),
          onPressed: () => scope.pages.search(context, scope),
        ),
        if (isApple(context))
          SakinaIconButton(
            icon: SakinaIcons.newChat,
            label: l10n.t('conversations.new_chat'),
            onPressed: () => scope.pages.newChat(context, scope),
          ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: ExcludeSemantics(
            // Rows that stand still are not being read.
            excluding: !coming,
            child: TickerMode(
              enabled: coming,
              // Made anew, so that no block is left in the middle of a breath.
              child: ChatListSkeleton(
                key: ValueKey(coming),
                rows: RestoringList._rows,
                // The foot says what is happening, and a sentence over the rows
                // would put them lower than the chats will stand.
                says: false,
              ),
            ),
          ),
        ),
      ],
      foot: SakinaFoot(
        raised: true,
        children: [
          if (offline)
            FootWords(
              title: l10n.t('app.line_no_internet'),
              note: l10n.t('arrival.restoring.offline'),
            )
          else if (silent)
            FootWords(title: l10n.t('app.line_no_server'))
          else
            FootWords(
              title: l10n.t('arrival.restoring.title'),
              note: l10n.t('arrival.restoring.note'),
            ),
          if (silent)
            SakinaButton(
              label: l10n.t('kit.retry'),
              kind: SakinaButtonKind.filled,
              busy: _busy,
              onPressed: _retry,
            ),
        ],
      ),
    );
  }
}
