// The smallest phone, the longest language, large text and the keyboard up: the
// button stays seen, the field stays seen, and nothing overflows.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/notice.dart';

import '../pictures.dart';
import 'support.dart';

const small = Size(320, 568);
const keys = 260.0;

/// The keyboard comes up as a keyboard does: not at once.
Future<void> rise(WidgetTester tester) async {
  for (final part in [.25, .5, .75, 1.0]) {
    keyboard(tester, keys * part);
    await tester.pump(const Duration(milliseconds: 30));
  }
  await settle(tester);
}

/// The button lies over the keyboard, whole.
void buttonSeen(WidgetTester tester) {
  final button = tester.getRect(find.byType(SakinaButton).last);
  expect(button.bottom, lessThanOrEqualTo(small.height - keys), reason: 'the button');
  expect(button.top, greaterThan(0));
}

/// The field lies whole over the button, or over the keyboard where there is
/// no button.
void fieldSeen(WidgetTester tester, {bool button = true}) {
  final field = tester.getRect(find.byType(TextField));
  // Over an iPhone's foot there is a soft edge of 20, which covers too.
  final edge = debugDefaultTargetPlatformOverride == TargetPlatform.iOS ||
          Theme.of(tester.element(find.byType(TextField))).platform ==
              TargetPlatform.iOS
      ? 20
      : 0;
  final floor = button
      ? tester.getRect(find.byType(SakinaButton).last).top - edge
      : small.height - keys;
  expect(field.bottom, lessThanOrEqualTo(floor), reason: 'the field');
  // Under the banner or the arrow back, whichever reaches further down.
  final covering = [
    for (final banner in find.byType(SakinaBanner).evaluate())
      tester.getRect(find.byWidget(banner.widget)).bottom,
    for (final back in find.byType(SakinaIconButton).evaluate())
      if (tester.getRect(find.byWidget(back.widget)).left < 60)
        tester.getRect(find.byWidget(back.widget)).bottom,
  ];
  expect(
    field.top,
    greaterThanOrEqualTo(covering.fold(0.0, math.max) - 4),
    reason: 'the field',
  );
}

/// The line that is written on lies between what covers the page from above and
/// the foot. With the banner there, the smallest phone has no room for more.
void lineSeen(WidgetTester tester) {
  final line = tester.getRect(find.byType(EditableText));
  final banner = tester.getRect(find.byType(SakinaBanner));
  expect(line.top, greaterThanOrEqualTo(banner.bottom - 4), reason: 'the line');
  expect(line.top, lessThan(small.height - keys), reason: 'the line');
}

/// [words] can be read after at most one scroll: nothing of it lies under the
/// foot once it was brought into sight.
Future<void> oneScrollAway(WidgetTester tester, String words) async {
  final found = find.text(words);
  expect(found, findsOneWidget);
  await tester.ensureVisible(found);
  await settle(tester, 4);
  expect(tester.getRect(found).bottom, lessThanOrEqualTo(small.height - keys),
      reason: words);
}

void main() {
  final tg = words('tg');
  setUpAll(loadFonts);

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    Future<Opened> open(WidgetTester tester, {Server? server}) => openSignIn(
          tester,
          server: server,
          language: 'tg',
          size: small,
          textSize: 1.5,
          platform: platform,
        );
    final name = platform == TargetPlatform.iOS ? 'iphone' : 'android';

    testWidgets('the address on $name', (tester) async {
      final app = await open(tester);
      await rise(tester);
      buttonSeen(tester);
      fieldSeen(tester);
      await takePicture(tester, 'keys.address.$name');

      await toCode(app, email: 'nekruz');
      buttonSeen(tester);
      fieldSeen(tester);
      await takePicture(tester, 'keys.address-error.$name');
      await oneScrollAway(tester, tg.t('arrival.address.error.format'));
    });

    testWidgets('the address without a connection on $name', (tester) async {
      final app = await open(tester, server: Server()..offline = true);
      await rise(tester);
      await toCode(app);
      buttonSeen(tester);
      lineSeen(tester);
      await takePicture(tester, 'keys.address-offline.$name');
    });

    testWidgets('the code on $name', (tester) async {
      final server = Server()
        ..refuseVerify = refusal('unauthorized', 'invalid code', status: 401);
      final app = await open(tester, server: server);
      await rise(tester);
      await toCode(app);
      await rise(tester);
      fieldSeen(tester, button: false);
      await takePicture(tester, 'keys.code.$name');

      await writeCode(app, '000000');
      fieldSeen(tester, button: false);
      await takePicture(tester, 'keys.code-wrong.$name');
      await oneScrollAway(tester, tg.t('arrival.code.error.wrong'));
    });

    testWidgets('the code without a connection on $name', (tester) async {
      final server = Server();
      final app = await open(tester, server: server);
      await rise(tester);
      await toCode(app);
      server.offline = true;
      await writeCode(app);
      await rise(tester);
      lineSeen(tester);
      await takePicture(tester, 'keys.code-offline.$name');
    });

    testWidgets('a code that has run out on $name', (tester) async {
      final server = Server()
        ..resendAfter = 0
        ..refuseVerify = refusal('unauthorized', 'code expired', status: 401);
      final app = await open(tester, server: server);
      await rise(tester);
      await toCode(app);
      await writeCode(app);
      await takePicture(tester, 'keys.code-expired.$name');
      await oneScrollAway(tester, tg.t('arrival.code.again'));
    });

    testWidgets('the invitation on $name', (tester) async {
      final app = await open(tester, server: Server()..invitation = true);
      await rise(tester);
      await toCode(app);
      await writeCode(app);
      await rise(tester);
      buttonSeen(tester);
      fieldSeen(tester);
      await takePicture(tester, 'keys.invite.$name');

      await tester.enterText(find.byType(TextField), 'AB');
      await press(tester, tg.t('arrival.invite.submit'));
      buttonSeen(tester);
      fieldSeen(tester);
      await takePicture(tester, 'keys.invite-error.$name');
      await oneScrollAway(tester, tg.t('arrival.invite.error.short'));
    });

    testWidgets('the name on $name', (tester) async {
      final app = await open(tester, server: Server()..newcomer = true);
      await rise(tester);
      await toCode(app);
      await writeCode(app);
      await rise(tester);
      buttonSeen(tester);
      fieldSeen(tester);
      await takePicture(tester, 'keys.name.$name');

      await press(tester, tg.t('arrival.name.submit'));
      buttonSeen(tester);
      fieldSeen(tester);
      await takePicture(tester, 'keys.name-error.$name');
      await oneScrollAway(tester, tg.t('arrival.name.error.empty'));
    });
  }

  // The widths between, and a tablet, in Tajik and Russian.
  for (final size in [const Size(393, 852), const Size(834, 1194)]) {
    for (final language in ['tg', 'ru']) {
      for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
        final name = '${size.width.toInt()}-$language-${platform.name}';
        testWidgets('the way in at $name', (tester) async {
          debugDisableShadows = false;
          try {
            final server = Server()
              ..newcomer = true
              ..invitation = true;
            final app = await openSignIn(
              tester,
              server: server,
              language: null,
              shown: language,
              size: size,
              textSize: language == 'tg' ? 1.5 : 1,
              platform: platform,
            );
            await takePicture(tester, 'wide.language.$name');
            await press(tester, language == 'tg' ? 'Тоҷикӣ' : 'Русский');
            await takePicture(tester, 'wide.address.$name');
            await toCode(app);
            await takePicture(tester, 'wide.code.$name');
            await writeCode(app);
            await takePicture(tester, 'wide.invite.$name');
            await tester.enterText(find.byType(TextField), 'ABCD2345');
            await press(tester, words(language).t('arrival.invite.submit'));
            await settle(tester);
            await takePicture(tester, 'wide.name.$name');
            expect(app.session.isAuthenticated, isTrue);
          } finally {
            debugDisableShadows = true;
          }
        });
      }
    }
  }
}
