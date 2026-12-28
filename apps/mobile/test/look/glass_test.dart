import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/glass.dart';

import 'support.dart';

const _channel = MethodChannel('sakina/phone');
const _words = 'Ҷавоб додан';

Widget _glass({
  required TargetPlatform platform,
  GlassLook? look,
  bool menu = false,
  bool highContrast = false,
  Brightness brightness = Brightness.dark,
}) {
  Widget glass = Center(
    child: SakinaGlass(
      menu: menu,
      borderRadius: BorderRadius.circular(14),
      child: const SizedBox(width: 200, height: 56, child: Text(_words)),
    ),
  );
  if (look != null) glass = SakinaGlassLook(look: look, child: glass);
  return app(
    Scaffold(body: glass),
    platform: platform,
    highContrast: highContrast,
    brightness: brightness,
  );
}

/// The surface itself and the shadow round it.
(BoxDecoration surface, GlassShadow shadow) _drawn(WidgetTester tester) {
  Finder inGlass(Type type) => find.descendant(
        of: find.byType(SakinaGlass),
        matching: find.byType(type),
      );
  final surface = tester.widget<DecoratedBox>(inGlass(DecoratedBox).last);
  final painter = tester
      .widgetList<CustomPaint>(inGlass(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<GlassShadow>()
      .single;
  return (surface.decoration as BoxDecoration, painter);
}

final _blurred = find.descendant(
  of: find.byType(SakinaGlass),
  matching: find.byType(BackdropFilter),
);

void main() {
  const night = SakinaPalette.night;
  var lessTransparency = false;
  var asked = 0;

  setUp(() {
    lessTransparency = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
      if (call.method != 'reduceTransparency') return null;
      asked++;
      return lessTransparency;
    });
  });

  // First in the file: the phone is asked once for the whole app.
  testWidgets('less transparency is asked for once, and again on return',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await tester.pumpWidget(
      _glass(platform: TargetPlatform.iOS, look: GlassLook.blur),
    );
    await tester.pumpWidget(
      _glass(platform: TargetPlatform.iOS, look: GlassLook.blur, menu: true),
    );
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(_blurred, findsOneWidget);

    lessTransparency = true;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(asked, 2);
    expect(_blurred, findsNothing);
    final (surface, shadow) = _drawn(tester);
    expect(surface.color, night.ground);
    expect(surface.border, Border.all(color: night.ink));
    expect(shadow.shadows, isEmpty);

    lessTransparency = false;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(_blurred, findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('solid unless another look is chosen', (tester) async {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      await tester.pumpWidget(_glass(platform: platform));
      await tester.pumpAndSettle();
      expect(_blurred, findsNothing);
      final (surface, shadow) = _drawn(tester);
      expect(surface.color, night.menu);
      expect(
        surface.border,
        Border.all(color: night.ink.withValues(alpha: .16), width: .5),
      );
      // A shadow on iPhone only.
      expect(
        shadow.shadows,
        platform == TargetPlatform.iOS ? hasLength(1) : isEmpty,
      );
    }
  });

  testWidgets('Android has it solid whatever is asked', (tester) async {
    for (final look in GlassLook.values) {
      await tester.pumpWidget(
        _glass(platform: TargetPlatform.android, look: look),
      );
      await tester.pumpAndSettle();
      expect(_blurred, findsNothing, reason: look.name);
      final (surface, shadow) = _drawn(tester);
      expect(surface.color, night.menu);
      expect(shadow.shadows, isEmpty);
    }
  });

  testWidgets('blur and glass show what is under, inside their own size',
      (tester) async {
    for (final (look, menu, opacity) in [
      (GlassLook.blur, false, .80),
      (GlassLook.glass, false, .80),
      (GlassLook.blur, true, .92),
    ]) {
      await tester.pumpWidget(
        _glass(platform: TargetPlatform.iOS, look: look, menu: menu),
      );
      await tester.pumpAndSettle();
      expect(_blurred, findsOneWidget);
      final clip =
          find.ancestor(of: _blurred, matching: find.byType(ClipRRect));
      expect(tester.getSize(clip.first), const Size(200, 56));
      expect(
        _drawn(tester).$1.color,
        night.menu.withValues(alpha: opacity),
      );
    }
  });

  testWidgets('the shadow begins at the surface, and is not under one that is '
      'seen through', (tester) async {
    debugDisableShadows = false;
    try {
      for (final look in [GlassLook.solid, GlassLook.blur]) {
        await tester.pumpWidget(RepaintBoundary(
          child: _glass(
            platform: TargetPlatform.iOS,
            look: look,
            brightness: Brightness.light,
          ),
        ));
        await tester.pumpAndSettle();
        final box = tester.getRect(find.byType(SakinaGlass));
        final page = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).first,
        );
        final (image, bytes) = (await tester.runAsync(() async {
          final image = await page.toImage();
          return (image, (await image.toByteData())!);
        }))!;
        int light(double x, double y) =>
            bytes.getUint8((y.round() * image.width + x.round()) * 4);
        final middle = box.center.dx;
        final far = light(middle, box.bottom + 60);
        // Darkest right under it, and lighter with every step away.
        final under = [1, 4, 8, 14].map((y) => light(middle, box.bottom + y));
        expect(under.first, lessThan(far - 12), reason: look.name);
        expect(under, orderedEquals([...under]..sort()), reason: look.name);
        // The surface is as light as its own tone over the page.
        expect(
          light(box.right - 20, box.center.dy),
          greaterThanOrEqualTo(far),
          reason: look.name,
        );
        image.dispose();
      }
    } finally {
      debugDisableShadows = true;
    }
  });

  testWidgets('high contrast is the ground with an edge in ink',
      (tester) async {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      for (final (brightness, palette) in [
        (Brightness.dark, SakinaPalette.night),
        (Brightness.light, SakinaPalette.day),
      ]) {
        await tester.pumpWidget(_glass(
          platform: platform,
          look: GlassLook.blur,
          highContrast: true,
          brightness: brightness,
        ));
        await tester.pumpAndSettle();
        expect(_blurred, findsNothing);
        final (surface, shadow) = _drawn(tester);
        expect(surface.color, palette.ground);
        expect(surface.border, Border.all(color: palette.ink));
        expect(shadow.shadows, isEmpty);
      }
    }
  });
}
