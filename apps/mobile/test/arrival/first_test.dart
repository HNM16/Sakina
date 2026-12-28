// The first list, the chats on their way back, and the question about alerts.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/alerts.dart';
import 'package:sakina/src/media_service.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/icons.dart';
import 'package:sakina/src/ui/pages.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/chats/first/alerts_question.dart';
import 'package:sakina/src/ui/sections/chats/first/first_list.dart';
import 'package:sakina/src/ui/sections/chats/first/restoring_list.dart';
import 'package:sakina/src/ui/sections/chats/people/new_chat_page.dart';
import 'package:sakina/src/ui/sections/section.dart';
import 'package:sakina/src/ui/skeletons.dart';

import '../bench.dart';
import 'support.dart' show words;

/// Keeps what was asked to be opened, and opens nothing.
class _Pages extends SakinaPages {
  final opened = <String>[];

  Future<void> _note(String what) async => opened.add(what);

  @override
  Future<void> chat(BuildContext context, SectionScope scope, String chatId,
          {int? seq, bool searching = false, bool fresh = false, PickedMedia? arrived}) =>
      _note('chat $chatId');

  @override
  Future<void> newChat(BuildContext context, SectionScope scope,
          {bool find = false, String words = ''}) =>
      _note(find ? 'newChat, to find' : 'newChat');

  @override
  Future<void> scan(BuildContext context, SectionScope scope) => _note('scan');

  @override
  final ValueNotifier<bool> scans = ValueNotifier(true);

  @override
  Future<void> invite(BuildContext context, SectionScope scope) => _note('invite');

  @override
  Future<void> person(BuildContext context, SectionScope scope, String personId,
          {String? roomId}) =>
      _note('person');

  @override
  Future<void> room(BuildContext context, SectionScope scope, String chatId) =>
      _note('room');

  @override
  Future<void> channel(BuildContext context, SectionScope scope, ChannelCard card) =>
      _note('channel');

  @override
  Future<void> myCode(BuildContext context, SectionScope scope) => _note('myCode');

  @override
  Future<void> devices(BuildContext context, SectionScope scope) => _note('devices');

  @override
  Future<void> search(BuildContext context, SectionScope scope, {String? chatId}) =>
      _note('search');
}

SectionScope _with(SectionScope scope, SakinaPages pages) => SectionScope(
      repository: scope.repository,
      media: scope.media,
      photos: scope.photos,
      pages: pages,
      tab: scope.tab,
      settings: scope.settings,
      network: scope.network,
      use: scope.use,
      alerts: scope.alerts,
      voices: scope.voices,
      deviceId: scope.deviceId,
      selfName: scope.selfName,
      selfEmail: scope.selfEmail,
      language: scope.language,
      onLanguageChanged: scope.onLanguageChanged,
      themeId: scope.themeId,
      onThemeChanged: scope.onThemeChanged,
      textSize: scope.textSize,
      onTextSizeChanged: scope.onTextSizeChanged,
      onSignOut: scope.onSignOut,
    );

/// A phone that can ring and has not asked yet, or is as [at] says.
class _Alerts extends NoAlerts {
  _Alerts([this.at = AlertsState.notAsked]);

  final AlertsState at;

  /// How often the phone's own question was shown.
  int asked = 0;

  @override
  AlertsState get state => at;

  @override
  Future<AlertsState> ask() async {
    asked += 1;
    return AlertsState.on;
  }
}

void main() {
  final ru = words('ru');
  // The chats under the page show a first list of their own.
  Finder button(String key) =>
      find.widgetWithText(SakinaPress, ru.t(key), skipOffstage: false).last;

  group('the first list', () {
    testWidgets('leads to a person, to a code and to an invitation, and to whoever invited',
        (tester) async {
      final bench = await Bench.open(tester, newcomer: true);
      final pages = _Pages();
      await bench.show(FirstList(scope: _with(bench.scope, pages)));
      final inviter = bench.scope.repository.account.invitedBy!;

      expect(find.text(ru.t('arrival.first.inviter')), findsOneWidget);
      // With somebody already there, "start with..." would start over.
      expect(find.text(ru.t('arrival.first.body')), findsNothing);
      await tester.tap(button('arrival.first.find'));
      await tester.tap(find.text(ru.t('people.new.scan')));
      await tester.tap(find.text(ru.t('people.new.invite')));
      await bench.wait(const Duration(milliseconds: 500));
      expect(pages.opened, ['newChat, to find', 'scan', 'invite']);

      await tester.tap(find.text(inviter.displayName));
      await bench.wait(const Duration(seconds: 2));
      final chat = bench.scope.repository.people.chatWithKnown(inviter.id);
      expect(chat, isNotNull);
      expect(pages.opened.last, 'chat ${chat!.id}');
      await bench.close();
    });

    testWidgets('every way on it is reached with the keyboard alone', (tester) async {
      final bench = await Bench.open(tester, newcomer: true);
      final pages = _Pages();
      await bench.show(FirstList(scope: _with(bench.scope, pages)));
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final at = FocusManager.instance.primaryFocus?.context;
        // Not the arrow back, which only the bench puts there.
        if (at == null || at.findAncestorWidgetOfExactType<SakinaIconButton>() != null) {
          continue;
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await bench.wait(const Duration(seconds: 1));
      }
      expect(
        pages.opened.map((what) => what.split(' ').first).toSet(),
        {'newChat,', 'chat', 'scan', 'invite'},
      );
      await bench.close();
    });

    testWidgets('offers no camera where the phone cannot read a code', (tester) async {
      final bench = await Bench.open(tester, newcomer: true);
      final pages = _Pages();
      await bench.show(FirstList(scope: _with(bench.scope, pages)));
      final scan = find.text(ru.t('people.new.scan'));
      expect(scan, findsOneWidget);
      pages.scans.value = false;
      await tester.pump();
      expect(scan, findsNothing);
      expect(find.text(ru.t('people.new.invite')), findsOneWidget);
      await bench.close();
    });

    testWidgets('is as it was drawn: a quiet field, and a row as high as a chat',
        (tester) async {
      final bench = await Bench.open(tester, newcomer: true);
      await bench.show(FirstList(scope: bench.scope));
      final inviter = bench.scope.repository.account.invitedBy!;
      final palette = SakinaPalette.of(tester.element(find.byType(FirstList).last));

      final field = button('arrival.first.find');
      expect(tester.widget<SakinaPress>(field).ground, palette.field);
      expect(tester.getSize(field).height, 48);
      final words = tester.widget<Text>(find.text(ru.t('arrival.first.find')).last);
      expect(words.style!.color, palette.ink2);
      expect(words.style!.fontSize, SakinaType.body.fontSize);

      final row = find.widgetWithText(SakinaRow, inviter.displayName).last;
      expect(tester.getSize(row).height, 72);
      final sub = tester.widget<Text>(find.text(ru.t('arrival.first.inviter')).last);
      expect(sub.style!.fontSize, SakinaType.body.fontSize);
      await bench.close();
    });

    testWidgets('what looks like a field opens the page with the keyboard up',
        (tester) async {
      final bench = await Bench.open(tester, newcomer: true);
      await bench.show(FirstList(scope: bench.scope));
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.tap(button('arrival.first.find'));
      await bench.wait(const Duration(seconds: 1));
      expect(find.byType(NewChatPage), findsOneWidget);
      expect(tester.testTextInput.isVisible, isTrue);
      await bench.close();
    });

    testWidgets('says what to start with where nobody invited', (tester) async {
      final bench = await Bench.open(tester);
      await bench.show(FirstList(scope: bench.scope));

      expect(find.text(ru.t('arrival.first.inviter')), findsNothing);
      expect(find.text(ru.t('arrival.first.body')), findsOneWidget);
      await bench.close();
    });

    testWidgets('without a connection only the invitation can be opened',
        (tester) async {
      final bench = await Bench.open(tester, newcomer: true);
      final pages = _Pages();
      await bench.show(FirstList(scope: _with(bench.scope, pages)));
      final inviter = bench.scope.repository.account.invitedBy!;
      await bench.offline(true);

      expect(find.text(ru.t('arrival.first.offline')), findsOneWidget);
      expect(tester.widget<SakinaPress>(button('arrival.first.find')).enabled, isFalse);
      await tester.tap(button('arrival.first.find'), warnIfMissed: false);
      await tester.tap(find.text(ru.t('people.new.scan')), warnIfMissed: false);
      await tester.tap(find.text(inviter.displayName), warnIfMissed: false);
      await bench.wait(const Duration(seconds: 1));
      expect(pages.opened, isEmpty);
      await tester.tap(find.text(ru.t('people.new.invite')));
      await bench.wait(const Duration(milliseconds: 500));
      expect(pages.opened, ['invite']);
      pages.opened.clear();

      await bench.offline(false);
      await bench.wait(const Duration(seconds: 5));
      expect(find.text(ru.t('arrival.first.offline')), findsNothing);
      await tester.tap(button('arrival.first.find'));
      await bench.wait(const Duration(milliseconds: 500));
      expect(pages.opened, ['newChat, to find']);
      await bench.close();
    });
  });

  group('the chats on their way back', () {
    testWidgets('the shapes of the chats stand where the chats will', (tester) async {
      final empty = await Bench.open(tester, newcomer: true);
      await empty.show(RestoringList(scope: empty.scope));
      expect(find.text(ru.t('arrival.restoring.title')), findsOneWidget);
      expect(find.text(ru.t('arrival.restoring.note')), findsOneWidget);
      // As large as the rows that come, so that nothing jumps when they do.
      final shapes = find.byType(ChatListSkeleton);
      expect(tester.widget<ChatListSkeleton>(shapes).rows, 8);
      final note = tester.getRect(find.text(ru.t('arrival.restoring.note')));
      expect(tester.getSize(shapes).height, 8 * 72);
      final title = tester.getRect(find.text(ru.t('kit.tab.chats')).first);
      expect(tester.getTopLeft(shapes).dy, inInclusiveRange(title.bottom, title.bottom + 40));
      // What is said about them is at the foot, and moves none of them.
      expect(note.top, greaterThan(tester.getRect(shapes).top + 6 * 72));
      await empty.close();
    });

    testWidgets('without a connection it says so', (tester) async {
      final bench = await Bench.open(tester, newcomer: true);
      await bench.show(RestoringList(scope: bench.scope));
      expect(find.text(ru.t('arrival.restoring.offline')), findsNothing);

      await bench.offline(true);
      expect(find.text(ru.t('arrival.restoring.offline')), findsOneWidget);
      await bench.close();
    });
  });

  group('the question about alerts', () {
    late SectionScope scope;
    late BuildContext page;
    final writing = TextEditingController();

    /// A page with a field, as a chat has one.
    Future<Bench> open(WidgetTester tester, SakinaAlerts alerts) async {
      writing.clear();
      final bench = await Bench.open(tester, alerts: alerts);
      scope = bench.scope;
      await bench.show(Scaffold(
        body: Builder(builder: (context) {
          page = context;
          return Center(child: TextField(controller: writing));
        }),
      ));
      return bench;
    }

    /// As the conversation calls it, after a message has gone.
    Future<void> sent(Bench bench) async {
      askAboutAlerts(page, scope, name: 'Нозанин Шарипова').ignore();
      await bench.wait(const Duration(seconds: 2));
    }

    final question =
        find.text(ru.t('arrival.notifications.title', {'name': 'Нозанин'}));

    testWidgets('comes once, and the phone asks only after a yes', (tester) async {
      final alerts = _Alerts();
      final bench = await open(tester, alerts);
      await sent(bench);

      expect(question, findsOneWidget);
      expect(find.text(ru.t('arrival.notifications.body')), findsOneWidget);
      // It is answered with one of its two buttons, and has no cross.
      expect(find.byIcon(SakinaIcons.close), findsNothing);
      expect(alerts.asked, 0);
      await tester.tap(button('arrival.notifications.allow'));
      await bench.wait(const Duration(seconds: 1));
      expect(alerts.asked, 1);
      expect(question, findsNothing);

      await sent(bench);
      expect(question, findsNothing);
      await bench.close();
    });

    testWidgets('after "not now" the phone is not asked, and it does not come again',
        (tester) async {
      final alerts = _Alerts();
      final bench = await open(tester, alerts);
      await sent(bench);
      await tester.tap(button('arrival.notifications.later'));
      await bench.wait(const Duration(seconds: 1));
      expect(alerts.asked, 0);
      expect(scope.settings.askedAboutAlerts, isTrue);

      await sent(bench);
      expect(question, findsNothing);
      await bench.close();
    });

    testWidgets('waits while the next message is being written', (tester) async {
      final bench = await open(tester, _Alerts());
      askAboutAlerts(page, scope, name: 'Нозанин').ignore();
      await bench.wait(const Duration(milliseconds: 200));
      writing.text = 'ва боз';
      await bench.wait(const Duration(seconds: 2));
      expect(question, findsNothing);
      // Not asked, so it comes after a later message.
      expect(scope.settings.askedAboutAlerts, isFalse);

      writing.clear();
      await sent(bench);
      expect(question, findsOneWidget);
      await bench.close();
    });

    testWidgets('does not come over something else that is open', (tester) async {
      final bench = await open(tester, _Alerts());
      showDialog<void>(
        context: page,
        builder: (_) => const Dialog(child: Text('open')),
      ).ignore();
      await bench.wait(const Duration(seconds: 1));
      await sent(bench);
      expect(question, findsNothing);
      expect(scope.settings.askedAboutAlerts, isFalse);
      await bench.close();
    });

    for (final state in [AlertsState.on, AlertsState.denied, AlertsState.unavailable]) {
      testWidgets('does not come where alerts are ${state.name}', (tester) async {
        final alerts = _Alerts(state);
        final bench = await open(tester, alerts);
        await sent(bench);
        expect(question, findsNothing);
        expect(alerts.asked, 0);
        await bench.close();
      });
    }
  });
}
