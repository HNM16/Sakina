// What can be done with the messages of a chat while its field is taken by a
// recording: one that is being made, and one that waits to be sent.
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/chats/swipe_to_reply.dart';

import '../voice/support.dart';

void main() {
  testWidgets('no message is pulled or pressed while something is recorded, and none '
      'is changed while a recording waits', (tester) async {
    final stage = await Stage.open(tester, show: false);
    final bench = stage.bench;
    await bench.done(bench.scope.repository.sendText(stage.chat, 'Соати ҳафт меоям'));
    await bench.wait(const Duration(seconds: 2));
    await bench.show(ConversationPage(scope: bench.scope, chatId: stage.chat));

    final mine = find.ancestor(
      of: find.textContaining('Соати ҳафт', findRichText: true),
      matching: find.byType(SakinaBubble),
    );
    final change = find.text(stage.t('conversations.edit'));
    final answer = find.text(stage.t('kit.reply'));
    bool pulls() => tester
        .widget<SwipeToReply>(find.ancestor(of: mine, matching: find.byType(SwipeToReply)))
        .enabled;
    Future<void> press() async {
      await tester.tap(mine);
      await bench.wait(const Duration(seconds: 1));
    }

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await bench.wait(const Duration(seconds: 1));
    }

    await press();
    expect(change, findsOneWidget);
    expect(answer, findsOneWidget);
    await back();
    expect(pulls(), isTrue);

    await stage.handsFree();
    expect(pulls(), isFalse);
    await press();
    expect(change, findsNothing);
    expect(answer, findsNothing);

    await tester.tap(stage.stop);
    await bench.wait(const Duration(seconds: 1));
    expect(pulls(), isTrue);
    await press();
    expect(change, findsNothing);
    expect(answer, findsOneWidget);
    await back();

    await tester.tap(stage.delete);
    await bench.wait(const Duration(seconds: 1));
    await press();
    expect(change, findsOneWidget);
    await back();
    await stage.close();
  });
}
