import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../chat_repository.dart';
import '../../../l10n.dart';
import '../../../l10n_problems.dart';
import '../../../layout.dart';
import '../../../media_service.dart';
import '../../../models.dart';
import '../../../motion.dart';
import '../../../socket_client.dart';
import '../../../theme.dart';
import 'chat_avatar.dart';
import 'chat_screen.dart';
import '../../chorkhona_refresh.dart';
import '../../dialog.dart';
import '../../indicators.dart';
import '../../person.dart';
import 'chat_sheets.dart';
import 'chat_words.dart';
import '../../skeletons.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({
    super.key,
    required this.repository,
    required this.media,
  });

  final ChatRepository repository;
  final MediaService media;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);

    return AnimatedBuilder(
      animation: repository,
      builder: (context, _) {
        final chats = repository.chats;
        final mustUpdate = repository.mustUpdate;
        final connected = repository.connection == SocketStatus.connected;
        // The band is as tall as its one line at the reader's text size.
        final bandHeight = math.max(
            24.0, MediaQuery.textScalerOf(context).scale(12) * 1.5 + 8);

        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.t('kit.tab.chats')),
            // Connection state belongs in the chrome, not in a blocking dialog:
            // the app stays fully usable offline, so a dropped socket is status,
            // not an error.
            bottom: connected || mustUpdate
                ? null
                : PreferredSize(
                    preferredSize: Size.fromHeight(bandHeight),
                    child: Container(
                      width: double.infinity,
                      height: bandHeight,
                      alignment: Alignment.center,
                      // A quiet band, not a coloured alarm. A dropped socket on
                      // a Tajik mobile network is not a loss, it is Tuesday. The
                      // text keeps full contrast because it is the part worth
                      // reading.
                      color: SakinaPalette.of(context).raised,
                      child: Text(
                        repository.connection == SocketStatus.connecting
                            ? l10n.t('connecting')
                            : l10n.t('offline'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
            // No actions: the language picker and sign-out moved to Profile
            // when the app grew a bottom bar. Settings in the chat list's app
            // bar is what an app does when it has nowhere else to put them.
          ),
          body: Column(
            children: [
              if (mustUpdate) const _UpdateNotice(),
              Expanded(child: _content(context, l10n, layout, chats)),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: () => _newChat(context),
            tooltip: l10n.t('conversations.new_chat'),
            child: const Icon(Icons.edit_outlined),
          ),
        );
      },
    );
  }

  Widget _content(
    BuildContext context,
    L10n l10n,
    SakinaLayout layout,
    List<ChatSummary> chats,
  ) {
    // "No chats" is said only when the list is known to be empty.
    if (chats.isEmpty && repository.firstLoadFailed) {
      return _FirstLoadFailed(onRetry: repository.resync);
    }
    if (repository.loading) return const ChatListSkeleton();

    if (chats.isEmpty) {
      // An empty state with a next action, not a shrug. The first thing a new
      // user sees is this screen, and "no chats" alone tells them nothing about
      // what to do about it.
      return Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: layout.gutter * 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ChorkhonaMark(size: 56),
                SizedBox(height: layout.gap * 2),
                Text(
                  l10n.t('no_chats'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                SizedBox(height: layout.gap * 2),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _newChat(context),
                    child: Text(l10n.t('conversations.new_chat')),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return CustomScrollView(
      // The primary one, so that a tap on the status bar brings an iPhone to
      // the top.
      primary: true,
      // A sliver list rather than ListView.builder so the refresh control can
      // sit above it — see ChorkhonaRefresh on why that API and not
      // RefreshIndicator.
      slivers: [
        ChorkhonaRefresh(onRefresh: repository.resync),
        SliverList.builder(
          itemCount: chats.length,
          addAutomaticKeepAlives: false,
          // Space instead of dividers — brand rule 4. Fewer strokes is less to
          // render and less to look at.
          itemBuilder: (context, index) => EntranceFade(
            // The stagger is keyed to the row's position, and the whole
            // sequence finishes inside 220ms however many rows there are.
            delay: SakinaMotion.staggerFor(context, index),
            child: _ChatTile(
              // The chat list reorders as messages arrive; a stable key lets
              // Flutter move elements rather than rebuild them all — and it is
              // what stops EntranceFade re-running its entrance on every
              // incoming message.
              key: ValueKey(chats[index].id),
              chat: chats[index],
              selfId: repository.selfId,
              nameOf: repository.nameOf,
              onTap: () => _openChat(context, chats[index].id),
            ),
          ),
        ),
        // Clears the FAB, so the last chat is not permanently half covered by
        // it, and whatever the bar below covers.
        SliverToBoxAdapter(
          child: SizedBox(
            height: layout.gap * 6 + MediaQuery.paddingOf(context).bottom,
          ),
        ),
      ],
    );
  }

  void _openChat(BuildContext context, String chatId) {
    Navigator.of(context).push(
      SakinaPageRoute<void>(
        builder: (_) => ChatScreen(
          repository: repository,
          chatId: chatId,
          media: media,
        ),
      ),
    );
  }

  Future<void> _newChat(BuildContext context) async {
    final chat = await showNewChatSheet(
      context,
      api: repository.api,
      selfId: repository.selfId,
      onDirectChat: () => _askForPeerId(context),
    );
    if (chat == null) return;

    // The chat may arrive over the socket too. What the server just answered is
    // the same chat, so it is put into the list and opened without asking again.
    await repository.adopt(chat);
    if (context.mounted) _openChat(context, chat.id);
  }

  /// Starting a direct chat by pasting a user id.
  ///
  /// This is the worst screen in the app and `docs/UX.md` says so: it is pure
  /// recall, which heuristic #6 exists to avoid. It survives only because
  /// contact discovery is an M1 feature with a privacy design of its own.
  Future<ChatSummary?> _askForPeerId(BuildContext context) {
    return showSakinaDialog<ChatSummary>(
      context,
      builder: (_) => _DirectChatDialog(repository: repository),
    );
  }
}

/// Said over the list when this version can no longer talk to the server.
class _UpdateNotice extends StatelessWidget {
  const _UpdateNotice();

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final text = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      color: palette.raised,
      padding: EdgeInsets.symmetric(
        horizontal: layout.gutter,
        vertical: layout.gap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.t('arrival.update.title'), style: text.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.t('arrival.update.body'), style: text.bodyMedium),
        ],
      ),
    );
  }
}

/// There is no list on the phone and the first one did not come.
class _FirstLoadFailed extends StatefulWidget {
  const _FirstLoadFailed({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  State<_FirstLoadFailed> createState() => _FirstLoadFailedState();
}

class _FirstLoadFailedState extends State<_FirstLoadFailed> {
  bool _busy = false;

  Future<void> _retry() async {
    setState(() => _busy = true);
    try {
      await widget.onRetry();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(L10n.of(context).problem(err))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);

    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: layout.gutter * 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.t('app.first_list_failed'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              SizedBox(height: layout.gap * 2),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _retry,
                  child: Text(l10n.t(_busy ? 'kit.loading' : 'kit.retry')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DirectChatDialog extends StatefulWidget {
  const _DirectChatDialog({required this.repository});

  final ChatRepository repository;

  @override
  State<_DirectChatDialog> createState() => _DirectChatDialogState();
}

class _DirectChatDialogState extends State<_DirectChatDialog> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final chat = await widget.repository.api
          .createDirectChat(_controller.text.trim());
      if (mounted) Navigator.of(context).pop(chat);
    } catch (err) {
      // The dialog stays, with what was typed and the reason.
      if (mounted) setState(() => _error = L10n.of(context).problem(err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);

    return SakinaDialog(
      title: l10n.t('conversations.new_chat'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        autocorrect: false,
        onSubmitted: (_) => _create(),
        decoration: InputDecoration(
          hintText: l10n.t('peer_id_hint'),
          errorText: _error,
          errorMaxLines: 5,
        ),
      ),
      actions: [
        FilledButton(
          onPressed: _busy ? null : _create,
          child: Text(l10n.t(_busy ? 'kit.loading' : 'continue')),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.t('kit.cancel')),
        ),
      ],
    );
  }
}

class _ChatTile extends StatelessWidget {
  const _ChatTile({
    super.key,
    required this.chat,
    required this.selfId,
    required this.nameOf,
    required this.onTap,
  });

  final ChatSummary chat;
  final String selfId;
  final NameOf nameOf;
  final VoidCallback onTap;

  /// What stands under the name.
  String _preview(L10n l10n) {
    final last = chat.lastMessage;
    // A deleted message leaves nothing behind.
    if (last == null || last.deleted) return '';
    if (last.type == 'system') {
      return serviceLine(
        l10n,
        last,
        selfId: selfId,
        channel: chat.isChannel,
        nameFor: (id) =>
            personName(l10n, known: nameOf(id), user: memberOf(chat, id)),
      );
    }
    // Not lastMessage.text: a photo has no text, and an empty subtitle reads as
    // a bug rather than as an attachment.
    return last.previewText(l10n.t);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);

    final title = chatTitle(l10n, chat, selfId: selfId, nameOf: nameOf);

    return ListTile(
      contentPadding:
          EdgeInsets.symmetric(horizontal: layout.gutter, vertical: 4),
      minTileHeight: SakinaLayout.tapTarget + 8,
      leading: ChatAvatar(chat: chat, title: title, size: layout.avatarSize),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        _preview(l10n),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context)
            .textTheme
            .bodySmall
            ?.copyWith(color: palette.ink2),
      ),
      trailing: UnreadBadge(count: chat.unreadCount),
      onTap: onTap,
    );
  }
}
