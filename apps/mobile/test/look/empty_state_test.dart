import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/empty_state.dart';

import 'support.dart';

const _title = 'Ҳоло сӯҳбат нест';
const _body =
    'Ба касе нависед, ё гурӯҳе барои оилаатон созед. Паёмҳо дар ҳамин '
    'ҷо пайдо мешаванд.';

void main() {
  setUpAll(loadFonts);

  testWidgets('a title and words stand at the top, and no picture',
      (tester) async {
    screen(tester, const Size(375, 812));
    await tester.pumpWidget(app(
      const Scaffold(body: EmptyState(title: _title, body: _body)),
    ));
    const night = SakinaPalette.night;
    final title = tester.widget<Text>(find.text(_title)).style!;
    expect(title.fontSize, SakinaType.title.fontSize);
    final words = tester.widget<Text>(find.text(_body)).style!;
    expect(words.fontSize, SakinaType.body.fontSize);
    expect(words.color, night.ink2);
    expect(tester.getSize(find.text(_body)).width, lessThanOrEqualTo(300));
    expect(tester.getTopLeft(find.text(_title)), const Offset(16, 40));
    expect(find.byType(Icon), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('its button stands 24 under the words', (tester) async {
    await tester.pumpWidget(app(
      Scaffold(
        body: EmptyState(
          title: _title,
          body: _body,
          action: FilledButton(onPressed: () {}, child: const Text('Ҷустуҷӯ')),
        ),
      ),
    ));
    final words = tester.getRect(find.text(_body));
    final button = tester.getRect(find.byType(FilledButton));
    expect(button.top - words.bottom, 24);
    expect(button.left, words.left);
  });

  testWidgets('a low screen with large text scrolls instead of spilling',
      (tester) async {
    const size = Size(320, 300);
    screen(tester, size);
    await tester.pumpWidget(app(
      Scaffold(
        body: EmptyState(
          icon: Icons.chat_bubble_outline,
          title: _title,
          body: _body,
          action: FilledButton(
            onPressed: () {},
            child: const Text('Сӯҳбати нав'),
          ),
        ),
      ),
      size: size,
      textSize: 1.5,
    ));
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.byType(FilledButton), 100);
    expect(tester.getRect(find.byType(FilledButton)).bottom,
        lessThanOrEqualTo(300));
  });

  testWidgets('it stands in a list that fills what is left', (tester) async {
    await tester.pumpWidget(app(
      const Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(title: _title, body: _body),
            ),
          ],
        ),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(tester.getTopLeft(find.text(_title)).dy, 40);
  });
}
