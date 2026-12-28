// Search: a person, a chat or a word, in what is on this phone. The server is
// not asked, so it works without a connection too.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../search_words.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../empty_state.dart';
import '../../../face.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../person.dart';
import '../../../field.dart';
import '../../../row.dart';
import '../../section.dart';
import '../chat_words.dart';
import 'chat_row.dart';

/// With [chatId], the messages of that chat only.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.scope, this.chatId});

  final SectionScope scope;
  final String? chatId;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  /// From the last letter until what is on the phone is looked through.
  static const _pause = Duration(milliseconds: 150);

  /// So many messages at once; the repository gives as many the first time.
  static const _page = 50;

  /// So many of the chats opened lately.
  static const _lately = 5;

  final _words = TextEditingController();
  late String? _chatId = widget.chatId;

  Timer? _timer;
  int _asked = 0;

  /// What was found, and for which words. Null while nothing is looked for.
  Found? _found;
  String _for = '';
  int _most = _page;
  bool _fetching = false;

  SectionScope get _scope => widget.scope;
  ChatRepository get _repository => _scope.repository;

  @override
  void initState() {
    super.initState();
    _repository.addListener(_changed);
  }

  @override
  void dispose() {
    _repository.removeListener(_changed);
    _timer?.cancel();
    _words.dispose();
    super.dispose();
  }

  /// Something on the phone changed: it may be found now, or no longer.
  void _changed() {
    if (_found != null && !(_timer?.isActive ?? false)) {
      _timer = Timer(_pause, _look);
    }
  }

  void _typed(String words) {
    _timer?.cancel();
    if (words.trim().isEmpty) {
      _asked += 1;
      setState(() {
        _found = null;
        _for = '';
        _most = _page;
      });
      return;
    }
    _timer = Timer(_pause, _look);
  }

  Future<void> _look() async {
    final words = _words.text.trim();
    if (words.isEmpty) return;
    final ask = ++_asked;
    if (words != _for) _most = _page;
    var found = await _repository.search(words, chatId: _chatId);
    if (_most > _page) {
      found = Found(
        chats: found.chats,
        people: found.people,
        messages: await _repository.store
            .findMessages(wordsOf(words), chatId: _chatId, limit: _most),
      );
    }
    // Something else was typed meanwhile.
    if (!mounted || ask != _asked) return;
    setState(() {
      _found = found;
      _for = words;
      _fetching = false;
    });
  }

  bool _scrolled(ScrollNotification at) {
    final found = _found;
    if (found != null &&
        !_fetching &&
        found.messages.length >= _most &&
        at.metrics.extentAfter < at.metrics.viewportDimension) {
      _fetching = true;
      _most += _page;
      unawaited(_look());
    }
    return false;
  }

  void _everywhere() {
    setState(() => _chatId = null);
    unawaited(_look());
  }

  ChatSummary? _chat(String id) =>
      _repository.chats.where((chat) => chat.id == id).firstOrNull;

  String _name(L10n l10n, ChatSummary chat) => chatTitle(
        l10n,
        chat,
        selfId: _repository.selfId,
        nameOf: _repository.nameOf,
      );

  Widget _chatRow(L10n l10n, ChatSummary chat) {
    final name = _name(l10n, chat);
    return SakinaRow(
      key: ValueKey('chat ${chat.id}'),
      face: SakinaFace.chat(scope: _scope, chat: chat, name: name, size: 40),
      title: name,
      onTap: () => _scope.pages.chat(context, _scope, chat.id),
    );
  }

  Widget _personRow(L10n l10n, PublicUser person) {
    final name = personName(l10n, known: _repository.nameOf(person.id), user: person);
    return SakinaRow(
      key: ValueKey('person ${person.id}'),
      face: SakinaFace.person(scope: _scope, user: person, name: name, size: 40),
      title: name,
      onTap: () => _scope.pages.person(context, _scope, person.id),
    );
  }

  Widget _messageRow(BuildContext context, L10n l10n, Message message) {
    final chat = _chat(message.chatId);
    if (chat == null) return const SizedBox.shrink();
    final selfId = _repository.selfId;
    final mine = message.senderId == selfId;
    final author = mine
        ? l10n.t('conversations.you')
        : personName(
            l10n,
            known: _repository.nameOf(message.senderId),
            user: memberOf(chat, message.senderId),
          );

    // Inside one chat every row would repeat its name, so there the row says
    // who wrote it. A channel speaks in its own name.
    final inside = _chatId != null;
    final byAuthor = inside && !chat.isChannel;
    final name = byAuthor ? author : _name(l10n, chat);
    final who = !inside && chat.isGroup
        ? (mine ? author : firstNameOf(author))
        : null;

    final line = messageLine(l10n, message);
    final excerpt = _excerpt(context, line.text, who: who, sign: line.icon != null);

    final other = chat.isDirect
        ? chat.members.where((member) => member.id != selfId).firstOrNull
        : null;
    final data = ChatRowData(
      id: chat.id,
      name: name,
      faceName: byAuthor && mine ? _repository.nameOf(selfId) : null,
      faceId: byAuthor ? message.senderId : other?.id ?? chat.id,
      photoKey: byAuthor
          ? _repository.person(message.senderId)?.avatarKey
          : chat.isDirect
              ? other?.avatarKey
              : chat.avatarKey,
      room: !byAuthor && !chat.isDirect,
      time: listTime(l10n, message.createdAt),
      who: who,
      icon: line.icon,
      kindWord: null,
      text: excerpt.text,
      hit: excerpt.hit,
      draft: false,
      failed: false,
      typing: null,
      tick: null,
      muted: false,
      pinned: false,
      unread: 0,
      canLeave: false,
      channel: chat.isChannel,
    );
    return ListChatRow(
      key: ValueKey('message ${message.clientId}'),
      data: data,
      photos: _scope.photos,
      onTap: () => _scope.pages.chat(context, _scope, chat.id, seq: message.seq),
    );
  }

  /// The words of a result, beginning a word or two before what was found when
  /// the line is too long for it to be seen otherwise.
  ({String text, TextRange? hit}) _excerpt(
    BuildContext context,
    String line, {
    required String? who,
    required bool sign,
  }) {
    final hit = findFolded(line, _for);
    if (hit == null) return (text: line, hit: null);
    final width = math.min(
      MediaQuery.sizeOf(context).width,
      SakinaLayout.readableColumnWidth,
    );
    final size = MediaQuery.textScalerOf(context).scale(16) / 16;
    final free = ((width - 96) / (8.6 * size)).floor() -
        (who == null ? 0 : who.length + 2) -
        (sign ? 2 : 0);
    final at = hit.start;
    final length = hit.end - hit.start;
    if (hit.end + 1 <= free) return (text: line, hit: hit);
    final int back = math.max(0, math.min(12, ((free - length) / 3).floor()));
    final int early = math.max(0, at - back);
    final gap = line.substring(early, at).indexOf(' ');
    final from = gap >= 0 ? early + gap + 1 : at;
    if (from == 0) return (text: line, hit: hit);
    return (
      text: '…${line.substring(from)}',
      hit: TextRange(start: at - from + 1, end: hit.end - from + 1),
    );
  }

  List<Widget> _results(BuildContext context, L10n l10n) {
    final found = _found;
    if (found == null) {
      if (_chatId != null) return const [];
      final recent = [
        for (final id in _repository.recentlyOpened)
          if (_chat(id) case final ChatSummary chat when !chat.archived) chat,
      ].take(_lately);
      return [
        if (recent.isNotEmpty)
          SliverToBoxAdapter(
            child: SakinaGroup(
              title: l10n.t('conversations.recent'),
              children: [for (final chat in recent) _chatRow(l10n, chat)],
            ),
          ),
      ];
    }

    if (found.isEmpty) {
      final inside = _chatId != null;
      return [
        SliverToBoxAdapter(
          child: EmptyState(
            title: l10n.t('conversations.none_title', {'q': _for}),
            body: l10n.t(inside
                ? 'conversations.none_here_body'
                : 'conversations.none_body'),
            action: SakinaButton(
              label: l10n.t(inside
                  ? 'conversations.search_all'
                  : 'conversations.find_person'),
              kind: SakinaButtonKind.filled,
              wide: false,
              onPressed: inside
                  ? _everywhere
                  : () => _scope.pages.newChat(
                        context,
                        _scope,
                        words: _words.text.trim(),
                      ),
            ),
          ),
        ),
      ];
    }

    final people = [
      for (final chat in found.chats) _chatRow(l10n, chat),
      for (final person in found.people) _personRow(l10n, person),
    ];
    return [
      if (people.isNotEmpty)
        SliverToBoxAdapter(
          child: SakinaGroup(
            title: l10n.t('conversations.people_chats'),
            children: people,
          ),
        ),
      if (found.messages.isNotEmpty) ...[
        SliverToBoxAdapter(
          child: SakinaGroup(
            title: l10n.t('conversations.messages'),
            children: const [],
          ),
        ),
        SliverList.builder(
          itemCount: found.messages.length,
          itemBuilder: (context, index) =>
              _messageRow(context, l10n, found.messages[index]),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final media = MediaQuery.of(context);
    final apple = isApple(context);
    final hint = l10n.t(_chatId == null ? 'kit.search' : 'conversations.search_here');

    // The arrow and the field take the place of a title, in the room the header
    // leaves for it: between its two sides.
    final aside = math.max(SakinaSpace.x16, SakinaPageSides.of(context));
    final wide =
        SakinaPageSides.of(context) > SakinaLayout.of(context).gutter;
    final taken = apple
        // The arrow is drawn 2 inside what a finger finds.
        ? aside * 2 - 2
        : aside + (wide ? aside - SakinaSpace.x12 : SakinaSpace.x4) +
            SakinaSpace.x4;
    final width = media.size.width - media.padding.horizontal - taken;

    return NotificationListener<ScrollNotification>(
      onNotification: _scrolled,
      child: ListenableBuilder(
        listenable: _repository,
        builder: (context, _) => SakinaPage(
          title: SakinaTitle('', label: hint),
          leading: SizedBox(
            width: width,
            child: Row(
              spacing: apple ? 6 : SakinaSpace.x4,
              children: [
                SakinaIconButton(
                  icon: apple ? SakinaIcons.backApple : SakinaIcons.back,
                  label: l10n.t('kit.back'),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: SakinaSearchField(
                    controller: _words,
                    hint: hint,
                    autofocus: true,
                    onChanged: _typed,
                  ),
                ),
              ],
            ),
          ),
          slivers: _results(context, l10n),
        ),
      ),
    );
  }
}

/// Where in [line] what was looked for stands: the whole of [asked] when it is
/// there as it was typed, its first word otherwise. Null when the letters are
/// not in this line.
TextRange? findFolded(String line, String asked) {
  // The line as the search compares it, and for each of its letters where it
  // comes from.
  final folded = StringBuffer();
  final from = <int>[];
  final ends = <int>[];
  var at = 0;
  for (final rune in line.runes) {
    final wide = rune > 0xffff ? 2 : 1;
    final plain = foldWords(String.fromCharCode(rune));
    final space = plain.isEmpty && String.fromCharCode(rune).trim().isEmpty;
    final part = space ? ' ' : plain;
    if (part.isEmpty && ends.isNotEmpty) {
      // A mark over the letter before it.
      ends[ends.length - 1] = at + wide;
    }
    for (var i = 0; i < part.length; i++) {
      folded.write(part[i]);
      from.add(at);
      ends.add(at + wide);
    }
    at += wide;
  }

  final text = folded.toString();
  final words = wordsOf(asked);
  for (final part in [foldWords(asked), ...words]) {
    if (part.isEmpty) continue;
    final found = text.indexOf(part);
    if (found >= 0) {
      return TextRange(start: from[found], end: ends[found + part.length - 1]);
    }
  }
  return null;
}
