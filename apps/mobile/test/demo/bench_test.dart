/// How a page is tried: every method of [Bench], once.
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/phone.dart';
import 'package:sakina/src/ui/face.dart';
import 'package:sakina/src/ui/page.dart';
import 'package:sakina/src/ui/row.dart';
import 'package:sakina/src/ui/sections/section.dart';

import '../bench.dart';

/// A page as they all are: it is given the scope and reads what the phone has.
class _People extends StatelessWidget {
  const _People({required this.scope});

  final SectionScope scope;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: scope.repository,
        builder: (context, _) => SakinaPage(
          title: SakinaTitle(L10n.of(context).t('kit.tab.chats')),
          slivers: [
            SliverList.list(
              children: [
                Text(scope.repository.line.name),
                for (final person in scope.repository.people.recent)
                  SakinaRow(
                    title: person.displayName,
                    face: SakinaFace.person(scope: scope, user: person),
                    onTap: () => Phone.share(person.username ?? ''),
                  ),
              ],
            ),
          ],
        ),
      );
}

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('a page at 320 in Tajik with text at 1.5 on ${platform.name}',
        (tester) async {
      final bench = await Bench.open(
        tester,
        language: 'tg',
        text: 1.5,
        size: const Size(320, 568),
        platform: platform,
        night: platform == TargetPlatform.iOS,
      );
      await bench.picture('bench-${platform.name}-shell');
      await bench.show(_People(scope: bench.scope));
      expect(find.text('Оча'), findsOneWidget);
      expect(find.text(LineState.fine.name), findsOneWidget);
      // The photos of the people come from the server too.
      await bench.wait(const Duration(seconds: 5));
      expect(tester.takeException(), isNull);
      await bench.picture('bench-${platform.name}-page');

      await tester.tap(find.text('Зарина Раҳимова'));
      await bench.wait(const Duration(milliseconds: 300));
      expect(bench.phone.last.method, 'share');

      await bench.offline(true);
      expect(find.text(LineState.noInternet.name), findsOneWidget);
      await bench.offline(false);
      expect(find.text(LineState.fine.name), findsOneWidget);

      // Something asked of the server in the middle of a test.
      final card = await bench.done(
        bench.scope.repository.people.load(demoPerson('zarina').id),
      );
      expect(card!.username, 'zarina_rah');
      await bench.close();
    });
  }

  testWidgets('somebody new has no name and no chats, and knows who invited them',
      (tester) async {
    final bench = await Bench.open(tester, newcomer: true);
    final repository = bench.scope.repository;
    expect(repository.chats, isEmpty);
    expect(repository.account.newcomer, isTrue);
    expect(repository.account.invitedBy!.displayName, 'Зарина Раҳимова');
    await bench.picture('bench-newcomer');

    final chat = await bench.done(
      repository.people.chatWith(repository.account.invitedBy!.id),
    );
    await bench.done(repository.openChat(chat.id));
    await bench.done(repository.sendText(chat.id, 'Салом'));
    await bench.wait(const Duration(seconds: 6));
    expect(repository.account.newcomer, isFalse);
    expect(repository.messagesFor(chat.id), hasLength(2), reason: 'she wrote back');
    await bench.close();
  });
}
