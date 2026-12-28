import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/photo_store.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/face.dart';

import '../fakes.dart' show silentApi;
import 'support.dart';

// Everybody has one colour. It is chosen by the id and by nothing else, it is
// the same in the face and in the name over a message, and both can be read.

void main() {
  setUpAll(loadFonts);

  final ids = [for (var i = 0; i < 400; i++) 'person-$i'];

  Future<BuildContext> here(WidgetTester tester, {required bool day}) async {
    late BuildContext here;
    await tester.pumpWidget(app(
      Builder(builder: (context) {
        here = context;
        return const SizedBox();
      }),
      day: day,
    ));
    await tester.pumpAndSettle();
    return here;
  }

  testWidgets('one person has one colour, by day and by night', (tester) async {
    final grounds = <bool, List<Color>>{};
    for (final day in [false, true]) {
      final context = await here(tester, day: day);
      final palette = day ? SakinaPalette.day : SakinaPalette.night;
      grounds[day] = [for (final id in ids) faceColor(context, id)];
      for (final id in ids) {
        final glaze = palette.glazes
            .singleWhere((glaze) => glaze.ground == faceColor(context, id));
        // The name is that colour, made as light or as dark as words must be.
        expect(authorColor(context, id), glaze.words(palette));
        final face = HSLColor.fromColor(glaze.ground);
        final name = HSLColor.fromColor(authorColor(context, id));
        expect(name.hue, closeTo(face.hue, 1.5));
      }
    }
    // The place in the row of colours does not depend on the theme.
    int at(bool day, Color ground) =>
        (day ? SakinaPalette.day : SakinaPalette.night)
            .glazes
            .indexWhere((glaze) => glaze.ground == ground);
    expect(
      [for (final ground in grounds[true]!) at(true, ground)],
      [for (final ground in grounds[false]!) at(false, ground)],
    );
    // All of them are used, and none is everybody's.
    for (final glaze in SakinaPalette.night.glazes) {
      final share = grounds[false]!.where((g) => g == glaze.ground).length;
      expect(share, inInclusiveRange(30, 110));
    }
  });

  testWidgets('it does not change with the next version of the app',
      (tester) async {
    final context = await here(tester, day: false);
    final glazes = SakinaPalette.of(context).glazes;
    int at(String id) =>
        glazes.indexWhere((glaze) => glaze.ground == faceColor(context, id));
    // Everybody would be another colour if one of these changed.
    expect([
      for (final id in ['u1', 'u2', 'me', 'c1', 'person-7']) at(id)
    ], _places);
  });

  for (final day in [false, true]) {
    testWidgets('a letter and a name reach 4.5 to 1, ${day ? 'day' : 'night'}',
        (tester) async {
      final palette = day ? SakinaPalette.day : SakinaPalette.night;
      for (final glaze in palette.glazes) {
        expect(contrastOf(glaze.ink, glaze.ground), greaterThanOrEqualTo(4.5),
            reason: 'the letter on ${glaze.name}');
        for (final ground in [palette.theirs, palette.theirsIn]) {
          expect(
            contrastOf(glaze.words(palette), ground),
            greaterThanOrEqualTo(4.5),
            reason: 'a name in ${glaze.name}',
          );
        }
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the face and the quotation draw what the two functions say',
      (tester) async {
    final photos = PhotoStore(silentApi());
    phone(tester, 375);
    await tester.pumpWidget(app(Builder(
      builder: (context) => Column(
        children: [
          SakinaFace(photos: photos, id: 'u1', name: 'Нозанин'),
          SakinaFace(photos: photos, id: 'c1', name: 'Оила', room: true),
          SakinaBubble(
            mine: false,
            child: SakinaBubbleBody(
              author: 'Нозанин Шарипова',
              authorColor: authorColor(context, 'u1'),
              child: const Text('Ҳа'),
            ),
          ),
        ],
      ),
    )));
    final context = tester.element(find.byType(Column).first);
    final name = renders<RenderParagraph>(tester).singleWhere(
      (words) => words.text.toPlainText() == 'Нозанин Шарипова',
    );
    expect((name.text as TextSpan).style!.color, authorColor(context, 'u1'));
    final view = tester.binding.renderViews.first;
    final across = view.flutterView.physicalSize.width.round();
    final bytes = (await tester.runAsync(() async {
      final image = await (view.debugLayer! as OffsetLayer)
          .toImage(Offset.zero & view.flutterView.physicalSize);
      final bytes = await image.toByteData();
      image.dispose();
      return bytes;
    }))!;
    for (final (index, id) in ['u1', 'c1'].indexed) {
      // Beside the letter.
      final at = tester.getRect(find.byType(SakinaFace).at(index)).centerLeft +
          const Offset(8, 0);
      final seen =
          bytes.getUint32((at.dy.round() * across + at.dx.round()) * 4) >> 8;
      expect(seen, faceColor(context, id).toARGB32() & 0xffffff);
    }
  });
}

const _places = [1, 0, 5, 2, 0];
