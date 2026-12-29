/// The two messages of Оила that have not left the phone.
///
/// A server does not hold these, so they are put where the app keeps such
/// messages itself: in its own store, once after each sign-in. The one still on
/// its way is sent at every connection and never answered; the one that did not
/// go waits until somebody sends it again.
library;

import '../local_store.dart';
import '../models.dart';
import 'demo_world.dart';

Future<void> seedUnsent(String databaseName, DateTime now) async {
  // The same open database as the app's own, so it is not closed here.
  final store = await LocalStore.open(name: databaseName);
  final clock = DemoClock(now);
  for (final (message, state) in [
    (demoWaiting, MessageState.pending),
    (demoFailed, MessageState.failed),
  ]) {
    await store.putOutgoing(Message(
      clientId: message.clientId,
      chatId: demoChatIds['oila']!,
      senderId: demoMe,
      payload: {'type': 'text', 'text': message.text},
      createdAt: DateTime.fromMillisecondsSinceEpoch(
          clock.today(message.time.$1, message.time.$2)),
      state: state,
    ));
  }
}
