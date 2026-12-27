import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/theme.dart';

import 'support.dart';

/// Every widget the theme sets, on one page, with Tajik words.
class _Page extends StatelessWidget {
  const _Page();

  static const _long = 'Сохтани шабакаи нав барои оилаи калон';

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Сӯҳбатҳо'),
          actions: [
            IconButton(
              tooltip: 'Ҷустуҷӯ',
              onPressed: () {},
              icon: const Icon(Icons.search),
            ),
            PopupMenuButton<int>(
              itemBuilder: (context) => const [
                PopupMenuItem(value: 1, child: Text('Нусха бардоштан')),
                PopupMenuItem(value: 2, child: Text('Нест кардани паём')),
              ],
            ),
          ],
          bottom: const TabBar(
            tabs: [Tab(text: 'Ҳама'), Tab(text: 'Хонданашуда')],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: 'Сӯҳбати нав',
          onPressed: () {},
          child: const Icon(Icons.edit),
        ),
        bottomNavigationBar: NavigationBar(
          destinations: const [
            NavigationDestination(
              icon: Badge(label: Text('12'), child: Icon(Icons.chat)),
              label: 'Сӯҳбатҳо',
            ),
            NavigationDestination(icon: Icon(Icons.person), label: 'Профил'),
          ],
        ),
        body: Scrollbar(
          child: SingleChildScrollView(
            primary: true,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                FilledButton(onPressed: () {}, child: const Text(_long)),
                ElevatedButton(onPressed: () {}, child: const Text(_long)),
                OutlinedButton(onPressed: () {}, child: const Text(_long)),
                TextButton(onPressed: () {}, child: const Text(_long)),
                const FilledButton(onPressed: null, child: Text('Фиристодан')),
                IconButton(
                  tooltip: 'Илова',
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                ),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Шаб')),
                    ButtonSegment(value: 1, label: Text('Рӯз')),
                  ],
                  selected: const {0},
                  onSelectionChanged: (_) {},
                ),
                Switch(value: true, onChanged: (_) {}),
                Checkbox(value: true, onChanged: (_) {}),
                RadioGroup<int>(
                  groupValue: 1,
                  onChanged: (_) {},
                  child: const Radio<int>(value: 1),
                ),
                Slider(value: .5, onChanged: (_) {}),
                const LinearProgressIndicator(value: .5),
                const CircularProgressIndicator(value: .5),
                const Tooltip(message: 'Маълумот', child: Text('Маълумот')),
                ChoiceChip(
                  label: const Text('Хомӯш'),
                  selected: true,
                  onSelected: (_) {},
                ),
                InputChip(label: const Text(_long), onDeleted: () {}),
                const Divider(),
                const Card(
                  child: ListTile(
                    leading: CircleAvatar(child: Text('НО')),
                    title: Text(_long),
                    subtitle: Text('Ӯ ҳозир дар ҳамин ҷо нест'),
                    trailing: Text('10:30'),
                  ),
                ),
                ListTile(title: const Text('Забон'), onTap: () {}),
                SwitchListTile(
                  title: const Text('Ҳаракати камтар'),
                  value: false,
                  onChanged: (_) {},
                ),
                const TextField(
                  decoration: InputDecoration(
                    labelText: 'Рақами телефон',
                    errorText: 'Рақам нодуруст аст, аз нав нависед',
                  ),
                ),
                const TextField(
                  decoration: InputDecoration(hintText: 'Паём'),
                ),
                MenuAnchor(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: () {},
                      child: const Text('Ҷавоб додан'),
                    ),
                  ],
                  builder: (context, menu, _) => TextButton(
                    onPressed: menu.open,
                    child: const Text('Меню'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The controls that a finger has to hit.
const _controls = [
  FilledButton,
  ElevatedButton,
  OutlinedButton,
  TextButton,
  IconButton,
  SegmentedButton<int>,
  Switch,
  Checkbox,
  Radio<int>,
  Slider,
  ChoiceChip,
  InputChip,
  ListTile,
  SwitchListTile,
  TextField,
  FloatingActionButton,
  MenuItemButton,
];

void _expectTall(WidgetTester tester, Finder finder, String what) {
  for (var i = 0; i < finder.evaluate().length; i++) {
    expect(
      tester.getSize(finder.at(i)).height,
      greaterThanOrEqualTo(48),
      reason: '$what $i',
    );
  }
}

void main() {
  setUpAll(loadFonts);

  testWidgets('words of two lines stand in the middle of a button', (tester) async {
    screen(tester, const Size(320, 640));
    const words = Text('Ба ҳар ҳол аз ҳисоб баромадан ва паёмҳоро гум кардан');
    for (final button in [
      FilledButton(onPressed: () {}, child: words),
      OutlinedButton(onPressed: () {}, child: words),
      ElevatedButton(onPressed: () {}, child: words),
      TextButton(onPressed: () {}, child: words),
    ]) {
      await tester.pumpWidget(app(Scaffold(body: Center(child: button))));
      final paragraph = find.descendant(
          of: find.byWidget(button), matching: find.byType(RichText));
      expect(tester.getSize(paragraph).height, greaterThan(30));
      expect(tester.widget<RichText>(paragraph).textAlign, TextAlign.center,
          reason: '${button.runtimeType}');
    }
  });

  testWidgets('a button that cannot be used is on the quieter fill', (tester) async {
    screen(tester, const Size(320, 640));
    for (final brightness in Brightness.values) {
      final palette =
          brightness == Brightness.dark ? SakinaPalette.night : SakinaPalette.day;
      for (final button in const [
        FilledButton(onPressed: null, child: Text('Идома')),
        OutlinedButton(onPressed: null, child: Text('Идома')),
      ]) {
        await tester.pumpWidget(app(Scaffold(body: Center(child: button)),
            brightness: brightness));
        await tester.pumpAndSettle();
        final fill = tester.widget<Material>(find
            .descendant(of: find.byWidget(button), matching: find.byType(Material))
            .first);
        expect(fill.color, palette.raised);
      }
    }
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final brightness in Brightness.values) {
      testWidgets(
          '320 wide, Tajik, text 1.5, ${platform.name}, ${brightness.name}',
          (tester) async {
        const size = Size(320, 640);
        screen(tester, size);
        await tester.pumpWidget(app(
          const _Page(),
          platform: platform,
          brightness: brightness,
          textSize: 1.5,
          size: size,
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final type in _controls) {
          if (type == MenuItemButton) continue;
          var finder = find.byType(type, skipOffstage: false);
          expect(finder, findsWidgets, reason: '$type is on the page');
          // The switch inside a SwitchListTile is hit by hitting its row.
          if (type == Switch) finder = finder.first;
          _expectTall(tester, finder, '$type');
        }
        // A tab is hit anywhere from its words down to its underline.
        _expectTall(
          tester,
          find.ancestor(of: find.byType(Tab), matching: find.byType(InkWell)),
          'tab',
        );
        _expectTall(
          tester,
          find.byType(NavigationDestination),
          'NavigationDestination',
        );
        _expectTall(tester, find.byType(PopupMenuButton<int>), 'menu button');

        final page = tester.element(find.byType(_Page));

        // A menu of a header, its rows and its width.
        await tester.tap(find.byType(PopupMenuButton<int>));
        await tester.pumpAndSettle();
        _expectTall(tester, find.byType(PopupMenuItem<int>), 'menu row');
        expect(tester.takeException(), isNull);
        await tester.tapAt(const Offset(4, 600));
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text('Меню'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Меню'));
        await tester.pumpAndSettle();
        _expectTall(tester, find.byType(MenuItemButton), 'anchored menu row');
        expect(tester.takeException(), isNull);
        await tester.tapAt(const Offset(4, 100));
        await tester.pumpAndSettle();

        unawaited(showDialog<void>(
          context: page,
          builder: (context) => AlertDialog(
            title: const Text('Аз гурӯҳ баромадан'),
            content: const Text(
              'Шумо паёмҳои нави ин гурӯҳро дигар намегиред.',
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {},
                  child: const Text('Баромадан'),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Бекор кардан'),
                ),
              ),
            ],
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getSize(find.byType(Dialog).first).width,
          lessThanOrEqualTo(320),
        );
        await tester.tap(find.text('Бекор кардан'));
        await tester.pumpAndSettle();

        unawaited(showModalBottomSheet<void>(
          context: page,
          builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(title: const Text('Тоҷикӣ'), onTap: () {}),
              ListTile(title: const Text('Русский'), onTap: () {}),
            ],
          ),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        Navigator.pop(page);
        await tester.pumpAndSettle();

        ScaffoldMessenger.of(tester.element(find.byType(Scrollbar).first))
            .showSnackBar(SnackBar(
          content: const Text('Паём нест карда шуд'),
          action: SnackBarAction(label: 'Баргардонед', onPressed: () {}),
        ));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        _expectTall(tester, find.byType(SnackBar), 'snack bar');
      });
    }
  }
}
