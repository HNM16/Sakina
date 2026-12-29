// What the pages about people, groups and channels have in common.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../account_models.dart';
import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../search_words.dart';
import '../../../../still.dart';
import '../../../../text_size.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../person.dart';
import '../../../row.dart';
import '../../section.dart';

/// The face in a row of a person.
const double peopleFace = 48;

/// Nothing can be asked of the server now.
bool isOffline(ChatRepository repository) => repository.line != LineState.fine;

/// Built again when the chats or what is known of people changes, so that an
/// open page hears of what others do.
class PeopleView extends StatelessWidget {
  const PeopleView({super.key, required this.scope, required this.builder});

  final SectionScope scope;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) => BuildsWhenStill(
        listenable: Listenable.merge([scope.repository, scope.repository.people]),
        builder: builder,
      );
}

/// Somebody as they are now: a list from before may hold an older name.
PublicUser nowOf(SectionScope scope, PublicUser user) =>
    scope.repository.person(user.id) ?? user;

String userName(L10n l10n, SectionScope scope, PublicUser user) => personName(
      l10n,
      known: scope.repository.nameOf(user.id),
      user: nowOf(scope, user),
    );

ChatSummary? chatById(SectionScope scope, String id) =>
    scope.repository.chats.where((chat) => chat.id == id).firstOrNull;

Widget userFace(
  SectionScope scope,
  L10n l10n,
  PublicUser user, {
  double size = peopleFace,
}) =>
    SakinaFace.person(
      scope: scope,
      user: nowOf(scope, user),
      name: userName(l10n, scope, user),
      size: size,
    );

/// An error as a sentence in a notice, if the page is still there.
void sayProblem(BuildContext context, Object error) {
  if (context.mounted) showSakinaSnack(context, L10n.of(context).problem(error));
}

/// Opens the direct chat with somebody, making it if there is none.
/// [fresh]: Back then leads to the list.
Future<void> writeTo(
  BuildContext context,
  SectionScope scope,
  String personId, {
  bool fresh = false,
}) async {
  try {
    final chat = await scope.repository.people.chatWith(personId);
    if (context.mounted) await scope.pages.chat(context, scope, chat.id, fresh: fresh);
  } on Exception catch (err) {
    if (context.mounted) sayProblem(context, err);
  }
}

/// A person in a list: face, name, a line under it.
class PersonRow extends StatelessWidget {
  const PersonRow({
    super.key,
    required this.scope,
    required this.user,
    this.sub,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.label,
  });

  final SectionScope scope;
  final PublicUser user;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return SakinaRow(
      face: userFace(scope, l10n, user),
      title: userName(l10n, scope, user),
      sub: sub,
      subLines: 2,
      trailing: trailing,
      enabled: enabled,
      onTap: onTap,
      label: label,
    );
  }
}

/// Something to do, with its sign in the column of the faces, so that its words
/// begin where the names under it do.
class LeadRow extends StatelessWidget {
  const LeadRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.goesOn = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback? onTap;

  /// It opens a page: an iPhone shows it with an arrow.
  final bool goesOn;

  static const double _least = 56;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final enabled = onTap != null;
    return SakinaPress(
      onTap: onTap,
      enabled: enabled,
      tone: isApple(context) ? palette.raised : palette.pressed,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _least),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: SakinaLayout.of(context).gutter,
            vertical: SakinaSpace.x8,
          ),
          child: Row(
            children: [
              SizedBox(
                width: peopleFace,
                child: ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: 24,
                    color: enabled ? palette.mountain : palette.inkOff,
                  ),
                ),
              ),
              const SizedBox(width: SakinaSpace.x12),
              Expanded(
                child: Text(
                  title,
                  style: SakinaType.body.copyWith(
                    color: enabled ? palette.ink : palette.inkOff,
                  ),
                ),
              ),
              if (goesOn && enabled && isApple(context)) ...[
                const SizedBox(width: SakinaSpace.x12),
                Icon(
                  SakinaIcons.onward,
                  size: 20,
                  color: enabled ? palette.mountain : palette.inkOff,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Words that stand at the side of a page: what a section is about, or that
/// there is nothing. [said] makes a screen reader say them when they change.
class PeopleNote extends StatelessWidget {
  const PeopleNote(
    this.text, {
    super.key,
    this.style,
    this.loss = false,
    this.said = false,
    this.top = 0,
    this.bottom = SakinaSpace.x16,
  });

  final String text;
  final TextStyle? style;
  final bool loss;
  final bool said;
  final double top;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final side = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, top, side, bottom),
      child: Semantics(
        container: true,
        liveRegion: said,
        child: Text(
          text,
          style: (style ?? SakinaType.body.copyWith(color: palette.ink2))
              .copyWith(color: loss ? palette.lossInk : null),
        ),
      ),
    );
  }
}

/// A button over the width of the page, as far from its sides as a row is.
class PageButton extends StatelessWidget {
  const PageButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = SakinaButtonKind.filled,
    this.bottom = SakinaSpace.x8,
  });

  final String label;
  final VoidCallback? onPressed;
  final SakinaButtonKind kind;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final side = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, 0, side, bottom),
      child: SakinaButton(label: label, onPressed: onPressed, kind: kind),
    );
  }
}

/// The field over a list of people, in the head of its page: 4 under what is
/// over it and 8 over the first row. An iPhone draws the field 2 inside what a
/// finger finds, and its notice keeps its own room under it.
class PeopleFind extends StatelessWidget {
  const PeopleFind({super.key, this.notice, required this.child});

  /// What is wrong just now, over the field.
  final Widget? notice;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final apple = isApple(context);
    // Glass stands in line with the buttons of the header, 16 from the sides.
    final sides = SakinaPageSides.of(context);
    final side = apple ? math.max(SakinaSpace.x16, sides) : sides;
    final top = notice == null
        ? SakinaSpace.x4
        : apple
            ? 0.0
            : SakinaSpace.x12;
    final inside = apple ? 2.0 : 0.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice case final Widget said) said,
        Padding(
          key: const ValueKey('find'),
          padding: EdgeInsets.fromLTRB(
            side,
            math.max(0, top - inside),
            side,
            SakinaSpace.x8 - inside,
          ),
          child: child,
        ),
      ],
    );
  }
}

/// Children as one sliver, wide as the page.
Widget sliverOf(List<Widget> children) => SliverList(
      delegate: SliverChildListDelegate(children),
    );

// Cheap phones have no ғ ӣ қ ӯ ҳ ҷ, so people type the nearest Russian
// letter, and often a name in Latin letters. All of it finds them.
const _latin = <String, String>{
  'а': 'a', 'б': 'b', 'в': 'v', 'г': 'g', 'ғ': 'gh', 'д': 'd', 'е': 'e',
  'ё': 'yo', 'ж': 'zh', 'з': 'z', 'и': 'i', 'ӣ': 'i', 'й': 'y', 'к': 'k',
  'қ': 'q', 'л': 'l', 'м': 'm', 'н': 'n', 'о': 'o', 'п': 'p', 'р': 'r',
  'с': 's', 'т': 't', 'у': 'u', 'ӯ': 'u', 'ф': 'f', 'х': 'kh', 'ҳ': 'h',
  'ц': 'ts', 'ч': 'ch', 'ҷ': 'j', 'ш': 'sh', 'щ': 'sh', 'ъ': '', 'ы': 'y',
  'ь': '', 'э': 'e', 'ю': 'yu', 'я': 'ya',
};

String _inLatin(String text) =>
    text.toLowerCase().split('').map((letter) => _latin[letter] ?? letter).join();

String _loose(String text) =>
    text.replaceAll('gh', 'g').replaceAll('kh', 'h').replaceAll('q', 'k');

String _plain(String text) => foldWords(text).replaceAll('й', 'и');

final _between = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// What was typed without the @ and in small letters: an @name, if it is one.
String bareName(String typed) =>
    typed.trim().replaceFirst(RegExp('^@'), '').toLowerCase();

/// Whether a word of the name, or the @name, begins with what was typed.
bool matchesPerson(String name, String? username, String typed) {
  final bare = bareName(typed);
  if (bare.isEmpty) return false;
  if (username != null && username.startsWith(bare)) return true;
  final ways = [
    _plain(name),
    _plain(name.toLowerCase().replaceAll('ҷ', 'дж')),
    _loose(_inLatin(name)),
  ];
  final asked = [_plain(bare), _loose(bare)];
  return ways.any(
    (way) => asked.any((one) => ' ${way.replaceAll(_between, ' ')}'.contains(' $one')),
  );
}

/// Asks for every member of a room, a page of a hundred at a time. The server
/// gives a reader of a channel its owner and admins only.
Future<void> loadAllMembers(SectionScope scope, String chatId) async {
  final people = scope.repository.people;
  await people.loadMembers(chatId);
  for (var pages = 0; pages < 100 && !(people.membersOf(chatId)?.all ?? true); pages++) {
    final held = people.membersOf(chatId)!.people.length;
    await people.loadMembers(chatId, more: true);
    if (people.membersOf(chatId)!.people.length <= held) return;
  }
}

/// A page that shows the members of a room. It asks the server for them, and
/// once more when the connection is back and they did not come.
mixin AsksForMembers<W extends StatefulWidget> on State<W> {
  SectionScope get membersScope;
  String get membersRoom;

  /// They are on their way.
  bool membersComing = false;

  /// Why they did not come, the last time.
  Object? membersProblem;

  LineState? _line;
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    membersScope.repository.addListener(_heardLine);
    askForMembers();
  }

  @override
  void dispose() {
    membersScope.repository.removeListener(_heardLine);
    super.dispose();
  }

  Future<void> askForMembers() async {
    final asked = ++_asked;
    setState(() {
      membersComing = true;
      membersProblem = null;
    });
    Object? problem;
    try {
      await loadAllMembers(membersScope, membersRoom);
    } on Exception catch (err) {
      debugPrint('the members did not come (${err.runtimeType})');
      problem = err;
    }
    if (asked != _asked) return;
    takeWhenStill(() {
      membersComing = false;
      membersProblem = problem;
    });
  }

  void _heardLine() {
    final line = membersScope.repository.line;
    final back = line == LineState.fine && _line != line;
    _line = line;
    if (back && membersProblem != null) unawaited(askForMembers());
  }
}

/// Why something did not come, and the button that asks for it again.
class PeopleFailed extends StatelessWidget {
  const PeopleFailed({
    super.key,
    required this.error,
    required this.onAgain,
    this.top = SakinaSpace.x16,
  });

  final Object error;
  final VoidCallback onAgain;
  final double top;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PeopleNote(l10n.problem(error), said: true, top: top),
        PageButton(
          label: l10n.t('kit.retry'),
          kind: SakinaButtonKind.plain,
          onPressed: onAgain,
        ),
      ],
    );
  }
}

/// One row of the members of a room: the role in words at the right, or under
/// the name where the letters are large.
class MemberRow extends StatelessWidget {
  const MemberRow({
    super.key,
    required this.scope,
    required this.member,
    required this.roomId,
  });

  final SectionScope scope;
  final ChatMember member;
  final String roomId;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final large = SakinaTextSize.isLarge(context);
    final self = member.user.id == scope.repository.selfId;
    final name = userName(l10n, scope, member.user);
    final role = switch (member.role) {
      'owner' => l10n.t('people.role.owner'),
      'admin' => l10n.t('people.role.admin'),
      _ => null,
    };
    final under = [
      if (self) l10n.t('people.you'),
      if (large && role != null) role,
    ].join(', ');
    return PersonRow(
      scope: scope,
      user: member.user,
      sub: under.isEmpty ? null : under,
      trailing: large || role == null
          ? null
          : ExcludeSemantics(
              child: Text(
                role,
                style: SakinaType.sub.copyWith(color: SakinaPalette.of(context).ink2),
              ),
            ),
      label: [name, if (self) l10n.t('people.you'), if (role != null) role].join(', '),
      onTap: self
          ? null
          : () => scope.pages.person(context, scope, member.user.id, roomId: roomId),
    );
  }
}
