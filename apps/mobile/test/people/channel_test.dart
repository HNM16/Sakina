// A channel one is not in: subscribing, and what is said of it.
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/l10n_problems.dart';
import 'package:sakina/src/ui/motion_primitives.dart';
import 'package:sakina/src/ui/sections/chats/people/channel_page.dart';

import '../data/support.dart' show answer, refusal;
import '../fakes.dart' show loadFonts, words;
import 'page_support.dart';

const card = ChannelCard(
  id: 'k1',
  username: 'kitob_1',
  title: 'Китоб',
  description: 'Ҳар ҳафта як китоб.',
  memberCount: 37,
);

FakeServer world({bool refuses = false}) {
  final server = FakeServer();
  server.onRequest = (request) => switch ((request.method, request.url.path)) {
        ('GET', '/v1/names/kitob_1') => answer({
            'kind': 'channel',
            'chat': {'id': 'k1', 'username': 'kitob_1', 'title': 'Китоб', 'member_count': 37},
          }),
        ('POST', '/v1/chats/join') => refuses
            ? refusal(403, 'forbidden')
            : answer(room('k1', kind: 'channel', title: 'Китоб', count: 38, username: 'kitob_1')),
        ('DELETE', '/v1/chats/k1/members/me') => answer(const <String, Object>{}),
        _ => null,
      };
  return server;
}

void main() {
  final ru = words('ru');
  setUpAll(loadFonts);
  useTestDatabases();

  Future<Sheet> open(WidgetTester tester, FakeServer server) async {
    final page = await openPhone(tester, server);
    await page.open((scope) => ChannelPage(scope: scope, card: card));
    return page;
  }

  bool lit(WidgetTester tester) => tester.widget<LightPass>(find.byType(LightPass)).passed;

  dataTest('subscribing is shown once the server has taken it, and undone', (tester) async {
    final server = world();
    final page = await open(tester, server);
    expect(find.textContaining(ru.n('people.n.subscribers', 37)), findsOneWidget);
    expect(lit(tester), isFalse);
    await page.tap(find.text(ru.t('people.channel.join')));

    expect(lit(tester), isTrue);
    expect(find.text(ru.t('people.channel.join')), findsNothing);
    expect(find.text(ru.t('people.channel.joined_snack')), findsOneWidget);
    await page.tap(find.text(ru.t('people.channel.open')));
    expect(page.pages.asked, ['chat k1 fresh']);

    await page.tap(find.text(ru.t('kit.undo')));
    expect(server.asked('DELETE', '/v1/chats/k1/members/me'), hasLength(1));
    expect(find.text(ru.t('people.channel.join')), findsOneWidget);
    await page.close();
  });

  dataTest('with no network it says so, and the button stays', (tester) async {
    final server = world();
    final page = await open(tester, server);
    server.unreachable = true;
    await page.tap(find.text(ru.t('people.channel.join')));
    expect(find.text(ru.problem(const ApiException('network', ''))), findsOneWidget);
    expect(find.text(ru.t('people.channel.join')), findsOneWidget);
    await page.close();
  });

  dataTest('refused: said, and the button stays', (tester) async {
    final page = await open(tester, world(refuses: true));
    await page.tap(find.text(ru.t('people.channel.join')));
    expect(lit(tester), isFalse);
    expect(find.text(ru.t('people.channel.join')), findsOneWidget);
    expect(find.text(ru.t('people.channel.joined_snack')), findsNothing);
    expect(
      find.text(ru.problem(const ApiException('forbidden', '', status: 403))),
      findsOneWidget,
    );
    await page.close();
  });
}
