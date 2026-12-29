import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/dialog.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/menu.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sheet.dart';

import 'all_parts.dart';

/// What opens over a page: the page under it, and how it is opened there.
class Over {
  const Over(this.page, this.open);

  /// A name out of [AllParts.pages].
  final String page;
  final Future<void> Function(WidgetTester tester) open;
}

void _nothing() {}

L10n _words(WidgetTester tester, Finder at) => L10n.of(tester.element(at));

/// The things behind the three dots of a chat.
Future<void> _small(WidgetTester tester) async {
  final more = find.byType(SakinaIconButton).last;
  final l10n = _words(tester, more);
  unawaited(showSakinaMenu(
    tester.element(more),
    title: l10n.t('people.more'),
    small: true,
    items: [
      SakinaMenuItem(
        icon: SakinaIcons.search,
        label: l10n.t('conversations.search_here'),
        onTap: _nothing,
      ),
      SakinaMenuItem(
        icon: SakinaIcons.mute,
        label: l10n.t('conversations.mute'),
        onTap: _nothing,
      ),
      SakinaMenuItem(
        icon: SakinaIcons.delete,
        label: l10n.t('conversations.delete_chat'),
        onTap: _nothing,
        danger: true,
      ),
    ],
  ));
}

List<SakinaMenuItem> _things(L10n l10n) => [
      SakinaMenuItem(
        icon: SakinaIcons.reply,
        label: l10n.t('kit.reply'),
        onTap: _nothing,
      ),
      SakinaMenuItem(
        icon: SakinaIcons.copy,
        label: l10n.t('conversations.copy'),
        onTap: _nothing,
      ),
      SakinaMenuItem(
        icon: SakinaIcons.forward,
        label: l10n.t('conversations.forward'),
        onTap: _nothing,
      ),
      SakinaMenuItem(
        icon: SakinaIcons.delete,
        label: l10n.t('conversations.delete'),
        onTap: _nothing,
        danger: true,
      ),
    ];

/// What can be done with a message: on an iPhone it is lifted over the dark.
Future<void> _message(WidgetTester tester) async {
  final bubble = find.byWidgetPredicate((w) => w is SakinaBubble && w.mine);
  final pressed = tester.element(bubble.at(1));
  final l10n = _words(tester, bubble.at(1));
  unawaited(showSakinaMenu(
    pressed,
    title: l10n.t('kit.tick.sent'),
    head: const Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Text('То 5 аз кор мебароям, мерасам', maxLines: 2),
    ),
    items: _things(l10n),
    lifted: (_) => pressed.widget,
  ));
}

/// What can be done with a chat of the list.
Future<void> _row(WidgetTester tester) async {
  final row = find.byType(SakinaRow).at(1);
  final pressed = tester.element(row);
  final l10n = _words(tester, row);
  unawaited(showSakinaMenu(
    pressed,
    title: l10n.t('people.more'),
    items: _things(l10n),
    lifted: (_) => pressed.widget,
  ));
}

Future<void> _sheet(WidgetTester tester) async {
  final at = find.byType(SakinaRow).first;
  final l10n = _words(tester, at);
  unawaited(showSakinaSheet<void>(
    tester.element(at),
    title: l10n.t('you.theme'),
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final day in [false, true])
          SakinaRadioRow<bool>(
            title: l10n.t(day ? 'you.theme.day' : 'you.theme.night'),
            value: day,
            group: false,
            onChanged: (_) {},
          ),
        SakinaSwitchRow(
          title: l10n.t('you.notify.show'),
          value: true,
          onChanged: (_) {},
        ),
      ],
    ),
    actions: [
      SakinaButton(
        label: l10n.t('kit.close'),
        kind: SakinaButtonKind.filled,
        onPressed: _nothing,
      ),
    ],
  ));
}

Future<void> _dialog(WidgetTester tester) async {
  final at = find.byType(SakinaRow).first;
  final l10n = _words(tester, at);
  unawaited(showSakinaDialog<void>(
    tester.element(at),
    builder: (context) => SakinaDialog(
      title: l10n.t('conversations.delete_chat_q'),
      content: Text(
        l10n.t('conversations.delete_chat_body', {'name': 'Оча'}),
      ),
      actions: [
        SakinaButton(
          label: l10n.t('conversations.delete_chat'),
          kind: SakinaButtonKind.danger,
          onPressed: _nothing,
        ),
        SakinaButton(label: l10n.t('kit.cancel'), onPressed: _nothing),
      ],
    ),
  ));
}

const overs = <String, Over>{
  'menu-small': Over('chat', _small),
  'menu-message': Over('chat', _message),
  'menu-row': Over('list', _row),
  'sheet': Over('list', _sheet),
  'dialog': Over('list', _dialog),
};
