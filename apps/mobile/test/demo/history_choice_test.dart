/// The choice of what new members of a group see, against the demo's server.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/demo/demo_world.dart';

import 'demo_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a new group is closed to those who come later, and its owner opens it', () async {
    final server = demoServer();
    final api = await signedIn(server);
    final made = await api.createGroup(title: 'Сафар', memberIds: [demoPerson('ocha').id]);
    expect(made.newMembersSeeHistory, isFalse);
    expect((await api.updateChat(made.id, newMembersSeeHistory: true)).newMembersSeeHistory, isTrue);
    expect((await api.listChats()).singleWhere((c) => c.id == made.id).newMembersSeeHistory, isTrue);
    server.dispose();
  });

  test('an admin who is not the owner is refused', () async {
    final server = demoServer();
    final api = await signedIn(server);
    await expectLater(
      api.updateChat(demoChatIds['oila']!, newMembersSeeHistory: true),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 403)),
    );
    server.dispose();
  });
}
