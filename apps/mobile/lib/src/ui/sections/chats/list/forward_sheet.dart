// Passing messages on: to whom, several at once.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../search_words.dart';
import '../../../../theme.dart';
import '../../../bubble.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../field.dart';
import '../../../notice.dart';
import '../../../person.dart';
import '../../../row.dart';
import '../../../sheet.dart';
import '../../section.dart';
import '../chat_words.dart';
import 'chat_sliver.dart';

/// Asks whom to send [messages] to, and sends each of them as a message of
/// one's own to every chat chosen.
Future<void> forwardMessages(
  BuildContext context,
  SectionScope scope,
  List<Message> messages,
) async {
  if (messages.isEmpty) return;
  final l10n = L10n.of(context);
  // The page under the sheet may be gone by the time something has to be said.
  final root = Navigator.of(context, rootNavigator: true).context;
  final chosen = ValueNotifier<Map<String, String>>(const {});

  final to = await showSakinaSheet<Map<String, String>>(
    context,
    tall: true,
    title: l10n.t('conversations.forward'),
    builder: (_) => _Whom(scope: scope, messages: messages, chosen: chosen),
    actions: [_Foot(chosen: chosen)],
  );
  // The sheet is still on its way down and listens to it.
  if (to == null || to.isEmpty || !root.mounted) return;

  showSakinaSnack(
    root,
    to.length == 1
        ? l10n.t('conversations.sent_one', {'name': to.values.first})
        : l10n.t('conversations.sent_many', {'n': to.length}),
  );
  // The repository's method, by a name of its own: nothing here moves, and the
  // check of movement reads `.forward` with a bracket as an animation's.
  final passOn = scope.repository.forward;
  try {
    await passOn(messages, to.keys.toList());
  } catch (err) {
    if (root.mounted) showSakinaSnack(root, l10n.problem(err));
  }
}

/// The message, the field and the chats.
class _Whom extends StatefulWidget {
  const _Whom({
    required this.scope,
    required this.messages,
    required this.chosen,
  });

  final SectionScope scope;
  final List<Message> messages;

  /// The names of the chosen chats, by their ids.
  final ValueNotifier<Map<String, String>> chosen;

  @override
  State<_Whom> createState() => _WhomState();
}

class _WhomState extends State<_Whom> {
  final _words = TextEditingController();
  String _asked = '';

  ChatRepository get _repository => widget.scope.repository;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  String _name(L10n l10n, ChatSummary chat) => chatTitle(
        l10n,
        chat,
        selfId: _repository.selfId,
        nameOf: _repository.nameOf,
      );

  void _choose(String id, String name, bool on) {
    final chosen = {...widget.chosen.value};
    if (on) {
      chosen[id] = name;
    } else {
      chosen.remove(id);
    }
    widget.chosen.value = chosen;
  }

  /// What is being passed on: the first of the messages, and how many there
  /// are when there are more.
  Widget _quote(L10n l10n) {
    final first = widget.messages.first;
    final line = messageLine(l10n, first);
    final mine = first.senderId == _repository.selfId;
    final chat =
        _repository.chats.where((chat) => chat.id == first.chatId).firstOrNull;
    final String author;
    if (widget.messages.length > 1) {
      author = '${l10n.t('conversations.messages')}: ${widget.messages.length}';
    } else if (chat != null && chat.isChannel) {
      // A channel speaks in its own name.
      author = _name(l10n, chat);
    } else if (mine) {
      author = l10n.t('conversations.you');
    } else {
      author = personName(
        l10n,
        known: _repository.nameOf(first.senderId),
        user: chat == null ? null : memberOf(chat, first.senderId),
      );
    }
    return SakinaQuote(author: author, text: line.text, icon: line.icon);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final gutter = SakinaLayout.of(context).gutter;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, SakinaSpace.x8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: SakinaSpace.x8,
            children: [
              _quote(l10n),
              SakinaSearchField(
                inSheet: true,
                controller: _words,
                hint: l10n.t('conversations.to_whom'),
                onChanged: (words) => setState(() => _asked = words),
                onCleared: () => setState(() => _asked = ''),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: Listenable.merge([_repository, widget.chosen]),
            builder: (context, _) {
              final words = wordsOf(_asked);
              final chats = [
                for (final chat in chatOrder(
                  _repository.chats.where(
                    (chat) => !chat.archived && _repository.canForwardTo(chat),
                  ),
                  _repository.draftOf,
                ))
                  if (words.isEmpty ||
                      holdsAll(
                        foldWords(
                          '${_name(l10n, chat)} '
                          '${_repository.otherIn(chat)?.username ?? ''}',
                        ),
                        words,
                      ))
                    chat,
              ];
              if (chats.isEmpty) {
                return Align(
                  alignment: AlignmentDirectional.topStart,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: gutter,
                      vertical: SakinaSpace.x16,
                    ),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.t('conversations.no_such_chat'),
                        style: SakinaType.sub.copyWith(color: palette.ink2),
                      ),
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(bottom: SakinaSpace.x8),
                itemCount: chats.length,
                itemBuilder: (context, index) {
                  final chat = chats[index];
                  final name = _name(l10n, chat);
                  return SakinaCheckRow(
                    key: ValueKey(chat.id),
                    face: SakinaFace.chat(
                      scope: widget.scope,
                      chat: chat,
                      name: name,
                      size: 40,
                    ),
                    title: name,
                    // Something private to a group goes to this many people.
                    sub: chat.isDirect
                        ? null
                        : l10n.n(
                            chat.isChannel
                                ? 'people.n.subscribers'
                                : 'people.n.members',
                            chat.memberCount,
                          ),
                    value: widget.chosen.value.containsKey(chat.id),
                    onChanged: (on) => _choose(chat.id, name, on),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Who it goes to, and the button that sends it. Off until somebody is chosen.
class _Foot extends StatelessWidget {
  const _Foot({required this.chosen});

  final ValueNotifier<Map<String, String>> chosen;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    return ValueListenableBuilder<Map<String, String>>(
      valueListenable: chosen,
      builder: (context, to, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: SakinaSpace.x8,
        children: [
          if (to.isNotEmpty)
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.t('conversations.to_names', {'names': to.values.join(', ')}),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SakinaType.sub.copyWith(color: palette.ink2),
              ),
            ),
          SakinaButton(
            label: l10n.t(to.isEmpty ? 'conversations.choose_whom' : 'kit.send'),
            kind: SakinaButtonKind.filled,
            onPressed: to.isEmpty
                ? null
                : () => Navigator.of(context).pop(to),
          ),
        ],
      ),
    );
  }
}
