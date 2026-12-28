// From the language to being signed in: the way there and back, the code, the
// invitation, the name, and the whole way by keyboard and by screen reader.
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/auth/language_page.dart';
import 'package:sakina/src/ui/auth/sign_in.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/icons.dart';

import 'support.dart';

Finder button(String label) => find.widgetWithText(SakinaButton, label);

/// Whether the button that says [label] can be pressed.
bool alive(WidgetTester tester, String label) =>
    tester.widget<SakinaButton>(button(label)).onPressed != null;

Future<void> back(WidgetTester tester) async {
  await tester.tap(find.byIcon(SakinaIcons.back).hitTestable());
  await settle(tester);
}

/// The phone's own Back.
Future<void> phoneBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

TextEditingController box(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!;

/// A small picture in a folder of its own.
Future<File> picture8() async {
  final folder = await Directory.systemTemp.createTemp('arrival_photo');
  final file = File('${folder.path}/me.png');
  final recorder = PictureRecorder();
  Canvas(recorder).drawRect(
      const Rect.fromLTWH(0, 0, 8, 8), Paint()..color = const Color(0xFF808080));
  final image = await recorder.endRecording().toImage(8, 8);
  final bytes = await image.toByteData(format: ImageByteFormat.png);
  await file.writeAsBytes(bytes!.buffer.asUint8List());
  return file;
}

/// From the gallery.
Future<void> pickPhoto(WidgetTester tester, String Function(String) said) async {
  await tester.tap(find.text(said('arrival.name.photo')));
  await settle(tester);
  await tester.tap(find.text(said('from_gallery')));
  for (var i = 0; i < 20; i += 1) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text(said('you.edit.another')), findsOneWidget);
}

void main() {
  final ru = words('ru');
  String said(String key, [Map<String, Object> with_ = const {}]) => ru.t(key, with_);
  setUpAll(loadFonts);

  group('what was entered at the name is there when the app is opened again', () {
    Server newcomer() => Server()..newcomer = true;

    Future<Opened> atName(WidgetTester tester, Server server) async {
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      await writeCode(app);
      return app;
    }

    File? shownPhoto(WidgetTester tester) {
      final faces = find.byType(SakinaFace).evaluate();
      return faces.isEmpty ? null : (faces.single.widget as SakinaFace).file;
    }

    testWidgets('the name and the photo, after Back left the app', (tester) async {
      final file = (await tester.runAsync(picture8))!;
      addTearDown(() => file.parent.deleteSync(recursive: true));
      phoneGives(tester, file.path);
      final app = await atName(tester, newcomer());
      await pickPhoto(tester, said);
      await tester.enterText(find.byType(TextField), 'Некруз');
      await phoneBack(tester);

      final again = await startAgain(app);
      expect(find.text(said('arrival.name.title')), findsOneWidget);
      expect(typed(tester), 'Некруз');
      expect(box(tester).selection.baseOffset, 6);
      expect(shownPhoto(tester)?.path, file.path);
      expect(find.text(said('you.edit.another')), findsOneWidget);
      // Shown, and nothing more: it is for the person to send.
      expect(again.server.count('PATCH /v1/me'), 0);
      expect(again.done, isEmpty);

      // The step is finished: the photo that was brought back goes with the
      // press, and nothing of the draft is left.
      const phone = MethodChannel('sakina/phone');
      final prepared = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(phone,
          (call) async {
        if (call.method != 'cleanJpeg') return null;
        prepared.add((call.arguments as Map)['path'] as String);
        return file.readAsBytesSync();
      });
      await tester.tap(find.text(said('arrival.name.submit')));
      for (var i = 0; i < 20; i += 1) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(prepared.toSet(), {file.path});
      expect(again.done, hasLength(1));
      expect(again.session.nameDraft, isNull);
    });

    testWidgets('a photo that was removed stays removed', (tester) async {
      final file = (await tester.runAsync(picture8))!;
      addTearDown(() => file.parent.deleteSync(recursive: true));
      phoneGives(tester, file.path);
      final app = await atName(tester, newcomer());
      await pickPhoto(tester, said);
      await tester.tap(find.byTooltip(said('arrival.name.photo.remove')));
      await settle(tester);
      await startAgain(app);
      expect(shownPhoto(tester), isNull);
      expect(find.text(said('arrival.name.photo')), findsOneWidget);
    });

    testWidgets('a photo that is gone from the phone is not shown', (tester) async {
      final file = (await tester.runAsync(picture8))!;
      addTearDown(() => file.parent.deleteSync(recursive: true));
      phoneGives(tester, file.path);
      final app = await atName(tester, newcomer());
      await pickPhoto(tester, said);
      await tester.enterText(find.byType(TextField), 'Некруз');
      file.deleteSync();
      await startAgain(app);
      expect(typed(tester), 'Некруз');
      expect(shownPhoto(tester), isNull);
      expect(find.text(said('arrival.name.photo')), findsOneWidget);
    });

    testWidgets('nothing of it after the sign-in lapsed', (tester) async {
      final server = newcomer();
      final app = await atName(tester, server);
      await tester.enterText(find.byType(TextField), 'Некруз');
      server.refuseName = refusal('unauthorized', 'this sign-in is over', status: 401);
      await press(tester, said('arrival.name.submit'));
      await settle(tester);
      expect(find.text(said('arrival.address.title')), findsOneWidget);
      expect(app.session.nameDraft, isNull);
    });

    testWidgets('nothing of it for another account', (tester) async {
      final app = await atName(tester, newcomer());
      await tester.enterText(find.byType(TextField), 'Некруз');
      await app.session.save(
        accessToken: 'access',
        refreshToken: 'refresh',
        user: const PublicUser(id: 'me', displayName: ''),
      );
      expect(app.session.nameDraft?.name, 'Некруз');
      await app.session.save(
        accessToken: 'access',
        refreshToken: 'refresh',
        user: const PublicUser(id: 'other', displayName: ''),
      );
      expect(app.session.nameDraft, isNull);
    });
  });

  group('the title of the photo row is never cut', () {
    for (final language in ['ru', 'tg', 'en']) {
      for (final textSize in [1.0, 1.29, 1.5, 2.0]) {
        testWidgets('$language at $textSize, 320 wide', (tester) async {
          final l10n = words(language);
          String there(String key) => l10n.t(key);
          final file = (await tester.runAsync(picture8))!;
          addTearDown(() => file.parent.deleteSync(recursive: true));
          phoneGives(tester, file.path);
          final app = await openSignIn(
            tester,
            server: Server()..newcomer = true,
            language: language,
            size: const Size(320, 568),
            textSize: textSize,
          );
          await toCode(app);
          await writeCode(app);

          void whole(String key) {
            final line = tester.renderObject<RenderParagraph>(find.descendant(
              of: find.text(there(key)),
              matching: find.byType(RichText),
            ));
            expect(line.didExceedMaxLines, isFalse, reason: there(key));
          }

          whole('arrival.name.photo');
          await tester.ensureVisible(find.text(there('arrival.name.photo')));
          await pickPhoto(tester, there);
          whole('you.edit.another');
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('the way back', () {
    testWidgets('by the arrow: code, address, language', (tester) async {
      final app = await openSignIn(tester);
      await toCode(app);
      expect(find.text(said('arrival.code.sent')), findsOneWidget);

      await back(tester);
      expect(typed(tester), 'nozanin@example.tj');
      await back(tester);
      expect(find.text('Тоҷикӣ'), findsOneWidget);
      await press(tester, 'Русский');
      expect(typed(tester), 'nozanin@example.tj');
    });

    testWidgets("by the phone's Back, keeping what was typed", (tester) async {
      final app = await openSignIn(tester);
      await toCode(app);
      await tester.enterText(find.byType(TextField), '123');

      await phoneBack(tester);
      expect(typed(tester), 'nozanin@example.tj');
      // With a code already sent to this address the button leads back to it,
      // and what was typed there is still there.
      await press(tester, said('arrival.address.submit'));
      expect(typed(tester), '123');
      expect(app.server.count('POST /v1/auth/otp/request'), 1);

      await phoneBack(tester);
      await phoneBack(tester);
      expect(find.text('Тоҷикӣ'), findsOneWidget);
    });

    testWidgets('by the pencil beside the address', (tester) async {
      final app = await openSignIn(tester);
      await toCode(app);
      await tester.tap(find.byIcon(SakinaIcons.edit));
      await settle(tester);
      expect(typed(tester), 'nozanin@example.tj');
      expect(find.text(said('arrival.address.title')), findsOneWidget);
    });

    testWidgets('the arrow is named in Tajik', (tester) async {
      final app = await openSignIn(tester, language: 'tg');
      await toCode(app);
      expect(find.byTooltip(words('tg').t('kit.back')), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
    });
  });

  group('the address', () {
    testWidgets('what is wrong with it is said before the server is asked',
        (tester) async {
      final app = await openSignIn(tester);
      for (final (written, key) in [
        ('', 'arrival.address.error.empty'),
        ('нозанин@example.tj', 'arrival.address.error.letters'),
        ('+992 90 123 45 67', 'arrival.address.error.phone'),
        ('nekruz', 'arrival.address.error.format'),
        ('nekruz@gmail', 'arrival.address.error.format'),
      ]) {
        await tester.enterText(find.byType(TextField), written);
        await press(tester, said('arrival.address.submit'));
        expect(find.text(said(key)), findsOneWidget, reason: written);
      }
      expect(app.server.asked, isEmpty);

      // It goes when somebody types.
      await tester.enterText(find.byType(TextField), 'nekruz@gmail.c');
      await settle(tester);
      expect(find.text(said('arrival.address.error.format')), findsNothing);
    });

    testWidgets('is written with the keyboard for addresses, without correction',
        (tester) async {
      await openSignIn(tester);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.keyboardType, TextInputType.emailAddress);
      expect(field.autocorrect, isFalse);
      expect(field.enableSuggestions, isFalse);
      expect(field.autofillHints, contains(AutofillHints.email));
      // The cursor is in it when the page opens.
      expect(tester.testTextInput.isVisible, isTrue);
    });
  });

  group('the wait for a new code', () {
    Finder wait(String time) =>
        find.text(said('arrival.code.wait', {'time': time}));

    testWidgets('counts down, then a new one is sent', (tester) async {
      final app = await openSignIn(tester);
      await toCode(app);
      expect(wait('1:00'), findsOneWidget);
      expect(button(said('arrival.code.again')), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      expect(wait('0:59'), findsOneWidget);
      for (var i = 0; i < 59; i += 1) {
        await tester.pump(const Duration(seconds: 1));
      }

      await press(tester, said('arrival.code.again'));
      expect(app.server.count('POST /v1/auth/otp/request'), 2);
      expect(find.text(said('arrival.code.resent')), findsOneWidget);
      expect(wait('1:00'), findsOneWidget);
    });

    testWidgets('is right after the app was away', (tester) async {
      final app = await openSignIn(tester);
      await toCode(app);
      var away = Duration.zero;
      signInNow = () => tester.binding.clock.now().add(away);

      // Nothing of the app runs while it is away, and the clock goes on.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      away = const Duration(seconds: 45);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.textContaining('0:1'), findsOneWidget);
      expect(wait('1:00'), findsNothing);
    });

    testWidgets('a refusal to send so soon is counted down too', (tester) async {
      final server = Server()
        ..refuseRequest = refusal('rate_limited', 'a code was already sent; wait',
            status: 429, more: {'retry_after': 30});
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      // A code is on its way: its page, with the time that is left.
      expect(find.text(said('arrival.code.sent')), findsOneWidget);
      expect(wait('0:30'), findsOneWidget);
      expect(button(said('arrival.code.again')), findsNothing);
    });

    testWidgets('a code asked for a moment ago is not asked for again',
        (tester) async {
      final app = await openSignIn(tester);
      await toCode(app);
      await back(tester);
      await press(tester, said('arrival.address.submit'));
      expect(find.text(said('arrival.code.sent')), findsOneWidget);
      expect(app.server.count('POST /v1/auth/otp/request'), 1);

      // Another address is another code.
      await back(tester);
      await toCode(app, email: 'other@example.tj');
      expect(app.server.count('POST /v1/auth/otp/request'), 2);
    });
  });

  group('the code', () {
    testWidgets('sends itself at six figures, taking what was pasted with spaces',
        (tester) async {
      final app = await openSignIn(tester);
      await toCode(app);
      await writeCode(app, ' 12 34-56 ');
      expect(app.server.bodies('POST /v1/auth/otp/verify').single['code'], '123456');
      expect(app.done, [(newcomer: false, invitedBy: null)]);
    });

    testWidgets('takes what the phone read from the letter', (tester) async {
      final app = await openSignIn(tester);
      await toCode(app);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.autofillHints, contains(AutofillHints.oneTimeCode));
      expect(field.keyboardType, TextInputType.number);
      tester.testTextInput.updateEditingValue(const TextEditingValue(
        text: '123456',
        selection: TextSelection.collapsed(offset: 6),
      ));
      await settle(tester, 12);
      expect(app.done, hasLength(1));
    });

    testWidgets('a wrong one stays chosen, so that one types over it',
        (tester) async {
      final server = Server()
        ..refuseVerify = refusal('unauthorized', 'invalid code', status: 401);
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      await writeCode(app, '000000');
      expect(find.text(said('arrival.code.error.wrong')), findsOneWidget);
      expect(typed(tester), '000000');
      expect(box(tester).selection,
          const TextSelection(baseOffset: 0, extentOffset: 6));

      // The first figure takes the place of all of them.
      server.refuseVerify = null;
      tester.testTextInput.updateEditingValue(const TextEditingValue(
        text: '7',
        selection: TextSelection.collapsed(offset: 1),
      ));
      await settle(tester);
      expect(find.text(said('arrival.code.error.wrong')), findsNothing);
      await writeCode(app, '777777');
      expect(app.done, hasLength(1));
      expect(server.count('POST /v1/auth/otp/verify'), 2);
    });

    testWidgets('after five wrong ones only a new code is a way on',
        (tester) async {
      final server = Server()
        ..refuseVerify = refusal('unauthorized', 'invalid code', status: 401)
        ..resendAfter = 0;
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      for (var i = 0; i < 5; i += 1) {
        await writeCode(app, '00000$i');
      }
      expect(find.text(said('arrival.code.error.many')), findsOneWidget);
      await writeCode(app, '999999');
      expect(server.count('POST /v1/auth/otp/verify'), 5);

      server.refuseVerify = null;
      await press(tester, said('arrival.code.again'));
      expect(find.text(said('arrival.code.error.many')), findsNothing);
      // The cursor is in the box again.
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      await writeCode(app);
      expect(app.done, hasLength(1));
    });

    testWidgets("a test server's code is shown, and sent by a press",
        (tester) async {
      final server = Server()..devCode = '424242';
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      expect(typed(tester), '424242');
      expect(server.count('POST /v1/auth/otp/verify'), 0);
      await press(tester, said('continue'));
      await settle(tester, 6);
      expect(app.done, hasLength(1));
    });

    testWidgets('the warning not to tell it is always there', (tester) async {
      final app = await openSignIn(tester, size: const Size(320, 568), textSize: 1.5);
      await toCode(app);
      keyboard(tester, 260);
      await settle(tester);
      expect(find.text(said('arrival.code.secret')), findsOneWidget);
    });
  });

  group('the invitation', () {
    Server invited() => Server()
      ..newcomer = true
      ..invitation = true;

    testWidgets('keeps the code of the letter, the phone, and whoever invited',
        (tester) async {
      final server = invited()
        ..invitedBy = const PublicUser(id: 'z', displayName: 'Зарина');
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      await writeCode(app);
      expect(find.text(said('arrival.invite.title')), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'ABCD2345');
      await press(tester, said('arrival.invite.submit'));
      final checked = server.bodies('POST /v1/auth/otp/verify');
      expect(checked, hasLength(2));
      expect(checked[1]['code'], checked[0]['code']);
      expect((checked[1]['device'] as Map)['device_id'],
          (checked[0]['device'] as Map)['device_id']);
      expect(checked[1]['invite_code'], 'ABCD2345');

      // A new account: its name, and then the app.
      await tester.enterText(find.byType(TextField), 'Некруз');
      await press(tester, said('arrival.name.submit'));
      expect(app.done.single.newcomer, isTrue);
      expect(app.done.single.invitedBy?.displayName, 'Зарина');
    });

    testWidgets('Cyrillic letters that look like Latin ones become those',
        (tester) async {
      final server = invited();
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      await writeCode(app);
      // а в е к, a space, м н, a dash, р с
      await tester.enterText(
          find.byType(TextField), '\u0430\u0432\u0435\u043a \u043c\u043d-\u0440\u0441');
      await settle(tester);
      expect(typed(tester), 'ABEKMHPC');
      await press(tester, said('arrival.invite.submit'));
      expect(server.bodies('POST /v1/auth/otp/verify').last['invite_code'],
          'ABEKMHPC');
    });

    testWidgets('what cannot be one is said before the server is asked',
        (tester) async {
      final server = invited();
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      await writeCode(app);
      await press(tester, said('arrival.invite.submit'));
      expect(find.text(said('arrival.invite.error.empty')), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'AB');
      await press(tester, said('arrival.invite.submit'));
      expect(find.text(said('arrival.invite.error.short')), findsOneWidget);
      // A letter no code has is said as it is typed.
      await tester.enterText(find.byType(TextField), 'ABO');
      await settle(tester);
      expect(find.text(said('arrival.invite.error.chars')), findsOneWidget);
      expect(server.count('POST /v1/auth/otp/verify'), 1);
    });

    testWidgets('when the code of the letter has run out, a new one is the way on',
        (tester) async {
      final server = invited()..resendAfter = 0;
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      await writeCode(app);
      server.refuseVerify =
          refusal('unauthorized', 'code expired', status: 401);
      await tester.enterText(find.byType(TextField), 'ABCD2345');
      await press(tester, said('arrival.invite.submit'));
      expect(find.text(said('arrival.code.error.expired')), findsOneWidget);
      expect(button(said('arrival.code.again')), findsOneWidget);
    });
  });

  group('the name', () {
    Future<Opened> toName(WidgetTester tester, Server server) async {
      final app = await openSignIn(tester, server: server..newcomer = true);
      await toCode(app, email: 'new@example.tj');
      await writeCode(app);
      expect(find.text(said('arrival.name.title')), findsOneWidget);
      return app;
    }

    testWidgets('is asked once, and Back does not leave it half done',
        (tester) async {
      final app = await toName(tester, Server());
      expect(find.byIcon(SakinaIcons.back), findsNothing);
      await press(tester, said('arrival.name.submit'));
      expect(find.text(said('arrival.name.error.empty')), findsOneWidget);
      expect(app.done, isEmpty);

      await tester.enterText(find.byType(TextField), '  Некруз  ');
      await press(tester, said('arrival.name.submit'));
      expect(app.server.bodies('PATCH /v1/me').single['display_name'], 'Некруз');
      expect(app.done, hasLength(1));
    });

    testWidgets('is asked again when the app was closed at the question',
        (tester) async {
      final server = Server()..invitedBy = const PublicUser(id: 'z', displayName: 'Зарина');
      final app = await toName(tester, server);
      // The phone's own Back leaves the app there, and it is started again.
      await phoneBack(tester);
      expect(app.done, isEmpty);
      final again = await startAgain(app);
      expect(find.text(said('arrival.name.title')), findsOneWidget);
      expect(find.byType(LanguagePage), findsNothing);

      await tester.enterText(find.byType(TextField), 'Некруз');
      await press(tester, said('arrival.name.submit'));
      expect(server.bodies('PATCH /v1/me').single['display_name'], 'Некруз');
      final done = again.done.single;
      expect((done.newcomer, done.invitedBy?.id), (true, 'z'));

      // And once it is said, it is not asked again.
      expect(again.session.nameless, isNull);
    });

    testWidgets('and somebody who never got as far is asked at the next sign-in',
        (tester) async {
      final server = Server()..name = '';
      final app = await openSignIn(tester, server: server);
      await toCode(app);
      await writeCode(app);
      expect(find.text(said('arrival.name.title')), findsOneWidget);
      expect(app.done, isEmpty);
      await tester.enterText(find.byType(TextField), 'Некруз');
      await press(tester, said('arrival.name.submit'));
      expect(app.done.single.newcomer, isFalse);
    });

    testWidgets('a sign-in that ended meanwhile begins again with the address',
        (tester) async {
      final server = Server();
      final app = await toName(tester, server);
      server.refuseName = refusal('unauthorized', 'this sign-in is over', status: 401);
      final again = await startAgain(app);
      await tester.enterText(find.byType(TextField), 'Некруз');
      await press(tester, said('arrival.name.submit'));
      await settle(tester);
      expect(find.text(said('arrival.address.title')), findsOneWidget);
      expect(again.session.isAuthenticated, isFalse);
      expect(again.session.nameless, isNull);
    });

    testWidgets('a name the server refuses is said under the box', (tester) async {
      final app = await toName(
          tester,
          Server()
            ..refuseName = refusal('bad_request', 'this name cannot be used'));
      await tester.enterText(find.byType(TextField), 'Sakina');
      await press(tester, said('arrival.name.submit'));
      expect(find.text(said('app.problem_name_refused')), findsOneWidget);
      expect(app.done, isEmpty);
    });

    testWidgets('a photo is never a reason to be stopped here', (tester) async {
      final file = (await tester.runAsync(picture8))!;
      addTearDown(() => file.parent.deleteSync(recursive: true));
      phoneGives(tester, file.path);
      final app = await toName(tester, Server());
      await pickPhoto(tester, said);

      // The phone could not make a picture of it: its sentence, and the name
      // alone goes on at the next press.
      Future<void> save() async {
        await tester.tap(find.text(said('arrival.name.submit')));
        for (var i = 0; i < 20; i += 1) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await tester.enterText(find.byType(TextField), 'Некруз');
      await save();
      expect(find.text(said('arrival.name.error.photo')), findsOneWidget);
      expect(app.done, isEmpty);
      await save();
      expect(app.done, hasLength(1));
    });

    testWidgets('a photo the server will not take does not stop anybody',
        (tester) async {
      final file = (await tester.runAsync(picture8))!;
      addTearDown(() => file.parent.deleteSync(recursive: true));
      phoneGives(tester, file.path);
      final app = await toName(tester, Server());
      // A phone that can prepare a picture; the server has no place for one.
      const phone = MethodChannel('sakina/phone');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(phone,
          (call) async => call.method == 'cleanJpeg' ? file.readAsBytesSync() : null);
      await pickPhoto(tester, said);

      await tester.enterText(find.byType(TextField), 'Некруз');
      await tester.tap(find.text(said('arrival.name.submit')));
      for (var i = 0; i < 20; i += 1) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(app.server.count('PATCH /v1/me'), 1);
      expect(app.done, hasLength(1));
    });
  });

  testWidgets('with the keyboard only', (tester) async {
    final server = Server()
      ..newcomer = true
      ..invitation = true;
    final app = await openSignIn(tester, server: server, language: null);
    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await settle(tester);
    }

    Future<void> enter(TextInputAction action) async {
      await tester.testTextInput.receiveAction(action);
      await settle(tester, 12);
    }

    // The language: round with Tab until it goes on.
    await key(LogicalKeyboardKey.tab);
    await key(LogicalKeyboardKey.enter);
    expect(find.text(said('arrival.address.title')), findsOneWidget);
    // Each next page has the cursor in its box.
    tester.testTextInput.enterText('new@example.tj');
    await enter(TextInputAction.send);
    tester.testTextInput.enterText('123456');
    await settle(tester, 12);
    tester.testTextInput.enterText('ABCD2345');
    await enter(TextInputAction.go);
    tester.testTextInput.enterText('Некруз');
    await enter(TextInputAction.done);
    expect(app.done, hasLength(1));
  });

  testWidgets('by screen reader only', (tester) async {
    final handle = tester.ensureSemantics();
    final server = Server()
      ..newcomer = true
      ..invitation = true;
    final app = await openSignIn(tester, server: server, language: null);
    Future<void> act(SemanticsAction action, FinderBase<SemanticsNode> at,
        [Object? with_]) async {
      final node = at.evaluate().single;
      tester.binding.performSemanticsAction(SemanticsActionEvent(
        type: action,
        viewId: tester.view.viewId,
        nodeId: node.id,
        arguments: with_,
      ));
      await settle(tester, 12);
    }

    Future<void> tap(String label) => act(SemanticsAction.tap,
        find.semantics.byPredicate((node) =>
            node.label == label &&
            node.getSemanticsData().hasAction(SemanticsAction.tap)));

    Future<void> write(String words_) => act(
        SemanticsAction.setText,
        find.semantics.byPredicate(
            (node) => node.getSemanticsData().hasAction(SemanticsAction.setText)),
        words_);

    await tap('Русский');
    await write('new@example.tj');
    await tap(said('arrival.address.submit'));
    await write('123456');
    await write('ABCD2345');
    await tap(said('arrival.invite.submit'));
    await write('Некруз');
    await tap(said('arrival.name.submit'));
    expect(app.done, hasLength(1));
    handle.dispose();
  });

  testWidgets('a code whose first answer was lost is not called an old one',
      (tester) async {
    final server = Server()
      ..refuseVerify = refusal(
          'unauthorized', 'no pending code for this address',
          status: 401);
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    await writeCode(app);
    expect(find.text(said('app.problem_code_gone')), findsOneWidget);
    expect(find.text(said('arrival.code.error.expired')), findsNothing);
  });

  testWidgets('a code on its way already, after an answer that was lost',
      (tester) async {
    final server = Server()..offline = true;
    final app = await openSignIn(tester, server: server);
    await toCode(app);
    expect(find.text(said('arrival.address.offline')), findsOneWidget);

    server
      ..offline = false
      ..refuseRequest = refusal('rate_limited', 'a code was already sent',
          status: 429, more: {'retry_after': 45});
    await press(tester, said('arrival.address.waiting'));
    expect(find.text(said('arrival.code.sent')), findsOneWidget);
    expect(find.bySemanticsLabel('nozanin@example.tj'), findsWidgets);
    // The wait is said once.
    expect(find.textContaining('0:4'), findsOneWidget);
  });
}
