// The list of chats, the archive, search and forwarding, in every state.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart' show Arrival;
import 'package:sakina/src/chat_repository.dart' show LineState;
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/ui/sections/chats/list/archive_page.dart';
import 'package:sakina/src/ui/sections/chats/list/forward_sheet.dart';
import 'package:sakina/src/ui/sections/chats/list/search_page.dart';
import 'package:sakina/src/ui/shell.dart';

import '../../fakes.dart' show frame, scopeWith;
import '../../list/support.dart';
import '../../you/support.dart' show FakeCamera;
import 'phones.dart';

void main() {
  for (final phone in phones) {
    testWidgets('the list on ${phone.name}', (tester) async {
      FakeCamera();
      final bench = await openOn(tester, phone);
      final (:language, :size, :platform, :night, :text, name: _) = phone;
      Future<void> shoot(String state) async {
        await bench.wait(const Duration(seconds: 1));
        await look(bench, phone, state);
      }

      Future<void> back() async {
        tester.state<NavigatorState>(find.byType(Navigator).first)
            .popUntil((route) => route.isFirst);
        await bench.wait(const Duration(seconds: 1));
      }

      // What has been looked at is on the phone, and is among the recent.
      for (final key in ['brigada', 'zarina', 'mahalla', 'ocha', 'oila']) {
        await opened(bench, key);
      }
      await change(bench, 'sinf', archived: true);
      await change(bench, 'shahlo', archived: true);
      await draft(bench, 'mahalla', 'Ман ҳам меоям, соати чанд?');
      // Mother is typing.
      await bench.done(
        bench.scope.repository.sendText(chatId('ocha'), 'Салом, очаҷон'),
      );
      await bench.wait(const Duration(milliseconds: 600));
      await shoot('list.default');

      await intoView(bench, 'zarina');
      final gesture = await tester.startGesture(tester.getCenter(row('zarina')));
      await gesture.moveBy(const Offset(-30, 0));
      await gesture.moveBy(Offset(-size.width * .4, 0));
      await bench.wait(const Duration(milliseconds: 300));
      await look(bench, phone, 'list.swiped');
      await gesture.cancel();
      await bench.wait(const Duration(seconds: 1));

      await intoView(bench, 'brigada');
      await tester.longPress(row('brigada'));
      await shoot('list.row-menu');
      // Choose several.
      await tester.tap(find.text(
        L10n(Locale(language)).t('conversations.pick_more'),
        findRichText: true,
      ));
      await bench.wait(const Duration(seconds: 1));
      await intoView(bench, 'zarina');
      await tester.tap(row('zarina'));
      await shoot('list.selecting');
      await tester.binding.handlePopRoute();
      await bench.wait(const Duration(seconds: 1));

      await bench.offline(true);
      await shoot('list.offline');
      await bench.offline(false);

      await bench.show(ArchivePage(scope: bench.scope));
      await shoot('archive.default');
      await back();

      await bench.show(SearchPage(scope: bench.scope));
      await shoot('search.default');
      await tester.enterText(find.byType(TextField), 'бобо');
      await shoot('search.results');
      await tester.enterText(find.byType(TextField), 'самолёт');
      await shoot('search.none');
      await back();

      await bench.show(SearchPage(scope: bench.scope, chatId: chatId('oila')));
      await tester.enterText(find.byType(TextField), 'бобо');
      await shoot('search.here');
      await tester.enterText(find.byType(TextField), 'самолёт');
      await shoot('search.none-here');
      await back();

      final context = tester.element(page);
      final message = bench.scope.repository.chats
          .firstWhere((chat) => chat.id == chatId('mahalla'))
          .lastMessage!;
      forwardMessages(context, bench.scope, [message]).ignore();
      await shoot('forward.default');
      await tester.tap(find.text('Зарина Раҳимова').last);
      await shoot('forward.chosen');
      await back();

      await change(bench, 'sinf', archived: false);
      await change(bench, 'shahlo', archived: false);
      await bench.show(ArchivePage(scope: bench.scope));
      await shoot('archive.empty');
      await back();

      await bench.close();

      // What the trial server cannot be brought to: the list before there is
      // one, and with all of it put aside.
      for (final (state, repository) in [
        // Nobody invited whoever is signed in there.
        ('first.default', ListRepository(chats: [])),
        (
          'restoring.default',
          ListRepository(chats: [])
            ..loading = true
            ..arrived = const Arrival(),
        ),
        (
          'restoring.offline',
          ListRepository(chats: [])
            ..loading = true
            ..arrived = const Arrival()
            ..line = LineState.noInternet,
        ),
        ('list.loading', ListRepository(chats: [])..loading = true),
        ('list.load-failed', ListRepository(chats: [])..firstLoadFailed = true),
        (
          'list.all-aside',
          ListRepository(chats: [
            summary('a', archived: true, unread: 2),
            summary('b', archived: true),
          ]),
        ),
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        debugDisableShadows = false;
        await tester.pumpWidget(frame(
          SakinaShell(
            key: ValueKey(state),
            scope: scopeWith(repository: repository, language: language),
          ),
          language: language,
          textScale: text,
          platform: platform,
          brightness: night ? Brightness.dark : Brightness.light,
        ));
        await tester.pump(const Duration(seconds: 2));
        await look(bench, phone, state);
        await tester.pumpWidget(const SizedBox());
        debugDefaultTargetPlatformOverride = null;
        debugDisableShadows = true;
      }
    });
  }
}
