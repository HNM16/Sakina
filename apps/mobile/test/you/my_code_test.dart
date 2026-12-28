import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_book.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/links.dart';
import 'package:sakina/src/ui/qr.dart';
import 'package:sakina/src/ui/sections/profile/scan/scan_page.dart';
import 'package:sakina/src/ui/sections/profile/you/my_code_page.dart';

import '../kit/qr_reader.dart';
import 'support.dart';

/// Reads the code as a camera would see it: from the picture of the screen.
Future<String> _readFromTheScreen(WidgetTester tester) async {
  final view = tester.binding.renderViews.first;
  final ratio = view.flutterView.devicePixelRatio;
  final box = tester.getRect(find.byType(SakinaQr));
  final bytes = (await tester.runAsync(() async {
    final image = await (view.debugLayer! as OffsetLayer)
        .toImage(Offset.zero & view.flutterView.physicalSize);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return bytes;
  }))!;
  final across = view.flutterView.physicalSize.width.round();
  final left = (box.left * ratio).ceil();
  final top = (box.top * ratio).ceil();
  final wide = (box.width * ratio).floor();
  bool dark(int x, int y) =>
      bytes.getUint32(((top + y) * across + left + x) * 4) == 0x141414ff;

  // Where the code begins and ends, inside the round corners of the plate.
  final near = 16 * ratio;
  var start = wide, end = 0;
  for (var y = 0; y < wide - 1; y++) {
    for (var x = 0; x < wide - 1; x++) {
      if ((x < near || x > wide - near) && (y < near || y > wide - near)) {
        continue;
      }
      if (!dark(x, y)) continue;
      start = x < start ? x : start;
      start = y < start ? y : start;
      end = x > end ? x : end;
      end = y > end ? y : end;
    }
  }
  // The square at the first corner is seven modules across.
  var run = 0;
  while (dark(start + run, start)) {
    run++;
  }
  final module = run / 7;
  final count = ((end - start + 1) / module).round();
  return readQr([
    for (var r = 0; r < count; r++)
      [
        for (var c = 0; c < count; c++)
          dark(start + ((c + .5) * module).floor(),
              start + ((r + .5) * module).floor()),
      ],
  ]);
}

/// The real repository, whose person's own link has [token].
class _WithToken extends ChangeNotifier implements ChatRepository {
  _WithToken(this.real, this.token);

  final ChatRepository real;
  final String token;

  @override
  late final AccountBook account = _AccountWithToken(real.account, token);

  @override
  LineState get line => real.line;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _AccountWithToken extends ChangeNotifier implements AccountBook {
  _AccountWithToken(this.real, this.token);

  final AccountBook real;
  final String token;

  @override
  Me? get me => real.me;

  @override
  Future<String> linkToken() async => token;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  for (final night in [false, true]) {
    testWidgets('the code of an @name is read back, ${night ? 'night' : 'day'}',
        (tester) async {
      FakeCamera();
      final bench = await Bench.open(tester, night: night);
      await bench.show(MyCodePage(scope: bench.scope));

      final text = await _readFromTheScreen(tester);
      expect(SakinaLinks.read(text), const SakinaLink.name('nekruz_r'));
      expect(find.text('Некруз Раҳимов'), findsOneWidget);
      expect(find.text('@nekruz_r'), findsOneWidget);
      expect(find.text(ru.t('you.qr.how')), findsOneWidget);
      // There is no address to send yet.
      expect(SakinaLinks.site, isEmpty);
      expect(find.text(ru.t('you.qr.send')), findsNothing);
      await bench.close();
    });
  }

  testWidgets('without an @name the code holds the person\'s own link',
      (tester) async {
    FakeCamera();
    final bench = await Bench.open(tester);
    await bench.done(bench.scope.repository.account.change(username: ''));
    // A token as long as the server makes them. Those of the trial app are
    // shorter than a link may be.
    const token = 'q3ZtY0pLm8Vd2sXcR6nHfA1eWbJ9uKoT4gIyC7xPzMk';
    await bench.show(MyCodePage(
        scope: scopeLike(bench.scope,
            repository: _WithToken(bench.scope.repository, token))));

    final text = await _readFromTheScreen(tester);
    expect(SakinaLinks.read(text), const SakinaLink.token(token));
    expect(find.textContaining('@'), findsNothing);
    await bench.close();
  });

  testWidgets('the screen is at full brightness only while the code is looked at',
      (tester) async {
    final camera = FakeCamera();
    final bench = await Bench.open(tester);
    await bench.show(MyCodePage(scope: bench.scope));
    expect(camera.bright, isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await bench.wait(const Duration(milliseconds: 100));
    expect(camera.bright, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await bench.wait(const Duration(milliseconds: 100));
    expect(camera.bright, isTrue);

    await back(bench);
    expect(camera.bright, isFalse);
    await bench.close();
  });

  testWidgets('the way to the scanner is there only where a camera is',
      (tester) async {
    final camera = FakeCamera(access: 'none');
    final bench = await Bench.open(tester);
    await bench.show(MyCodePage(scope: bench.scope));
    expect(find.bySemanticsLabel(ru.t('people.new.scan')), findsNothing);

    camera.access = 'no';
    await bench.show(MyCodePage(scope: bench.scope));
    await tester.tap(find.bySemanticsLabel(ru.t('people.new.scan')));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(ScanPage), findsOneWidget);
    await bench.close();
  });

  testWidgets('a phone that is low gets a smaller code, never under 200',
      (tester) async {
    FakeCamera();
    for (final (height, side) in [(780.0, 288.0), (420.0, 270.0), (320.0, 200.0)]) {
      final bench = await Bench.open(tester, size: Size(568, height));
      await bench.show(MyCodePage(scope: bench.scope));
      expect(tester.getSize(find.byType(SakinaQr)).height, side,
          reason: '$height');
      await bench.close();
    }
  });
}
