// Voice messages: every state of the row and of the bubble.
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/settings.dart';
import 'package:sakina/src/ui/button.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/chats/voice/voice_bubble.dart';

import '../../voice/support.dart';
import '../../write/support.dart' show shelf;
import 'phones.dart';

/// The voice of [seconds] that somebody else sent.
Future<Message> _theirs(Stage stage, int seconds) async {
  final repository = stage.bench.scope.repository;
  for (final chat in repository.chats) {
    await stage.bench.done(repository.openChat(chat.id));
    for (final message in repository.messagesFor(chat.id)) {
      if (message.isVoice &&
          message.senderId != repository.selfId &&
          message.durationMs == seconds * 1000) {
        return message;
      }
    }
  }
  throw StateError('no voice of $seconds s');
}

void main() {
  for (final phone in phones) {
    Future<Stage> open(WidgetTester tester) async {
      final stage = await Stage.open(
        tester,
        platform: phone.platform,
        size: phone.size,
        language: phone.language,
        night: phone.night,
        text: phone.text,
        show: false,
      );
      await stage.bench.show(
        ConversationPage(scope: stage.bench.scope, chatId: stage.chat),
      );
      return stage;
    }

    testWidgets('the row on ${phone.name}', (tester) async {
      final stage = await open(tester);
      Future<void> take(String state) => look(stage.bench, phone, 'voice.$state');
      // Something like speech, so that there are bars to look at.
      Future<void> speaks() async {
        for (var i = 0; i < 60; i++) {
          await stage.phone.say('level', {'peak': [.02, .1, .4, .7, .2, .05, .3, .9, .1][i % 9]});
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      final finger = await stage.press();
      await speaks();
      await tester.pump(const Duration(milliseconds: 1000));
      await take('held');
      await finger.moveBy(const Offset(-60, 0));
      await tester.pump();
      await take('held-sliding');
      await finger.moveBy(const Offset(60, -70));
      await tester.pump(const Duration(milliseconds: 500));
      await take('hands-free');
      await stage.phone.hears(0, const Duration(seconds: 4));
      await take('silent');
      await tester.tap(find.byWidgetPredicate(
        (w) => w is SakinaPress && w.label == stage.t('app.voice_stop'),
      ));
      await stage.bench.wait(const Duration(seconds: 1));
      await take('stopped');
      await tester.tap(stage.play);
      await stage.bench.wait(const Duration(milliseconds: 500));
      for (var ms = 100; ms <= 4000; ms += 100) {
        await stage.phone.say('position', {'id': stage.phone.played!['id'], 'ms': ms});
      }
      await tester.pump();
      await take('stopped-playing');
      await tester.tap(stage.delete);
      await stage.bench.wait(const Duration(seconds: 1));
      await take('thrown');
      await tester.tap(find.text(stage.t('app.voice_back')));
      await stage.bench.wait(const Duration(seconds: 1));
      await take('brought-back');
      await stage.close();
    });

    testWidgets('held and silent on ${phone.name}', (tester) async {
      final stage = await open(tester);
      final finger = await stage.press();
      await tester.pump(const Duration(seconds: 4));
      await look(stage.bench, phone, 'voice.held-silent');
      await finger.cancel();
      await stage.close();
    });

    testWidgets('refused on ${phone.name}', (tester) async {
      final stage = await open(tester);
      stage.phone
        ..permitted = false
        ..allows = false;
      final finger = await stage.press();
      await finger.up();
      await stage.bench.wait(const Duration(seconds: 1));
      await look(stage.bench, phone, 'voice.no-microphone');
      await stage.close();
    });

    testWidgets('the bubbles on ${phone.name}', (tester) async {
      final stage = await open(tester);
      final bench = stage.bench;
      final long = await _theirs(stage, 42);
      final short = await _theirs(stage, 18);
      // One of one's own that has arrived, then one that cannot go.
      Future<void> speaks() async {
        for (var i = 0; i < 24; i++) {
          await stage.phone.say('level', {'peak': [.02, .1, .4, .7, .2, .05, .3, .9][i % 8]});
        }
      }

      await stage.handsFree();
      await speaks();
      await tester.pump(const Duration(seconds: 3));
      await tester.tap(find.byWidgetPredicate(
        (w) => w is SakinaPress && w.label == stage.t('app.voice_stop'),
      ));
      await bench.wait(const Duration(seconds: 1));
      await tester.tap(stage.send);
      await bench.wait(const Duration(seconds: 6));
      final mine = stage.voices.single;
      // One on its way up, as a message that waits.
      final waiting = Message(
        clientId: 'waiting',
        chatId: stage.chat,
        senderId: bench.scope.repository.selfId,
        createdAt: mine.createdAt,
        state: MessageState.pending,
        payload: {...mine.payload, 'here': 'waiting', 'duration_ms': 7000}..remove('key'),
      );
      // As a message whose file the server no longer has.
      final gone = Message(
        clientId: 'gone',
        chatId: short.chatId,
        senderId: short.senderId,
        createdAt: short.createdAt,
        payload: {...short.payload, 'key': '${short.mediaKey}-gone', 'duration_ms': 5000},
      );
      await bench.done(bench.scope.settings.setAutoLoad(AutoLoad.nothing));
      bench.network.heard('mobile');
      await shelf(bench, [long, gone, short, mine, waiting]);
      await bench.wait(const Duration(seconds: 1));
      Finder button(Message message) => find.descendant(
            of: find.byWidgetPredicate(
              (w) => w is VoiceBubble && w.message.clientId == message.clientId,
            ),
            matching: find.byType(SakinaPress),
          );
      // The one that does not come.
      await tester.tap(button(gone));
      await bench.wait(const Duration(seconds: 3));
      // The long one comes and plays.
      await tester.tap(button(long));
      for (var i = 0; i < 80 && stage.phone.count('play') == 0; i++) {
        await bench.wait(const Duration(milliseconds: 100));
      }
      for (var ms = 100; ms <= 17000; ms += 100) {
        await stage.phone.say('position', {'id': stage.phone.played!['id'], 'ms': ms});
      }
      // And one is on its way.
      await tester.tap(button(short));
      await bench.wait(const Duration(milliseconds: 300));
      await look(bench, phone, 'voice.bubbles');
      await bench.wait(const Duration(seconds: 6));
      await stage.close();
    });
  }
}
