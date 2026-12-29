// Whom to write to: the people this phone knows, and anybody by their whole
// @name.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../account_models.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../empty_state.dart';
import '../../../face.dart';
import '../../../field.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../../row.dart';
import '../../section.dart';
import 'add_people_page.dart';
import 'room_form_page.dart';
import 'people_parts.dart';

class NewChatPage extends StatefulWidget {
  const NewChatPage({
    super.key,
    required this.scope,
    this.find = false,
    this.words = '',
  });

  final SectionScope scope;

  /// Opened to look for somebody: the keyboard comes with the page.
  final bool find;

  /// What the field holds as the page opens, and is looked for at once.
  final String words;

  /// How long after the last letter of a whole @name the server is asked.
  static const pause = Duration(milliseconds: 400);

  @override
  State<NewChatPage> createState() => _NewChatPageState();
}

/// What the server said to the @name that stands in the field: nothing yet,
/// somebody, nobody, or that it could not be asked.
class _Answer {
  const _Answer({this.asking = false, this.target, this.error});

  final bool asking;
  final LinkTarget? target;
  final Object? error;
}

class _NewChatPageState extends State<NewChatPage> {
  final _find = TextEditingController();
  Timer? _wait;

  /// The whole @name in the field, or null when it is not one.
  String? _handle;
  _Answer? _answer;
  bool _wasOffline = false;
  String? _opening;

  SectionScope get _scope => widget.scope;

  late final _scans = widget.scope.pages.scans;

  static final _whole = RegExp(r'^[a-z][a-z0-9_]{4,31}$');

  @override
  void initState() {
    super.initState();
    _wasOffline = isOffline(_scope.repository);
    _scope.repository.addListener(_heard);
    if (widget.words.isNotEmpty) {
      _find.text = widget.words;
      _typed(widget.words);
    }
  }

  @override
  void dispose() {
    _scope.repository.removeListener(_heard);
    _wait?.cancel();
    _find.dispose();
    super.dispose();
  }

  /// A connection that came back lets the @name be asked for after all.
  void _heard() {
    final offline = isOffline(_scope.repository);
    if (offline == _wasOffline) return;
    _wasOffline = offline;
    if (!offline && _handle != null && _answer?.target == null) {
      _handle = null;
      _typed(_find.text);
    }
  }

  void _typed(String value) {
    _wait?.cancel();
    final handle = bareName(value);
    if (!_whole.hasMatch(handle) || isOffline(_scope.repository)) {
      setState(() {
        _handle = null;
        _answer = null;
      });
      return;
    }
    if (_known().any((person) => person.username == handle)) {
      setState(() {
        _handle = null;
        _answer = null;
      });
      return;
    }
    if (handle != _handle) {
      _handle = handle;
      _answer = const _Answer(asking: true);
    }
    if (_answer!.asking) _wait = Timer(NewChatPage.pause, () => _ask(handle));
    setState(() {});
  }

  Future<void> _ask(String handle) async {
    try {
      final target = await _scope.repository.people.find(handle);
      if (!mounted || handle != _handle) return;
      setState(() => _answer = _Answer(target: target));
      _say(target, handle);
    } on Exception catch (err) {
      if (!mounted || handle != _handle) return;
      setState(() => _answer = _Answer(error: err));
    }
  }

  /// A screen reader is told what came.
  void _say(LinkTarget? target, String handle) {
    final l10n = L10n.of(context);
    Spoken.say(
      context,
      switch (target) {
        PersonTarget(:final person) => person.displayName,
        ChannelTarget(:final channel) => channel.title ?? '@${channel.username}',
        null => l10n.t('people.new.none_handle_title', {'handle': handle}),
      },
    );
  }

  List<PublicUser> _known() => [
        ..._scope.repository.people.recent,
        ..._scope.repository.people.fromGroups,
      ];

  Future<void> _write(PublicUser person) async {
    if (_opening != null) return;
    _opening = person.id;
    await writeTo(context, _scope, person.id, fresh: true);
    _opening = null;
  }

  void _push(Widget page) =>
      Navigator.of(context).push<void>(SakinaPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => PeopleView(scope: _scope, builder: _page);

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    final offline = isOffline(_scope.repository);
    final typed = _find.text.trim();

    return SakinaPage(
      title: SakinaTitle(l10n.t('people.new.title')),
      banner: PeopleFind(
        notice: offline
            ? SakinaBanner(icon: SakinaIcons.offline, text: l10n.t('people.new.offline'))
            : null,
        child: SakinaSearchField(
          controller: _find,
          hint: l10n.t('people.new.hint'),
          autofocus: widget.find,
          onChanged: _typed,
        ),
      ),
      slivers: typed.isEmpty ? _atRest(context) : _found(context, typed),
    );
  }

  List<Widget> _atRest(BuildContext context) {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final people = repository.people;
    final offline = isOffline(repository);
    final recent = people.recent;
    final rooms = people.fromGroups;

    return [
      sliverOf([
        ValueListenableBuilder(
          valueListenable: _scans,
          builder: (context, scans, _) => !scans
              ? const SizedBox.shrink()
              : LeadRow(
                  icon: SakinaIcons.scan,
                  title: l10n.t('people.new.scan'),
                  goesOn: true,
                  onTap: offline ? null : () => _scope.pages.scan(context, _scope),
                ),
        ),
        LeadRow(
          icon: SakinaIcons.newGroup,
          title: l10n.t('people.new.group'),
          goesOn: true,
          onTap: offline ? null : () => _push(AddPeoplePage(scope: _scope)),
        ),
        LeadRow(
          icon: SakinaIcons.channel,
          title: l10n.t('people.new.channel'),
          goesOn: true,
          onTap: offline ? null : () => _push(RoomFormPage.newChannel(scope: _scope)),
        ),
        LeadRow(
          icon: SakinaIcons.newPerson,
          title: l10n.t('people.new.invite'),
          goesOn: true,
          onTap: () => _scope.pages.invite(context, _scope),
        ),
        if (recent.isEmpty && rooms.isEmpty)
          PeopleNote(
            l10n.t('people.new.first'),
            style: SakinaType.sub.copyWith(color: SakinaPalette.of(context).ink2),
            top: SakinaSpace.x24,
          ),
      ]),
      if (recent.isNotEmpty)
        sliverOf([
          SakinaGroup(
            title: l10n.t('people.new.recent'),
            children: [
              for (final person in recent)
                PersonRow(scope: _scope, user: person, onTap: () => _write(person)),
            ],
          ),
        ]),
      if (rooms.isNotEmpty)
        sliverOf([
          SakinaGroup(
            title: l10n.t('people.new.rooms'),
            children: [
              for (final person in rooms) _fromGroup(person),
            ],
          ),
        ]),
    ];
  }

  /// Somebody of a group with whom there is no chat yet. Without a connection
  /// what is written to them waits like any other message.
  Widget _fromGroup(PublicUser person) {
    final rooms = _scope.repository.people.sharedGroups(person.id);
    return PersonRow(
      scope: _scope,
      user: person,
      sub: rooms.isEmpty ? null : rooms.map((room) => room.title ?? '').join(', '),
      onTap: () => _write(person),
    );
  }

  List<Widget> _found(BuildContext context, String typed) {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final people = repository.people;
    final offline = isOffline(repository);
    final bare = bareName(typed);
    final yours = [
      for (final person in _known())
        if (matchesPerson(userName(l10n, _scope, person), person.username, typed))
          person,
    ];

    final sections = <Widget>[];
    if (yours.isNotEmpty) {
      sections.add(SakinaGroup(
        title: l10n.t('people.new.yours'),
        children: [
          for (final person in yours)
            () {
              final sub = [
                if (nowOf(_scope, person).username case final String name) '@$name',
                for (final room in people.sharedGroups(person.id)) room.title ?? '',
              ].join(', ');
              return PersonRow(
                scope: _scope,
                user: person,
                sub: sub.isEmpty ? null : sub,
                onTap: () => _write(person),
              );
            }(),
        ],
      ));
    }

    final whole = _whole.hasMatch(bare) &&
        !yours.any((person) => person.username == bare);
    if (whole && offline) {
      sections.add(SakinaGroup(
        foot: l10n.t('people.new.offline_handle', {'handle': bare}),
        children: const [],
      ));
    } else if (whole && _answer != null && _handle == bare) {
      final hit = _hit(context, _answer!);
      if (hit != null) sections.add(hit);
    }

    if (sections.isNotEmpty) return [sliverOf(sections)];

    // Nothing: say why strangers are not here, and give the two ways round.
    final asName = typed.startsWith('@') ||
        (RegExp(r'^[a-z0-9_]+$').hasMatch(bare) && RegExp(r'[\d_]').hasMatch(bare));
    return [
      SliverFillRemaining(
        child: Semantics(
          liveRegion: true,
          child: EmptyState(
            title: asName
                ? l10n.t('people.new.none_handle_title', {'handle': bare})
                : l10n.t('people.new.none_title', {'q': typed}),
            body: l10n.t(asName ? 'people.new.none_handle_body' : 'people.new.none_body'),
            action: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: SakinaSpace.x8,
              children: [
                SakinaButton(
                  label: l10n.t('people.new.invite'),
                  kind: SakinaButtonKind.filled,
                  onPressed: () => _scope.pages.invite(context, _scope),
                ),
                if (_scans.value)
                  SakinaButton(
                    label: l10n.t('people.new.scan'),
                    onPressed: offline ? null : () => _scope.pages.scan(context, _scope),
                  ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  /// The one answer to a whole @name, or nothing when there is nobody by it.
  Widget? _hit(BuildContext context, _Answer answer) {
    final l10n = L10n.of(context);
    final title = l10n.t('people.new.exact', {'handle': _handle!});
    if (answer.asking) {
      return SakinaGroup(
        title: title,
        children: [SakinaRow(title: l10n.t('people.new.looking', {'handle': _handle!}))],
      );
    }
    if (answer.error case final Object error) {
      return SakinaGroup(title: title, foot: l10n.problem(error), children: const []);
    }
    final Widget row;
    switch (answer.target) {
      case PersonTarget(:final person):
        final user = PublicUser(
          id: person.id,
          displayName: person.displayName,
          username: person.username,
          avatarKey: person.avatarKey,
        );
        final self = person.id == _scope.repository.selfId;
        final known = _scope.repository.people.chatWithKnown(person.id) != null;
        row = PersonRow(
          scope: _scope,
          user: user,
          sub: self
              ? l10n.t('people.you')
              : known
                  ? '@${person.username}'
                  : l10n.t('people.new.stranger'),
          onTap: self
              ? _toProfile
              : () => _scope.pages.person(context, _scope, person.id),
        );
      case ChannelTarget(:final channel):
        final name = channel.title?.trim().isNotEmpty ?? false
            ? channel.title!
            : '@${channel.username}';
        final joined = chatById(_scope, channel.id) != null;
        row = SakinaRow(
          face: SakinaFace(
            photos: _scope.photos,
            id: channel.id,
            name: name,
            photoKey: channel.avatarKey,
            size: peopleFace,
            room: true,
          ),
          title: name,
          sub: l10n.n('people.n.subscribers', channel.memberCount),
          onTap: joined
              ? () => _scope.pages.chat(context, _scope, channel.id, fresh: true)
              : () => _scope.pages.channel(context, _scope, channel),
        );
      case null:
        return null;
    }
    return SakinaGroup(title: title, children: [row]);
  }

  /// One's own @name: the page about oneself is the other tab.
  void _toProfile() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    _scope.tab.value = 'profile';
  }
}
