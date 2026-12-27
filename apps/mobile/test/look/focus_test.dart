import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/theme.dart';

import 'support.dart';

/// A stroke of 2 in [color] around the middle of [control].
PaintPattern _ringAround(Rect control, Color color) => paints
  ..something((method, arguments) {
    if (method != #drawRRect) return false;
    final rrect = arguments[0] as RRect;
    final paint = arguments[1] as Paint;
    return paint.style == PaintingStyle.stroke &&
        paint.strokeWidth == 2 &&
        paint.color.toARGB32() == color.toARGB32() &&
        (rrect.outerRect.center - control.center).distance < 2 &&
        (rrect.outerRect.height - control.height).abs() <= 8;
  });

void main() {
  setUpAll(loadFonts);

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final (brightness, palette) in [
      (Brightness.dark, SakinaPalette.night),
      (Brightness.light, SakinaPalette.day),
    ]) {
      testWidgets('a keyboard is ringed: ${platform.name}, ${brightness.name}',
          (tester) async {
        screen(tester, const Size(375, 812));
        final button = FocusNode();
        final row = FocusNode();
        final toggle = FocusNode();
        final icon = FocusNode();
        final field = FocusNode();
        for (final node in [button, row, toggle, icon, field]) {
          addTearDown(node.dispose);
        }
        await tester.pumpWidget(app(
          Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  FilledButton(
                    focusNode: button,
                    onPressed: () {},
                    child: const Text('Идома'),
                  ),
                  ListTile(
                    focusNode: row,
                    title: const Text('Забон'),
                    onTap: () {},
                  ),
                  Switch(focusNode: toggle, value: false, onChanged: (_) {}),
                  IconButton(
                    focusNode: icon,
                    onPressed: () {},
                    icon: const Icon(Icons.add),
                  ),
                  TextField(
                    focusNode: field,
                    decoration: const InputDecoration(labelText: 'Рақам'),
                  ),
                ],
              ),
            ),
          ),
          platform: platform,
          brightness: brightness,
        ));
        final ring = find.byType(SakinaFocusRing);

        // Nothing is drawn for a finger.
        button.requestFocus();
        await tester.pumpAndSettle();
        Rect of(FocusNode node) => node.rect;
        expect(ring, isNot(_ringAround(of(button), palette.accent)));

        // A key is enough to say the app is driven by keys.
        await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
        expect(ring, _ringAround(of(button), palette.accent));

        for (final node in [row, toggle, icon]) {
          node.requestFocus();
          await tester.pumpAndSettle();
          expect(ring, _ringAround(of(node), palette.accent));
        }

        // A field has its own edge of 2, the whole way round: nothing is cut
        // out of it for the label, which stands inside.
        field.requestFocus();
        await tester.pumpAndSettle();
        expect(
          find.byType(InputDecorator),
          paints
            ..something((method, arguments) {
              if (method != #drawRRect) return false;
              final paint = arguments.last as Paint;
              return paint.style == PaintingStyle.stroke &&
                  paint.strokeWidth == 2 &&
                  paint.color.toARGB32() == palette.accent.toARGB32();
            }),
        );
      });
    }
  }

  testWidgets('the ring follows a list that moves', (tester) async {
    screen(tester, const Size(375, 640));
    final row = FocusNode();
    addTearDown(row.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(app(
      Scaffold(
        body: ListView(
          controller: scroll,
          children: [
            const SizedBox(height: 300),
            ListTile(focusNode: row, title: const Text('Забон'), onTap: () {}),
            const SizedBox(height: 900),
          ],
        ),
      ),
    ));
    await tester.sendKeyEvent(LogicalKeyboardKey.shiftLeft);
    row.requestFocus();
    await tester.pumpAndSettle();
    final before = row.rect;
    scroll.jumpTo(100);
    await tester.pumpAndSettle();
    expect(row.rect.top, before.top - 100);
    expect(
      find.byType(SakinaFocusRing),
      _ringAround(row.rect, SakinaPalette.night.accent),
    );
  });
}
