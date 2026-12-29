import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/sections/profile/you/edit_me_page.dart';
import 'package:sakina/src/ui/sections/profile/you/username_page.dart';

import 'support.dart';

final _name = field(label: ru.t('you.edit.name'));
final _about = field(label: ru.t('you.edit.about'));
final _save = find.widgetWithText(SakinaButton, ru.t('you.save'));

/// What is in the face at the top of the editor.
SakinaFace _face(WidgetTester tester) => tester.widget<SakinaFace>(find.descendant(
    of: find.byType(EditMePage), matching: find.byType(SakinaFace)));

Future<Bench> _open(WidgetTester tester) async {
  final bench = await Bench.open(tester);
  await openProfile(bench);
  await tester.tap(find.bySemanticsLabel(ru.t('you.profile.edit')));
  await bench.wait(const Duration(seconds: 1));
  return bench;
}

bool _closed() => find.byType(EditMePage).evaluate().isEmpty;

/// Chooses a photo of the gallery in the menu of the page.
Future<void> _choose(Bench bench, {String button = 'you.edit.pick'}) async {
  final file = (await bench.photo()).file.path;
  pickerGives(() => file);
  await bench.tester.tap(find.text(ru.t(button)));
  await bench.wait(const Duration(seconds: 1));
  await bench.tester.tap(find.text(ru.t('from_gallery')));
  await bench.wait(const Duration(seconds: 1));
}

void main() {
  testWidgets('saves the name and about, and goes back', (tester) async {
    final bench = await _open(tester);
    await tester.enterText(_name, 'Некруз');
    await tester.enterText(_about, 'Пекарь');
    await tester.tap(_save);
    await bench.wait(const Duration(seconds: 3));

    final me = bench.scope.repository.account.me!;
    expect(me.user.displayName, 'Некруз');
    expect(me.about, 'Пекарь');
    expect(find.byType(EditMePage), findsNothing);
    expect(find.text(ru.t('you.edit.unsaved')), findsNothing);
    await bench.close();
  });

  testWidgets('a photo is shown from its file at once, and goes up on save',
      (tester) async {
    final bench = await _open(tester);
    await _choose(bench);
    expect(_face(tester).file, isNotNull);
    expect(bench.scope.repository.account.me!.user.avatarKey, isNull);

    await tester.tap(_save);
    await until(bench, _closed);
    expect(bench.scope.repository.account.me!.user.avatarKey, isNotNull);
    await bench.close();
  });

  testWidgets('a photo can be taken away', (tester) async {
    final bench = await _open(tester);
    await _choose(bench);
    await tester.tap(_save);
    await until(bench, _closed);
    await tester.tap(find.bySemanticsLabel(ru.t('you.profile.edit')));
    await bench.wait(const Duration(seconds: 1));

    await tester.tap(find.text(ru.t('you.edit.remove')));
    await bench.wait(const Duration(milliseconds: 500));
    expect(_face(tester).photoKey, isNull);
    expect(find.text(ru.t('you.edit.remove')), findsNothing);
    // Not yet: only Save takes it from the server.
    expect(bench.scope.repository.account.me!.user.avatarKey, isNotNull);

    await tester.tap(_save);
    await until(bench, _closed);
    expect(bench.scope.repository.account.me!.user.avatarKey, isNull);
    await bench.close();
  });

  testWidgets('a save that fails keeps the name, about and photo as typed',
      (tester) async {
    final bench = await _open(tester);
    await _choose(bench);
    await tester.enterText(_name, 'Некруз Р.');
    await tester.enterText(_about, 'Пекарь');
    await bench.offline(true);
    await tester.tap(_save);
    await bench.wait(const Duration(seconds: 5));

    expect(find.byType(EditMePage), findsOneWidget);
    expect(find.text(ru.t('you.edit.failed')), findsOneWidget);
    expect(written(tester, _name), 'Некруз Р.');
    expect(written(tester, _about), 'Пекарь');
    expect(_face(tester).file, isNotNull);

    await bench.offline(false);
    await tester.tap(_save);
    await until(bench, _closed);
    final me = bench.scope.repository.account.me!;
    expect(me.user.displayName, 'Некруз Р.');
    expect(me.about, 'Пекарь');
    expect(me.user.avatarKey, isNotNull);
    await bench.close();
  });

  testWidgets('a name cannot be emptied', (tester) async {
    final bench = await _open(tester);
    await tester.enterText(_name, '   ');
    await tester.tap(_save);
    await bench.wait(const Duration(seconds: 1));
    expect(find.text(ru.t('you.edit.name_error')), findsOneWidget);
    expect(find.byType(EditMePage), findsOneWidget);
    expect(bench.scope.repository.account.me!.user.displayName,
        'Некруз Раҳимов');

    await tester.enterText(_name, 'Н');
    await bench.wait(const Duration(milliseconds: 500));
    expect(find.text(ru.t('you.edit.name_error')), findsNothing);
    await bench.close();
  });

  testWidgets('going back with changes says so, and can save them after all',
      (tester) async {
    final bench = await _open(tester);
    await tester.enterText(_about, 'Пекарь');
    await back(bench);

    expect(find.byType(EditMePage), findsNothing);
    expect(find.text(ru.t('you.edit.unsaved')), findsOneWidget);
    expect(bench.scope.repository.account.me!.about, isNot('Пекарь'));

    await tester.tap(find.text(ru.t('you.save')));
    await bench.wait(const Duration(seconds: 3));
    expect(bench.scope.repository.account.me!.about, 'Пекарь');
    await bench.close();
  });

  testWidgets('changes that could not be saved afterwards open again as typed',
      (tester) async {
    final bench = await _open(tester);
    await tester.enterText(_about, 'Пекарь');
    await bench.offline(true);
    await back(bench);
    await tester.tap(find.text(ru.t('you.save')));
    await bench.wait(const Duration(seconds: 5));

    expect(find.byType(EditMePage, skipOffstage: false), findsNothing);
    expect(written(tester, _about), 'Пекарь');
    expect(find.text(ru.t('you.edit.failed')), findsOneWidget);
    await bench.close();
  });

  testWidgets('going back without a change says nothing', (tester) async {
    final bench = await _open(tester);
    await back(bench);
    expect(find.text(ru.t('you.edit.unsaved')), findsNothing);
    await bench.close();
  });

  testWidgets('the @name is changed on its own page, and the address not at all',
      (tester) async {
    final bench = await _open(tester);
    expect(find.text('nekruz@example.com'), findsOneWidget);
    await tester.tap(find.text('nekruz@example.com'));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(EditMePage), findsOneWidget);
    expect(find.byType(UsernamePage), findsNothing);

    await tester.tap(find.text(ru.t('you.username')));
    await bench.wait(const Duration(seconds: 1));
    expect(find.byType(UsernamePage), findsOneWidget);
    await bench.close();
  });
}
