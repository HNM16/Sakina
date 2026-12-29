import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/sections/profile/you/username_page.dart';

import 'support.dart';

final _field = field(prefix: '@');

/// Whether Save can be pressed.
bool _canSave(WidgetTester tester) =>
    tester
        .widget<SakinaButton>(find.descendant(
            of: find.byType(UsernamePage), matching: find.byType(SakinaButton)))
        .onPressed !=
    null;

Future<(Bench, Asking)> _open(WidgetTester tester) async {
  final bench = await Bench.open(tester);
  await bench.done(bench.scope.repository.account.loadMe());
  final asking = Asking(bench.scope.repository);
  await bench.show(
      UsernamePage(scope: scopeLike(bench.scope, repository: asking)));
  return (bench, asking);
}

Future<void> _type(Bench bench, String text,
    [Duration then = const Duration(seconds: 2)]) async {
  await bench.tester.enterText(_field, text);
  await bench.wait(then);
}

String? _me(Bench bench) => bench.scope.repository.account.me?.user.username;

void main() {
  testWidgets('one question when the typing pauses, and none for one\'s own',
      (tester) async {
    final (bench, asking) = await _open(tester);
    expect(written(tester, _field), 'nekruz_r');
    expect(find.text(ru.t('you.username.rule')), findsOneWidget);
    expect(find.text(ru.t('you.username.foot')), findsOneWidget);
    expect(_canSave(tester), isFalse);

    for (final part in ['nekru', 'nekruz', 'nekruz_', 'nekruz_n']) {
      await _type(bench, part, const Duration(milliseconds: 300));
    }
    expect(find.text(ru.t('you.username.checking')), findsOneWidget);
    expect(asking.asked, isEmpty);
    await bench.wait(const Duration(seconds: 2));
    expect(asking.asked, ['nekruz_n']);
    expect(find.text(ru.t('you.username.free', {'name': 'nekruz_n'})),
        findsOneWidget);
    expect(_canSave(tester), isTrue);

    // The cursor moves, nothing is asked again.
    await tester.tap(_field);
    await bench.wait(const Duration(seconds: 2));
    expect(asking.asked, ['nekruz_n']);

    await _type(bench, 'nekruz_r');
    expect(asking.asked, ['nekruz_n']);
    expect(find.text(ru.t('you.username.rule')), findsOneWidget);
    expect(_canSave(tester), isFalse);
    await bench.close();
  });

  testWidgets('says what is wrong with a name without asking', (tester) async {
    final (bench, asking) = await _open(tester);

    await _type(bench, 'ab', const Duration(milliseconds: 500));
    expect(find.text(ru.t('you.username.short')), findsNothing,
        reason: 'not while the name is being typed');
    await bench.wait(const Duration(milliseconds: 500));
    expect(find.text(ru.t('you.username.short')), findsOneWidget);

    await _type(bench, 'ном_');
    expect(find.text(ru.t('you.username.letters')), findsOneWidget);
    await _type(bench, '1nekruz');
    expect(find.text(ru.t('you.username.start')), findsOneWidget);
    // Capitals become small letters.
    await _type(bench, 'NeKruz_K');
    expect(written(tester, _field), 'nekruz_k');
    expect(asking.asked, ['nekruz_k']);
    await bench.close();
  });

  testWidgets('a screen reader hears what the field is for, empty or not',
      (tester) async {
    final hears = tester.ensureSemantics();
    final (bench, _) = await _open(tester);
    for (final name in ['nekruz_r', '']) {
      await _type(bench, name);
      final said = tester.getSemantics(_field);
      expect(said.label, ru.t('you.username'));
      expect(said.value, name);
    }
    hears.dispose();
    await bench.close();
  });

  testWidgets('a taken name is said, with one to try', (tester) async {
    final (bench, _) = await _open(tester);
    await _type(bench, 'umed_k');
    expect(
      find.text(ru.t('you.username.taken',
          {'name': 'umed_k', 'try': 'umed_k_khujand'})),
      findsOneWidget,
    );
    expect(_canSave(tester), isFalse);
    await bench.close();
  });

  testWidgets('without a network it says so, and asks when it is back',
      (tester) async {
    final (bench, asking) = await _open(tester);
    await bench.offline(true);
    await bench.wait(const Duration(seconds: 3));
    await _type(bench, 'nekruz_n');
    expect(find.text(ru.t('you.username.offline')), findsOneWidget);
    expect(_canSave(tester), isFalse);
    expect(asking.asked, isEmpty);

    await bench.offline(false);
    await bench.wait(const Duration(seconds: 8));
    expect(find.text(ru.t('you.username.free', {'name': 'nekruz_n'})),
        findsOneWidget);
    await bench.close();
  });

  testWidgets('saves, and undo sets the one before', (tester) async {
    final (bench, _) = await _open(tester);
    await _type(bench, 'nekruz_n');
    await tester.tap(find.byType(SakinaButton));
    await bench.wait(const Duration(seconds: 2));

    expect(_me(bench), 'nekruz_n');
    expect(find.byType(UsernamePage), findsNothing);
    expect(find.text(ru.t('you.username.saved', {'name': 'nekruz_n'})),
        findsOneWidget);

    await tester.tap(find.text(ru.t('kit.undo')));
    await bench.wait(const Duration(seconds: 2));
    expect(_me(bench), 'nekruz_r');
    await bench.close();
  });

  testWidgets('emptying the field gives the name up, and undo brings it back',
      (tester) async {
    final (bench, _) = await _open(tester);
    await _type(bench, '');
    expect(find.text(ru.t('you.username.empty')), findsOneWidget);
    expect(_canSave(tester), isTrue);
    await tester.tap(find.byType(SakinaButton));
    await bench.wait(const Duration(seconds: 2));
    expect(_me(bench), isNull);
    expect(find.text(ru.t('you.username.empty')), findsOneWidget);

    await tester.tap(find.text(ru.t('kit.undo')));
    await bench.wait(const Duration(seconds: 2));
    expect(_me(bench), 'nekruz_r');
    await bench.close();
  });

  testWidgets('a save that fails keeps the name in the field', (tester) async {
    final (bench, _) = await _open(tester);
    await _type(bench, 'nekruz_n');
    bench.server.offline = true;
    await tester.tap(find.byType(SakinaButton));
    await bench.wait(const Duration(seconds: 5));
    expect(find.byType(UsernamePage), findsOneWidget);
    expect(find.text(ru.t('app.problem_network')), findsOneWidget);
    expect(written(tester, _field), 'nekruz_n');
    expect(_me(bench), 'nekruz_r');
    await bench.close();
  });
}
