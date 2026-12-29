import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/field.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/row.dart';

import 'support.dart';

// The rest of the shared parts: their sizes, what they do for a finger, for a
// keyboard and for a screen reader.

void _nothing() {}

Widget _on(Widget child,
        {TargetPlatform platform = android, double text = 1}) =>
    app(
      Scaffold(
        body: Align(alignment: Alignment.topCenter, child: child),
      ),
      platform: platform,
      text: text,
    );

SakinaWords _words(String text, {TickState? tick, bool mine = false}) =>
    SakinaWords(
      text: TextSpan(text: text),
      stamp: SakinaStamp(time: '13:05', tick: tick, mine: mine),
    );

void main() {
  setUpAll(loadFonts);

  testWidgets('a row that cannot be pressed just now says so', (tester) async {
    final hears = tester.ensureSemantics();
    phone(tester, 375);
    await tester.pumpWidget(_on(const Column(children: [
      SakinaRow(title: 'Пожаловаться', enabled: false),
      SakinaRow(title: 'Только слова'),
    ])));
    expect(
      tester.getSemantics(find.text('Пожаловаться')),
      isSemantics(
        label: 'Пожаловаться',
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
      ),
    );
    expect(tester.getSemantics(find.text('Только слова')), isNot(isSemantics(isButton: true)));
    hears.dispose();
  });

  group('a message', () {
    testWidgets('is as wide as its words and stands on the side of its writer',
        (tester) async {
      phone(tester, 375);
      await tester.pumpWidget(_on(Column(children: [
        SakinaBubble(mine: false, child: _words('Ҳа')),
        SakinaBubble(mine: true, child: _words('Ҳа', mine: true)),
      ])));
      final theirs = tester.getRect(find.byType(SakinaPress).first);
      final mine = tester.getRect(find.byType(SakinaPress).last);
      expect(theirs.left, 0);
      expect(mine.right, 375);
      expect(theirs.width, lessThan(110));
      expect(theirs.height, 36);
      expect(mine.size, theirs.size);
    });

    testWidgets(
        'is never wider than 82 in 100 of its column, 86 on a narrow '
        'phone', (tester) async {
      final long = _words('Хайр писарам. Бобот пурсид, кай меоӣ. ' * 6);
      for (final (width, most) in [
        // The column of a chat stands 8 from the sides; 4 at 343 and under.
        (412.0, (412 - 16) * .82),
        (375.0, (375 - 16) * .82),
        (360.0, (360 - 16) * .86),
        (320.0, (320 - 8) * .86),
        (834.0, (600 - 16) * .82),
      ]) {
        phone(tester, width);
        await tester.pumpWidget(_on(SakinaBubble(mine: true, child: long)));
        final bubble = tester.getRect(find.byType(SakinaPress));
        expect(bubble.width, lessThanOrEqualTo(most + .01), reason: '$width');
        expect(bubble.width, greaterThan(most - 1), reason: '$width');
      }
    });

    testWidgets('has its time beside the last word, or under it, never on it',
        (tester) async {
      phone(tester, 375);
      for (var length = 1; length < 40; length++) {
        await tester.pumpWidget(_on(SakinaBubble(
          mine: false,
          child: _words('ю' * (length % 12 + 1) + ' ю' * length),
        )));
        final words = renders<RenderParagraph>(tester)
            .firstWhere((w) => w.text.toPlainText().contains('ю'));
        final end = words.localToGlobal(words.getOffsetForCaret(
          TextPosition(offset: words.text.toPlainText().length),
          Rect.zero,
        ));
        final time = tester.getRect(find.byType(SakinaStamp));
        final beside = time.left >= end.dx + 8 - .01;
        final under = time.top >=
            end.dy +
                words.getFullHeightForCaret(
                  const TextPosition(offset: 0),
                );
        expect(beside || under, isTrue, reason: '$length');
        final bubble = tester.getRect(find.byType(SakinaPress));
        expect(bubble.right - time.right, closeTo(12, .01));
      }
    });

    testWidgets(
        'has a quotation up to its edges, with its words on one line '
        'with its own', (tester) async {
      phone(tester, 375);
      await tester.pumpWidget(_on(SakinaBubble(
        mine: false,
        child: SakinaBubbleBody(
          quote: const SakinaQuote(
            author: 'Нозанин Шарипова',
            text: 'Каме дер мекунем, маро интизор нашавед, хоҳиш мекунам',
          ),
          child: _words('Ҳа'),
        ),
      )));
      final bubble = tester.getRect(find.byType(SakinaPress).first);
      final quote = tester.getRect(find.byType(SakinaQuote));
      expect(quote.left - bubble.left, 4);
      expect(quote.top - bubble.top, 4);
      expect(bubble.right - quote.right, 4);
      // As wide as the name needs. The rest of the words only reminds.
      final name = tester.getRect(find.text('Нозанин Шарипова'));
      expect(name.left - bubble.left, 12);
      expect(quote.width, closeTo(name.width + 16, 1));
      // The time is still in the corner of the message.
      expect(
        bubble.right - tester.getRect(find.byType(SakinaStamp)).right,
        closeTo(12, .01),
      );
    });

    testWidgets('of a photo is 268 wide with an edge of 4', (tester) async {
      phone(tester, 375);
      await tester.pumpWidget(_on(const SakinaBubble(
        mine: true,
        picture: true,
        child: SizedBox(key: Key('photo'), height: 200),
      )));
      expect(
        tester.getSize(find.byType(SakinaPress)),
        const Size(268, 208),
      );
      expect(tester.getSize(find.byKey(const Key('photo'))).width, 260);
    });

    testWidgets('says how far it has got', (tester) async {
      final meaning = tester.ensureSemantics();
      await tester.pumpWidget(_on(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final state in TickState.values) SakinaTick(state: state),
        ],
      )));
      for (final word in ['Отправлено', 'Прочитано', 'Не отправлено']) {
        expect(find.bySemanticsLabel(word), findsOneWidget);
      }
      meaning.dispose();
    });
  });

  group('a button', () {
    testWidgets('is as high as it was drawn', (tester) async {
      phone(tester, 375);
      Future<double> height(TargetPlatform platform,
          {bool foot = false,
          SakinaButtonKind kind = SakinaButtonKind.filled}) async {
        final button =
            SakinaButton(label: 'Готово', kind: kind, onPressed: _nothing);
        await tester.pumpWidget(_on(
          foot ? SakinaFootScope(child: button) : button,
          platform: platform,
        ));
        await tester.pumpAndSettle();
        return tester.getSize(find.byType(SakinaButton)).height;
      }

      expect(await height(android), 48);
      expect(await height(android, foot: true), 56);
      expect(
        await height(android, foot: true, kind: SakinaButtonKind.plain),
        48,
      );
      expect(await height(iPhone), 50);
      expect(await height(iPhone, foot: true), 50);
    });

    testWidgets(
        'keeps its word and its place while it works, and does '
        'nothing then', (tester) async {
      phone(tester, 375);
      final meaning = tester.ensureSemantics();
      var pressed = 0;
      Widget button({required bool busy}) => _on(SakinaButton(
            label: 'Войти',
            busy: busy,
            onPressed: () => pressed += 1,
          ));
      await tester.pumpWidget(button(busy: false));
      final before = tester.getRect(find.byType(SakinaButton));
      await tester.tap(find.text('Войти'));
      expect(pressed, 1);
      await tester.pumpWidget(button(busy: true));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Войти'), findsOneWidget);
      expect(tester.getRect(find.byType(SakinaButton)), before);
      await tester.tap(find.text('Войти'), warnIfMissed: false);
      expect(pressed, 1);
      expect(
        tester.getSemantics(find.text('Войти')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      meaning.dispose();
    });

    testWidgets('is pressed with Enter and shows that it is there',
        (tester) async {
      for (final platform in [android, iPhone]) {
        var pressed = 0;
        await tester.pumpWidget(_on(
          SakinaButton(label: 'Готово', onPressed: () => pressed += 1),
          platform: platform,
        ));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(pressed, 1);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('a row', () {
    testWidgets('is as high as it was drawn', (tester) async {
      phone(tester, 375);
      Future<double> height(Widget row) async {
        await tester.pumpWidget(_on(row));
        return tester.getSize(find.byWidget(row)).height;
      }

      const face = SizedBox.square(dimension: 40);
      expect(await height(const SakinaRow(title: 'Аз')), 52);
      expect(await height(const SakinaRow(title: 'Аз', icon: SakinaIcons.data)),
          52);
      expect(await height(const SakinaRow(title: 'Аз', face: face)), 56);
      expect(
          await height(const SakinaRow(title: 'Аз', sub: 'Буки', face: face)),
          64);
      expect(
        await height(const SakinaRow(
          title: 'Аз',
          sub: 'Буки',
          value: '13:05',
          face: SizedBox.square(dimension: 52),
        )),
        72,
      );
    });

    testWidgets(
        'of a switch, of one of several and of any of several say '
        'what they are', (tester) async {
      phone(tester, 375);
      final meaning = tester.ensureSemantics();
      final heard = <String>[];
      await tester.pumpWidget(_on(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SakinaSwitchRow(
            title: 'Звук',
            value: true,
            onChanged: (on) => heard.add('switch $on'),
          ),
          SakinaRadioRow<int>(
            title: 'Тёмная',
            value: 1,
            group: 1,
            onChanged: (value) => heard.add('radio $value'),
          ),
          SakinaRadioRow<int>(
            title: 'Светлая',
            value: 2,
            group: 1,
            onChanged: (value) => heard.add('radio $value'),
          ),
          SakinaCheckRow(
            title: 'Мадина',
            value: false,
            onChanged: (on) => heard.add('check $on'),
          ),
        ],
      )));
      expect(
        tester.getSemantics(find.text('Звук')),
        isSemantics(hasToggledState: true, isToggled: true, hasTapAction: true),
      );
      expect(
        tester.getSemantics(find.text('Тёмная')),
        isSemantics(isInMutuallyExclusiveGroup: true, isChecked: true),
      );
      expect(
        tester.getSemantics(find.text('Мадина')),
        isSemantics(hasCheckedState: true, isChecked: false),
      );
      for (final title in ['Звук', 'Светлая', 'Мадина']) {
        await tester.tap(find.text(title));
      }
      await tester.pumpAndSettle();
      expect(heard, ['switch false', 'radio 2', 'check true']);
      meaning.dispose();
    });

    testWidgets('that goes away stands 8 from the one before it',
        (tester) async {
      phone(tester, 375);
      await tester.pumpWidget(_on(const SakinaGroup(children: [
        SakinaRow(title: 'Аз', onTap: _nothing),
        SakinaRow(title: 'Удалить', danger: true, onTap: _nothing),
      ])));
      final rows = find.byType(SakinaPress);
      expect(
        tester.getRect(rows.at(1)).top - tester.getRect(rows.at(0)).bottom,
        8,
      );
    });
  });

  group('a field', () {
    testWidgets('takes a tap anywhere in its box and says what is wrong',
        (tester) async {
      phone(tester, 375);
      final meaning = tester.ensureSemantics();
      final typed = TextEditingController();
      addTearDown(typed.dispose);
      String? wrong;
      Widget field() => _on(SakinaField(
            controller: typed,
            label: 'Имя пользователя',
            prefix: '@',
            foot: 'Латинские буквы',
            error: wrong,
          ));
      await tester.pumpWidget(field());
      final box = tester.getRect(
        find
            .ancestor(
              of: find.byType(TextField),
              matching: find.byType(GestureDetector),
            )
            .first,
      );
      expect(box.height, 52);
      await tester.tapAt(box.topLeft + const Offset(3, 3));
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(find.text('Латинские буквы'), findsOneWidget);

      wrong = 'Это имя занято';
      await tester.pumpWidget(field());
      expect(find.text('Латинские буквы'), findsNothing);
      expect(
        tester.getSemantics(find.text('Это имя занято')),
        isSemantics(isLiveRegion: true),
      );
      // The words are red, and nothing stands beside them.
      expect(find.byIcon(SakinaIcons.failed), findsNothing);
      meaning.dispose();
    });

    testWidgets('of a search has a cross from the first letter on',
        (tester) async {
      phone(tester, 375);
      for (final platform in [android, iPhone]) {
        final typed = TextEditingController();
        var cleared = 0;
        await tester.pumpWidget(_on(
          SakinaSearchField(
            controller: typed,
            hint: 'Поиск',
            onCleared: () => cleared += 1,
          ),
          platform: platform,
        ));
        final before = tester.getSize(find.byType(SakinaSearchField));
        expect(before.height, 48);
        expect(find.bySemanticsLabel('Очистить'), findsNothing);
        await tester.enterText(find.byType(TextField), 'З');
        await tester.pump();
        expect(tester.getSize(find.byType(SakinaSearchField)), before);
        await tester.tap(find.byWidgetPredicate(
          (w) => w is SakinaPress && w.label == 'Очистить',
        ));
        await tester.pump();
        expect(typed.text, isEmpty);
        expect(cleared, 1);
        // One goes on typing.
        expect(tester.testTextInput.hasAnyClients, isTrue);
        await tester.pumpWidget(const SizedBox());
        typed.dispose();
      }
    });
  });

  testWidgets('one line gives way before its last word', (tester) async {
    phone(tester, 375);
    Future<List<String>> shown(double width) async {
      await tester.pumpWidget(_on(SizedBox(
        width: width,
        child: const SakinaLine(
          'Муҳаммадраҷаб\u00a0печатает…',
          style: SakinaType.sub,
        ),
      )));
      return [
        for (final words in renders<RenderParagraph>(tester))
          if (words.size.width > 0 && words.didExceedMaxLines)
            'cut'
          else if (words.size.width > 0)
            'whole',
      ];
    }

    expect(await shown(300), ['whole', 'whole']);
    expect(await shown(130), ['cut', 'whole']);
    // Where not even the word has room its end is cut, and nothing runs out.
    expect((await shown(40)).last, 'cut');
    expect(tester.takeException(), isNull);
  });
}
