// MOTION: ЧАРХ — the mark turns while this screen waits on the network.
// Replaces a stock spinner, which never reached the reduce-motion gate.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../api_client.dart';
import '../../../chat_repository.dart';
import '../../../l10n.dart';
import '../../../l10n_problems.dart';
import '../../../layout.dart';
import '../../../models.dart';
import '../../../motion.dart';
import '../../../theme.dart';

import '../../dialog.dart';
import '../../motion_primitives.dart';
import '../../person.dart';
import 'chat_avatar.dart';

/// Who is in this chat, and what you are allowed to do about it.
///
/// One screen for groups and channels; a direct chat never opens it, because
/// "the two of you" is not a list that needs managing.
///
/// The heuristic that shaped this screen is #3, user control and freedom.
/// Leaving is the destructive action here. It asks first, because a group
/// cannot be rejoined without an invitation, and says "you left" only once the
/// server has agreed. A channel with a public handle also offers to take it
/// back.
class ChatInfoScreen extends StatefulWidget {
  const ChatInfoScreen({
    super.key,
    required this.repository,
    required this.chatId,
  });

  final ChatRepository repository;
  final String chatId;

  @override
  State<ChatInfoScreen> createState() => _ChatInfoScreenState();
}

class _ChatInfoScreenState extends State<ChatInfoScreen> {
  List<ChatMember>? _members;
  int _total = 0;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ChatSummary? get _chat {
    for (final chat in widget.repository.chats) {
      if (chat.id == widget.chatId) return chat;
    }
    return null;
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final page = await widget.repository.api.listMembers(widget.chatId);
      if (!mounted) return;
      setState(() {
        _members = page.members;
        _total = page.total;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = L10n.of(context).problem(err));
    }
  }

  /// Does [action] on the server, then reads the members again. False when the
  /// server did not agree, and the reason is then said at the foot of the
  /// screen, where it is seen however far the list is scrolled.
  Future<bool> _guard(
    Future<void> Function() action, {
    bool reload = true,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (reload && mounted) await _load();
      return true;
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(L10n.of(context).problem(err))));
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addMember() async {
    final id = await showSakinaDialog<String>(
      context,
      builder: (dialogContext) => const _AddMemberDialog(),
    );

    if (id == null || id.isEmpty || !mounted) return;
    var refused = const <String>[];
    await _guard(() async {
      refused = await widget.repository.api.addMembers(widget.chatId, [id]);
    });
    if (refused.isEmpty || !mounted) return;
    final l10n = L10n.of(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(l10n.t('people.add.refused', {
        'name': personName(l10n, known: widget.repository.nameOf(refused.first)),
      })),
    ));
  }

  String _title(L10n l10n, ChatSummary chat) => chatTitle(
        l10n,
        chat,
        selfId: widget.repository.selfId,
        nameOf: widget.repository.nameOf,
      );

  /// The question before leaving.
  Future<bool> _confirmLeave(ChatSummary chat) async {
    final l10n = L10n.of(context);
    final name = _title(l10n, chat);
    final username = chat.username;

    final leave = await showSakinaDialog<bool>(
      context,
      builder: (dialogContext) => SakinaDialog(
        title: l10n.t(
          chat.isChannel
              ? 'people.leave.channel_title'
              : 'people.leave.group_title',
          {'name': name},
        ),
        content: Text(!chat.isChannel
            ? l10n.t('people.leave.group_body')
            : username == null
                ? l10n.t('people.leave.closed_body')
                : l10n.t(
                    'people.leave.channel_body', {'link': '@$username'})),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: SakinaDialog.loss(dialogContext),
            child: Text(l10n.t('people.leave.do')),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.t('kit.cancel')),
          ),
        ],
      ),
    );
    return leave ?? false;
  }

  /// Leave, once the question is answered.
  ///
  /// The rejoin on undo is a real request, not a local rollback — the server
  /// already removed us. It only works for a channel with a public handle, and
  /// if it fails the message says so rather than pretending the undo worked.
  Future<void> _leave() async {
    final l10n = L10n.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repository = widget.repository;
    final chat = _chat;
    if (chat == null || !await _confirmLeave(chat) || !mounted) return;

    final left = await _guard(
      () => repository.api.removeMember(widget.chatId, repository.selfId),
      reload: false,
    );
    if (!left) return;

    final username = chat.username;
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.t(
          chat.isChannel
              ? 'people.leave.unsubscribed'
              : 'people.leave.left',
          {'name': _title(l10n, chat)},
        )),
        duration: SakinaMotion.notice,
        action: username == null
            ? null
            : SnackBarAction(
                label: l10n.t('kit.undo'),
                onPressed: () async {
                  try {
                    await repository.api.joinChannel(username);
                    await repository.resync();
                  } catch (err) {
                    messenger.showSnackBar(
                        SnackBar(content: Text(l10n.problem(err))));
                  }
                },
              ),
      ),
    );
    // Past the conversation too: it is no longer the reader's.
    navigator.popUntil((route) => route.isFirst);
    unawaited(repository.resync().catchError((Object err) {
      debugPrint('the list was not read again (${err.runtimeType})');
    }));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final chat = _chat;
    final members = _members;

    return Scaffold(
      appBar: AppBar(
        // Same reason as chat_screen.dart: the automatic back button's words are
        // Flutter's own, which have no Tajik.
        leading: IconButton(
          icon: const BackButtonIcon(),
          tooltip: l10n.t('kit.back'),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(l10n.t(chat?.isChannel ?? false ? 'subscribers' : 'members')),
      ),
      floatingActionButton: (chat?.isAdmin ?? false)
          ? FloatingActionButton(
              onPressed: _busy ? null : _addMember,
              tooltip: l10n.t('people.room.add'),
              child: const Icon(Icons.person_add_outlined),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: layout.screenPadding,
          children: [
            if (chat != null) ...[
              Center(
                child: ChatAvatar(chat: chat, title: _title(l10n, chat), size: 96),
              ),
              SizedBox(height: layout.gap),
              Text(
                _title(l10n, chat),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (chat.username != null)
                Text(
                  '@${chat.username}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: palette.ink2),
                ),
              if (chat.description != null && chat.description!.isNotEmpty) ...[
                SizedBox(height: layout.gap),
                Text(
                  chat.description!,
                  maxLines: 12,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ],
              SizedBox(height: layout.gap * 2),
            ],

            if (_error != null)
              // An error state with a way out, not a dead end.
              Padding(
                padding: EdgeInsets.only(bottom: layout.gap),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, size: 18, color: palette.lossInk),
                    SizedBox(width: layout.gap / 2),
                    Expanded(
                      child: Text(
                        _error!,
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: palette.lossInk),
                      ),
                    ),
                    TextButton(
                        onPressed: _load, child: Text(l10n.t('kit.retry'))),
                  ],
                ),
              ),

            if (members == null && _error != null)
              const SizedBox.shrink()
            else if (members == null)
              // Loading, sized roughly like the list it replaces so the screen
              // does not jump when the rows arrive.
              Padding(
                padding: EdgeInsets.symmetric(vertical: layout.gap * 3),
                child: Center(
                  child: Semantics(
                    label: l10n.t('kit.loading'),
                    excludeSemantics: true,
                    child: TurningMark(label: l10n.t('kit.loading')),
                  ),
                ),
              )
            else if (members.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: layout.gap * 3),
                child: Text(
                  l10n.t('no_one_yet'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: palette.ink2),
                ),
              )
            else ...[
              Text(
                l10n.n(
                  chat?.isChannel ?? false
                      ? 'people.n.subscribers'
                      : 'people.n.members',
                  _total,
                ),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              SizedBox(height: layout.gap / 2),
              for (final member in members)
                _MemberTile(
                  key: ValueKey(member.user.id),
                  member: member,
                  channel: chat?.isChannel ?? false,
                  isSelf: member.user.id == widget.repository.selfId,
                  // Only the owner may change roles; an admin who can mint
                  // admins can lock the owner out of their own channel.
                  canManage: (chat?.role == 'owner') && !_busy,
                  onPromote: () => _guard(() => widget.repository.api
                      .setRole(widget.chatId, member.user.id, 'admin')),
                  onDemote: () => _guard(() => widget.repository.api
                      .setRole(widget.chatId, member.user.id, 'member')),
                  onRemove: () => _guard(() => widget.repository.api
                      .removeMember(widget.chatId, member.user.id)),
                ),
            ],

            SizedBox(height: layout.gap * 2),
            if (chat != null && !chat.isDirect)
              OutlinedButton(
                onPressed: _busy ? null : _leave,
                style: OutlinedButton.styleFrom(
                  foregroundColor: palette.lossInk,
                  minimumSize: const Size.fromHeight(SakinaLayout.tapTarget),
                ),
                child: Text(l10n.t('people.leave.do')),
              ),
            SizedBox(height: layout.gap),
          ],
        ),
      ),
    );
  }
}

/// Adding somebody by id.
class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog();

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return SakinaDialog(
      title: l10n.t('people.room.add'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        autocorrect: false,
        decoration: InputDecoration(
          hintText: l10n.t('add_by_id'),
          hintMaxLines: 3,
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(l10n.t('people.room.add')),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.t('kit.cancel')),
        ),
      ],
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    super.key,
    required this.member,
    required this.channel,
    required this.isSelf,
    required this.canManage,
    required this.onPromote,
    required this.onDemote,
    required this.onRemove,
  });

  final ChatMember member;
  final bool channel;
  final bool isSelf;
  final bool canManage;
  final VoidCallback onPromote;
  final VoidCallback onDemote;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);

    final name = personName(l10n, user: member.user);
    final isOwner = member.role == 'owner';

    return ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: SakinaLayout.tapTarget + 8,
      leading: PersonCircle(name: name, size: layout.avatarSize),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: member.role == 'member'
          ? null
          : Text(
              l10n.t(isOwner ? 'people.role.owner' : 'people.role.admin'),
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: palette.ink2),
            ),
      // The owner cannot be demoted or removed here, and there is nothing to do
      // to yourself from this row — Leave is its own button at the bottom.
      trailing: !canManage || isOwner || isSelf
          ? null
          : PopupMenuButton<String>(
              tooltip: l10n.t('people.more'),
              constraints: const BoxConstraints(minWidth: 220, maxWidth: 280),
              onSelected: (value) => switch (value) {
                'promote' => onPromote(),
                'demote' => onDemote(),
                _ => onRemove(),
              },
              itemBuilder: (context) => [
                if (member.role == 'member')
                  PopupMenuItem(
                    value: 'promote',
                    child: Text(l10n.t('people.person.make_admin')),
                  )
                else
                  PopupMenuItem(
                    value: 'demote',
                    child: Text(l10n.t('people.person.drop_admin')),
                  ),
                PopupMenuItem(
                  value: 'remove',
                  child: Text(channel
                      ? l10n.t('people.group.drop', {'name': name})
                      : l10n.t('people.person.remove')),
                ),
              ],
            ),
    );
  }
}
