import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/qr.dart';

import 'qr_reader.dart';
import 'support.dart';

// The codes are compared with those of another program and read back with a
// reader that shares nothing with what wrote them; then once more from the
// screen, by day and by night.

/// What python-qrcode 8.3.1 makes of the text in byte mode, level M: a row to
/// a word, its bits in hexadecimal.
const _known = {
  'sakina:u:nekruz_r':
      '1fcfd7f 1055641 174ff5d 1749f5d 175765d 1049b41 1fd557f 000bd00 1540612 '
          '122d7cf 05d098b 18a80f0 19ef2e1 07979ef 16ff4ff 0939f01 12d25f1 '
          '001e515 1fc8b53 104a110 17591f1 1743b18 175b53d 1041dfa 1fd678b',
  'https://example.com/i/k7Qw2Zp9Rt4Xb1Lm6Hs3Vd':
      '1fc5ce27f 1046e9541 1757ac15d 175b73d5d 175cac15d 105b39d41 1fd55557f '
          '001860800 17c47847c 16b457a6e 0e5c25896 09b843c5c 01f506b9a '
          '129579e23 0b7bcedc6 15ab13edc 1a599e1b1 049dba26f 01f8a9474 '
          '1481cd13c 0dcf73cba 1d3e240c5 167af94a2 10a560b94 11e3b05fb '
          '001303917 1fc6f5b56 1050d3f1d 1755669f8 175cb1d95 1751460ec '
          '104853e1c 1fd0da5e6',
  'Салом, ҷаҳон':
      '1fc247f 104d841 1756c5d 175d75d 175275d 105b041 1fd557f 001da00 17c4b7c '
          '0eaec9b 1d47c8a 121aa4f 17d6765 1715738 10fc198 15ad975 114dbf1 '
          '0014d1b 1fcf55a 105a71c 17521f7 1759b7f 1758e15 1049845 1fd5543',
};

void main() {
  _known.forEach((text, rows) {
    test('the code of "$text" is the known one', () {
      final modules = qrModules(text);
      expect(
        [
          for (final row in modules)
            row
                .fold(0, (sum, on) => sum << 1 | (on ? 1 : 0))
                .toRadixString(16)
                .padLeft((row.length + 3) ~/ 4, '0'),
        ].join(' '),
        rows,
      );
    });
  });

  test('every length that fits is read back, in the smallest code it fits', () {
    final random = math.Random(7);
    const letters =
        'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_:/.';
    // The most bytes each version holds at level M: table 7.
    const most = [14, 26, 42, 62, 84, 106];
    for (var length = 0; length <= most.last; length++) {
      final text = [
        for (var i = 0; i < length; i++)
          letters[random.nextInt(letters.length)],
      ].join();
      final modules = qrModules(text);
      expect(readQr(modules), text);
      expect(
        (modules.length - 17) ~/ 4,
        most.indexWhere((bytes) => length <= bytes) + 1,
      );
    }
    expect(readQr(qrModules('Ғӣқӯҳҷ')), 'Ғӣқӯҳҷ');
    expect(() => qrModules('x' * 107), throwsArgumentError);
  });

  for (final day in [false, true]) {
    for (final (platform, ratio) in [(android, 2.625), (iPhone, 3.0)]) {
      testWidgets(
          'it is read from the screen, ${platform.name}, '
          '${day ? 'day' : 'night'}', (tester) async {
        phone(tester, 412, ratio: ratio);
        for (final text in _known.keys) {
          for (final size in [288.0, 160.0]) {
            await tester.pumpWidget(app(
              Center(child: SakinaQr(text: text, label: 'QR', size: size)),
              platform: platform,
              day: day,
            ));
            final view = tester.binding.renderViews.first;
            final box = tester.getRect(find.byType(SakinaQr));
            final from = Offset(box.left, box.top) * ratio;
            final wide = (size * ratio).floor();
            final bytes = (await tester.runAsync(() async {
              final image = await (view.debugLayer! as OffsetLayer)
                  .toImage(Offset.zero & view.flutterView.physicalSize);
              final bytes = await image.toByteData();
              image.dispose();
              return bytes;
            }))!;
            final across = view.flutterView.physicalSize.width.round();
            int colour(int x, int y) => bytes.getUint32(
                  ((from.dy.ceil() + y) * across + from.dx.ceil() + x) * 4,
                );
            const black = 0x141414ff, white = 0xffffffff;

            // Where the code itself begins and ends.
            var start = wide, end = 0;
            for (var y = 0; y < wide - 1; y++) {
              for (var x = 0; x < wide - 1; x++) {
                // The corners of the plate are round, and show the page.
                final near = 16 * ratio;
                if ((x < near || x > wide - near) &&
                    (y < near || y > wide - near)) {
                  continue;
                }
                if (colour(x, y) == white) continue;
                expect(colour(x, y), black, reason: 'grey at $x, $y');
                start = math.min(start, math.min(x, y));
                end = math.max(end, math.max(x, y));
              }
            }
            final count = qrModules(text).length;
            final module = (end - start + 1) / count;
            expect(module, module.roundToDouble(),
                reason: 'a module is $module pixels');
            expect(start, greaterThanOrEqualTo(SakinaQr.quiet * module));
            expect(wide - end, greaterThanOrEqualTo(SakinaQr.quiet * module));
            final read = [
              for (var r = 0; r < count; r++)
                [
                  for (var c = 0; c < count; c++)
                    colour(
                          start + ((c + .5) * module).floor(),
                          start + ((r + .5) * module).floor(),
                        ) ==
                        black,
                ],
            ];
            expect(readQr(read), text);
          }
        }
      });
    }
  }

  testWidgets('a screen reader is told whose it is', (tester) async {
    final meaning = tester.ensureSemantics();
    await tester.pumpWidget(app(
      const Center(child: SakinaQr(text: 'A', label: 'QR-код Нозанин')),
    ));
    expect(find.bySemanticsLabel('QR-код Нозанин'), findsOneWidget);
    meaning.dispose();
  });
}
