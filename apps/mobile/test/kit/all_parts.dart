import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/layout.dart';
import 'package:sakina/src/photo_store.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/empty_state.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/field.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/identity.dart';
import 'package:sakina/src/ui/indicators.dart';
import 'package:sakina/src/ui/motion_primitives.dart';
import 'package:sakina/src/ui/notice.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/qr.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/skeletons.dart';

/// Every shared part in every state it has, sorted into pages as they stand in
/// the prototype's own specimen (`docs/design/app/screens/systems/specimen.js`),
/// so that a picture of one can be laid beside a picture of the other. The
/// names of people are those of the prototype.
///
/// Not a page of the app: it is here for the tests and for pictures.
class AllParts {
  AllParts({required this.photos, this.photo});

  final PhotoStore photos;

  /// A picture that is on this phone, for the faces that have one.
  final File? photo;

  late final Map<String, WidgetBuilder> pages = {
    'faces': (context) => _page(context, _faces(context)),
    'identity': (context) => _page(context, _identity(context)),
    'rows': (context) => _page(context, _rows(context)),
    'settings': (context) => _page(context, _settings(context)),
    'first-level': (context) => _page(context, _firstLevel(context)),
    'buttons': (context) => _page(context, _buttons(context)),
    'fields': (context) => _page(context, _fields(context)),
    'bubbles': (context) => _chat(context, _bubbles(context)),
    'stamps': (context) => _chat(context, _stamps(context)),
    'notices': (context) => _page(context, _notices(context)),
    'waiting': (context) => _page(context, _waiting(context)),
    'qr': (context) => _page(context, _qr(context)),
    'empty': (context) => empty(context),
    'list': (context) => list(context),
    'chat': (context) => chat(context),
    'form': (context) => form(context),
    'search': (context) => search(context),
  };

  static void _nothing() {}

  Widget _face(String id, String name,
          {double size = 52, bool room = false, bool picture = false}) =>
      SakinaFace(
        photos: photos,
        id: id,
        name: name,
        size: size,
        room: room,
        file: picture ? photo : null,
      );

  Widget _page(BuildContext context, List<Widget> children) => SakinaPage(
        title: SakinaTitle(L10n.of(context).t('you.appearance')),
        slivers: [SliverList.list(children: children)],
      );

  Widget _chat(BuildContext context, List<Widget> children) => SakinaPage(
        title: SakinaTitle(L10n.of(context).t('people.person.shared')),
        ground: SakinaGround.chat,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(8),
            sliver: SliverList.list(children: children),
          ),
        ],
      );

  Widget _pad(Widget child) =>
      Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: child);

  List<Widget> _faces(BuildContext context) {
    const six = [
      ('madina', 'Мадина'),
      ('jamshed', 'Ҷамшед'),
      ('zarina', 'Зарина'),
      ('farrukh', 'Фаррух'),
      ('bobo', 'Бобо'),
      ('ocha', 'Оча'),
    ];
    Widget line(List<Widget> faces) =>
        _pad(Wrap(spacing: 8, runSpacing: 8, children: faces));
    return [
      line([for (final (id, name) in six) _face(id, name, size: 48)]),
      line([
        for (final (id, name) in six) _face(id, name, size: 48, room: true)
      ]),
      line([
        for (final size in [36.0, 40.0, 52.0, 96.0])
          _face('zarina', 'Зарина', size: size)
      ]),
      line([
        for (final size in [36.0, 40.0, 52.0, 96.0])
          _face('oila', 'Оила', size: size, room: true, picture: true),
      ]),
      line([
        for (final size in [36.0, 40.0, 52.0, 96.0])
          _face('ocha', 'Оча', size: size, picture: true),
      ]),
    ];
  }

  List<Widget> _identity(BuildContext context) {
    final l10n = L10n.of(context);
    return [
      SakinaIdentity(
        face: _face('jamshed', 'Ҷамшед Қодиров', size: 96),
        name: 'Ҷамшед Қодиров',
        sub: '@jamshed_q',
      ),
      _pad(SakinaButton(
        label: l10n.t('people.person.write'),
        kind: SakinaButtonKind.filled,
        onPressed: _nothing,
      )),
      SakinaIdentity(
        face: _face('mahalla', 'Маҳаллаи Гулистон', size: 96, room: true),
        name: 'Маҳаллаи Гулистон дар кӯчаи Рӯдакӣ, хонаи дувоздаҳум',
        sub: '@guliston_mahalla',
        onTap: _nothing,
      ),
      SakinaIdentity(
        face: _face('oila', 'Оила', size: 72, room: true),
        name: 'Оила',
      ),
    ];
  }

  List<Widget> _rows(BuildContext context) {
    final l10n = L10n.of(context);
    return [
      SakinaRow(
        face: _face('oila', 'Оила', room: true),
        title: 'Оила',
        sub: 'Ба бобо гӯед, ки ман хубам',
        value: '13:06',
        trailing: const Icon(SakinaIcons.pinned, size: 16),
        onTap: _nothing,
        onLongPress: _nothing,
      ),
      SakinaRow(
        face: _face('ocha', 'Оча'),
        title: 'Оча',
        sub: 'Ба ту ҳам мефиристодам, агар медонистам, ки ту дар хона ҳастӣ',
        value: '12:41',
        strong: true,
        trailing: const UnreadBadge(count: 2),
        onTap: _nothing,
      ),
      SakinaRow(
        face: _face('mahalla', 'Маҳаллаи Гулистон', room: true),
        title: 'Маҳаллаи Гулистон дар кӯчаи Рӯдакӣ',
        sub: 'Дар ин кӯчаҳо об намешавад',
        value: l10n.t('kit.yesterday'),
        strong: true,
        trailing: const UnreadBadge(count: 1200, quiet: true),
        onTap: _nothing,
        selected: true,
      ),
      SakinaRow(
        face: _face('madina', 'Мадина', size: 40),
        title: 'Мадина',
        sub: '@madina',
        onTap: _nothing,
      ),
      SakinaRow(
        face: _face('farrukh', 'Фаррух', size: 40),
        title: 'Фаррух Назаров',
        sub: '@farrukh',
        value: l10n.t('people.role.admin'),
        onTap: _nothing,
      ),
      SakinaRow(
        face: _face('bobo', 'Бобоҷон', size: 40),
        title: 'Бобоҷон',
        onTap: _nothing,
      ),
    ];
  }

  List<Widget> _settings(BuildContext context) {
    final l10n = L10n.of(context);
    void set(Object? _) {}
    return [
      SakinaGroup(
        title: l10n.t('you.notifications'),
        children: [
          SakinaSwitchRow(
            title: l10n.t('you.notify.show'),
            value: true,
            onChanged: set,
          ),
          SakinaSwitchRow(
            title: l10n.t('you.auto'),
            sub: l10n.t('you.data.no_limit'),
            value: false,
            onChanged: set,
          ),
          SakinaSwitchRow(
            title: l10n.t('you.notify.show'),
            value: true,
            onChanged: null,
          ),
          SakinaRadioRow<int>(
            title: l10n.t('you.auto.voice'),
            meta: '12 МБ',
            value: 1,
            group: 1,
            onChanged: set,
          ),
          SakinaRadioRow<int>(
            title: l10n.t('you.auto.photos'),
            meta: '120 МБ',
            value: 2,
            group: 1,
            onChanged: set,
          ),
          SakinaCheckRow(
            title: 'Оча',
            sub: l10n.t('people.add.already'),
            face: _face('ocha', 'Оча', size: 40),
            value: true,
            onChanged: set,
          ),
          SakinaCheckRow(
            title: l10n.t('kit.photo'),
            amount: '36 МБ',
            value: false,
            onChanged: set,
          ),
        ],
      ),
      SakinaGroup(
        title: l10n.t('you.data'),
        foot: l10n.t('you.blocked.empty_body'),
        children: [
          SakinaRow(
            title: l10n.t('you.appearance'),
            value: l10n.t('arrival.language.tg'),
            goesOn: true,
            onTap: _nothing,
          ),
          SakinaRow(
            title: l10n.t('you.blocked'),
            sub: l10n.t('you.blocked.foot'),
            enabled: false,
          ),
          SakinaRow(
            title: l10n.t('you.sign_out'),
            danger: true,
            onTap: _nothing,
          ),
        ],
      ),
    ];
  }

  List<Widget> _firstLevel(BuildContext context) {
    final l10n = L10n.of(context);
    return [
      SakinaGroup(
        children: [
          for (final (icon, key, value) in [
            (SakinaIcons.alerts, 'you.notifications', null),
            (SakinaIcons.shield, 'you.privacy', null),
            (SakinaIcons.data, 'you.data', null),
            (SakinaIcons.devices, 'you.devices', '3'),
            (SakinaIcons.look, 'you.appearance', null),
            (
              SakinaIcons.language,
              'you.language',
              l10n.t('arrival.language.tg')
            ),
          ])
            SakinaRow(
              icon: icon,
              title: l10n.t(key),
              value: value,
              goesOn: true,
              onTap: _nothing,
            ),
          SakinaRow(
            icon: SakinaIcons.storage,
            title: l10n.t('you.storage'),
            sub: l10n.t('you.data.no_limit'),
            subLines: 2,
            enabled: false,
          ),
          SakinaRow(
            icon: SakinaIcons.leave,
            title: l10n.t('you.sign_out'),
            danger: true,
            onTap: _nothing,
          ),
        ],
      ),
    ];
  }

  List<Widget> _buttons(BuildContext context) {
    final l10n = L10n.of(context);
    Widget three({VoidCallback? onPressed, bool busy = false}) => _pad(Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            SakinaButton(
              label: l10n.t('arrival.address.submit'),
              kind: SakinaButtonKind.filled,
              onPressed: onPressed,
              busy: busy,
            ),
            SakinaButton(
              label: l10n.t('arrival.code.again'),
              onPressed: onPressed,
              busy: busy,
            ),
            SakinaButton(
              label: l10n.t('you.sign_out'),
              kind: SakinaButtonKind.danger,
              onPressed: onPressed,
              busy: busy,
            ),
          ],
        ));
    return [
      three(onPressed: _nothing),
      three(onPressed: _nothing, busy: true),
      three(),
      _pad(SakinaButton(
        label: l10n.t('arrival.notifications.allow'),
        kind: SakinaButtonKind.filled,
        onPressed: _nothing,
      )),
      _pad(Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          SakinaButton(
            label: l10n.t('kit.retry'),
            icon: SakinaIcons.download,
            wide: false,
            onPressed: _nothing,
          ),
          SakinaIconButton(
            icon: SakinaIcons.search,
            label: l10n.t('kit.search'),
            onPressed: _nothing,
          ),
          SakinaIconButton(
            icon: isApple(context) ? SakinaIcons.moreApple : SakinaIcons.more,
            label: l10n.t('kit.close'),
            onPressed: null,
          ),
          SakinaFab(
            icon: SakinaIcons.newChat,
            label: l10n.t('conversations.new_chat'),
            onPressed: _nothing,
          ),
        ],
      )),
      _pad(const Wrap(
        spacing: 8,
        children: [
          UnreadBadge(count: 2),
          UnreadBadge(count: 14),
          UnreadBadge(count: 1000),
          UnreadBadge(count: 1, quiet: true),
          UnreadBadge(count: 14, quiet: true),
        ],
      )),
    ];
  }

  late final _typed = {
    for (final text in ['', 'nekruz_r', 'x@', 'Зарина', 'Дар Маскав, то баҳор'])
      text: TextEditingController(text: text),
  };

  List<Widget> _fields(BuildContext context) {
    final l10n = L10n.of(context);
    return [
      _pad(SakinaField(
        controller: _typed[''],
        label: l10n.t('arrival.name.label'),
        hint: l10n.t('arrival.address.placeholder'),
        foot: l10n.t('arrival.name.hint'),
      )),
      _pad(SakinaField(
        controller: _typed['nekruz_r'],
        label: l10n.t('you.username'),
        prefix: '@',
        maxLength: 32,
      )),
      _pad(SakinaField(
        controller: _typed['x@'],
        label: l10n.t('arrival.address.label'),
        error: l10n.t('arrival.address.error.format'),
      )),
      _pad(SakinaField(
        controller: _typed['Дар Маскав, то баҳор'],
        label: l10n.t('you.edit.about'),
        lines: 3,
        enabled: false,
      )),
      _pad(SakinaSearchField(
        controller: _typed['Зарина']!,
        hint: l10n.t('kit.search'),
      )),
      _pad(SakinaSearchField(
        controller: _typed['']!,
        hint: l10n.t('kit.search'),
      )),
    ];
  }

  Widget _message(
    BuildContext context,
    String text, {
    bool mine = false,
    BubbleChain chain = BubbleChain.only,
    TickState? tick,
    bool edited = false,
    String time = '13:05',
    SakinaQuote? quote,
    String? author,
  }) {
    final ink = BubbleInk.of(context, mine: mine);
    return Padding(
      padding: EdgeInsets.only(top: bubbleGap(chain)),
      child: SakinaBubble(
        mine: mine,
        chain: chain,
        onLongPress: _nothing,
        child: SakinaBubbleBody(
          author: author,
          authorColor: authorColor(context, 'zarina'),
          quote: quote,
          child: SakinaWords(
            text: TextSpan(
              text: text,
              style: SakinaType.body.copyWith(color: ink.ink),
            ),
            stamp: SakinaStamp(
              time: time,
              tick: tick,
              edited: edited,
              mine: mine,
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _bubbles(BuildContext context) => [
        _message(context, 'Рӯзи шанбе ҳама дар хонаи бобо ҷамъ мешавем',
            chain: BubbleChain.first, time: '08:12', author: 'Зарина Раҳимова'),
        _message(context, 'Соати 7, бо вақти мо',
            chain: BubbleChain.middle, time: '08:12'),
        _message(context, 'Дер накунед',
            chain: BubbleChain.last, time: '08:13'),
        _message(
          context,
          'Мо видео занг мезанем',
          time: '08:30',
          edited: true,
          quote: SakinaQuote(
            author: 'Зарина',
            text: 'Соати 7, бо вақти мо',
            authorColor: authorColor(context, 'zarina'),
            onTap: _nothing,
          ),
        ),
        _message(context, 'Пулро бегоҳ мефиристам',
            mine: true, chain: BubbleChain.first, tick: TickState.waiting),
        _message(context, 'Фардо занг мезанам',
            mine: true, chain: BubbleChain.middle, tick: TickState.sent),
        _message(
          context,
          'То 5 аз кор мебароям, мерасам',
          mine: true,
          chain: BubbleChain.last,
          tick: TickState.read,
        ),
        _message(
          context,
          'Ба бобо гӯед, ки ман хубам',
          mine: true,
          time: '13:12',
          tick: TickState.failed,
          quote: const SakinaQuote(
            author: 'Оча',
            text: 'Ҳа',
            icon: SakinaIcons.photo,
            mine: true,
          ),
        ),
        _message(context, 'Ҳа', chain: BubbleChain.first, time: '13:13'),
        _message(
          context,
          'Хайр писарам. Бобот пурсид, кай меоӣ. Ман гуфтам, ки то баҳор кор '
          'дорӣ, баъд меоӣ.',
          chain: BubbleChain.last,
          time: '13:14',
        ),
      ];

  List<Widget> _stamps(BuildContext context) => [
        for (final mine in [false, true])
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SakinaBubble(
              mine: mine,
              picture: true,
              onTap: _nothing,
              label: L10n.of(context).t('kit.photo'),
              child: Stack(
                children: [
                  SizedBox(
                    height: 146,
                    width: double.infinity,
                    child: photo == null
                        ? null
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.file(photo!, fit: BoxFit.cover),
                          ),
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: SakinaStamp(
                      time: '12:40',
                      tick: mine ? TickState.read : null,
                      mine: mine,
                      overPicture: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        for (final tick in TickState.values)
          Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              spacing: 8,
              children: [
                SakinaTick(state: tick),
                SakinaStamp(time: '12:40', tick: tick, edited: true),
              ],
            ),
          ),
      ];

  List<Widget> _notices(BuildContext context) {
    final l10n = L10n.of(context);
    return [
      SakinaBanner(
        text: l10n.t('kit.offline_since', {'time': '12:58'}),
        icon: SakinaIcons.offline,
      ),
      SakinaBanner(text: l10n.t('app.line_no_server')),
      SakinaBanner(
        text: l10n.t('app.line_no_internet'),
        icon: SakinaIcons.offline,
        action: l10n.t('kit.retry'),
        onAction: _nothing,
      ),
      _pad(const SizedBox(height: 12)),
      _pad(SakinaButton(
        label: l10n.t('conversations.chat_deleted'),
        onPressed: () => showSakinaSnack(
          context,
          l10n.t('conversations.chat_deleted'),
          action: l10n.t('kit.undo'),
          onAction: _nothing,
        ),
      )),
    ];
  }

  List<Widget> _waiting(BuildContext context) => const [
        ChatListSkeleton(rows: 3),
        PersonListSkeleton(rows: 2),
        MessageListSkeleton(rows: 3),
        SizedBox(height: 24),
        Center(child: TurningMark()),
      ];

  List<Widget> _qr(BuildContext context) => [
        Center(
          child: SakinaQr(
            text: 'sakina:u:nekruz_r',
            label: L10n.of(context).t('you.qr'),
          ),
        ),
        const SizedBox(height: 24),
        const Center(
          child: SakinaQr(
            text: 'https://example.com/i/k7Qw2Zp9Rt4Xb1Lm6Hs3Vd',
            label: 'QR',
            size: 200,
          ),
        ),
      ];

  Widget empty(BuildContext context) {
    final l10n = L10n.of(context);
    return SakinaPage(
      title: SakinaTitle(l10n.t('kit.tab.chats')),
      large: true,
      slivers: [
        SliverToBoxAdapter(
          child: EmptyState(
            title: l10n.t('conversations.list_empty_title'),
            body: l10n.t('conversations.list_empty_body'),
            action: SakinaButton(
              label: l10n.t('conversations.find_person'),
              kind: SakinaButtonKind.filled,
              wide: false,
              onPressed: _nothing,
            ),
          ),
        ),
      ],
    );
  }

  /// A list with a large title, two buttons over it and one floating.
  Widget list(BuildContext context,
      {Widget? above, ScrollController? controller}) {
    final l10n = L10n.of(context);
    return SakinaPage(
      title: SakinaTitle(l10n.t('kit.tab.chats')),
      large: true,
      controller: controller,
      actions: [
        SakinaIconButton(
          icon: SakinaIcons.search,
          label: l10n.t('kit.search'),
          onPressed: _nothing,
        ),
        SakinaIconButton(
          icon: SakinaIcons.newChat,
          label: l10n.t('conversations.new_chat'),
          onPressed: _nothing,
        ),
      ],
      floating: SakinaFab(
        icon: SakinaIcons.newChat,
        label: l10n.t('conversations.new_chat'),
        onPressed: _nothing,
      ),
      banner: above,
      slivers: [
        SliverList.list(
          children: [
            for (var i = 0; i < 4; i++) ..._rows(context),
          ],
        ),
      ],
    );
  }

  /// A chat: who it is with in the header, and something at its foot.
  Widget chat(BuildContext context) {
    final l10n = L10n.of(context);
    return SakinaPage.fixed(
      title: SakinaTitle(
        'Ҷамшед Қодиров, бригадир дар Екатеринбург',
        sub: 'Ҷамшед\u00a0${l10n.t('typing')}',
        face: _face('jamshed', 'Ҷамшед Қодиров', size: 36),
        onTap: _nothing,
      ),
      ground: SakinaGround.chat,
      leading: SakinaIconButton(
        icon: isApple(context) ? SakinaIcons.backApple : SakinaIcons.back,
        label: l10n.t('kit.back'),
        onPressed: _nothing,
      ),
      actions: [
        SakinaIconButton(
          icon: SakinaIcons.search,
          label: l10n.t('kit.search'),
          onPressed: _nothing,
        ),
        SakinaIconButton(
          icon: isApple(context) ? SakinaIcons.moreApple : SakinaIcons.more,
          label: l10n.t('people.more'),
          onPressed: _nothing,
        ),
      ],
      body: Builder(
        builder: (context) => ListView(
          reverse: true,
          padding: MediaQuery.paddingOf(context) + const EdgeInsets.all(8),
          children: _bubbles(context).reversed.toList(),
        ),
      ),
      foot: SakinaFoot(
        children: [
          SakinaButton(
            label: l10n.t('conversations.unblock'),
            onPressed: _nothing,
          ),
        ],
      ),
    );
  }

  /// A list with a field to look in it under its header, and a line that says
  /// what is wrong.
  Widget search(BuildContext context) {
    final l10n = L10n.of(context);
    return SakinaPage(
      title: SakinaTitle(l10n.t('conversations.new_chat')),
      leading: SakinaIconButton(
        icon: isApple(context) ? SakinaIcons.backApple : SakinaIcons.back,
        label: l10n.t('kit.back'),
        onPressed: _nothing,
      ),
      banner: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              SakinaPageSides.of(context),
              2,
              SakinaPageSides.of(context),
              6,
            ),
            child: SakinaSearchField(
              controller: _typed['Зарина']!,
              hint: l10n.t('kit.search'),
            ),
          ),
          SakinaBanner(
            text: l10n.t('app.line_no_internet'),
            icon: SakinaIcons.offline,
          ),
        ],
      ),
      slivers: [
        SliverList.list(
          children: [for (var i = 0; i < 3; i++) ..._rows(context)],
        ),
      ],
    );
  }

  /// A page with a title in the middle, a field and its button.
  Widget form(BuildContext context) {
    final l10n = L10n.of(context);
    return SakinaPage(
      title: SakinaTitle(l10n.t('you.username')),
      ground: SakinaGround.plain,
      leading: SakinaIconButton(
        icon: isApple(context) ? SakinaIcons.backApple : SakinaIcons.back,
        label: l10n.t('kit.back'),
        onPressed: _nothing,
      ),
      slivers: [
        SliverList.list(
          children: [
            const SizedBox(height: 8),
            _pad(SakinaField(
              controller: _typed['nekruz_r'],
              label: l10n.t('you.username'),
              prefix: '@',
            )),
          ],
        ),
      ],
      foot: SakinaButton(
        label: l10n.t('arrival.name.submit'),
        kind: SakinaButtonKind.filled,
        onPressed: _nothing,
      ),
    );
  }
}
