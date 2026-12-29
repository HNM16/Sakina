// A chat over the server of the trial app, in every state.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/demo/demo_world.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/sections/chats/conversation/conversation_page.dart';
import 'package:sakina/src/ui/sections/chats/conversation_list.dart';

import 'phones.dart';

String _id(String key) => demoChatIds[key]!;

Future<void> _open(Bench bench, String key, {int? seq}) => bench.show(
      ConversationPage(scope: bench.scope, chatId: _id(key), seq: seq),
    );

/// The same chat with other rights, as the server would tell it.
Future<void> _tell(Bench bench, String key, Map<String, Object?> what) async {
  final chat = bench.scope.repository.chats.firstWhere((chat) => chat.id == _id(key));
  await bench.done(bench.scope.repository.adopt(ChatSummary.fromRow({...chat.toRow(), ...what})));
  await bench.wait(const Duration(milliseconds: 200));
}

/// The two messages of the family that have not left the phone.
Future<void> _unsent(Bench bench) async {
  final repository = bench.scope.repository;
  bench.server.silent = true;
  for (final one in [demoWaiting, demoFailed]) {
    await bench.done(repository.sendPayload(
      _id('oila'),
      {'type': 'text', 'text': one.text},
      clientId: one.clientId,
    ));
  }
  await bench.done(repository.store.setUnsent(demoFailed.clientId, MessageState.failed));
  bench.server.silent = false;
}

/// Opens the menu of a message, going up to it where it is not on the screen.
Future<void> _menuOf(Bench bench, String words) async {
  // The words of it: what is beside them is not always the message.
  final said = find.textContaining(words, findRichText: true);
  for (var tries = 0; tries < 12; tries++) {
    if (said.evaluate().isNotEmpty && bench.tester.getCenter(said.last).dy > 150) break;
    await bench.tester.drag(find.byType(ConversationList), const Offset(0, 90));
    await bench.wait(const Duration(milliseconds: 200));
  }
  await bench.tester.longPress(said.last);
  await bench.wait(const Duration(seconds: 1));
}

Future<void> _delete(Bench bench) async {
  final word = L10n(bench.tester.platformDispatcher.locales.first).t('conversations.delete');
  final row = find.text(word);
  await bench.tester.ensureVisible(row);
  await bench.tester.tap(row);
  await bench.wait(const Duration(seconds: 1));
}

final Map<String, Future<void> Function(Bench bench)> _states = {
  'default': (bench) => _open(bench, 'ocha'),
  'group': (bench) async {
    await _unsent(bench);
    await _open(bench, 'oila');
  },
  'channel': (bench) => _open(bench, 'mahalla'),
  'new': (bench) async {
    final chat = await bench.done(bench.scope.repository.people.chatWith(demoPerson('madina').id));
    await bench.show(ConversationPage(scope: bench.scope, chatId: chat.id));
  },
  'loading': (bench) async {
    bench.server.silent = true;
    await _open(bench, 'ocha');
  },
  'offline': (bench) async {
    await _open(bench, 'ocha');
    await bench.offline(true);
    unawaited(bench.scope.repository.sendText(_id('ocha'), 'Расидам, ҳамааш хуб'));
    await bench.wait(const Duration(seconds: 1));
  },
  'failed': (bench) async {
    await bench.offline(true);
    await _open(bench, 'ocha');
  },
  'blocked': (bench) async {
    await bench.done(bench.scope.repository.people.block(demoPerson('umed').id));
    await _open(bench, 'umed');
  },
  'readonly': (bench) async {
    await _tell(bench, 'brigada', {'can_post': 0});
    await _open(bench, 'brigada');
    await bench.wait(const Duration(seconds: 5));
  },
  'removed': (bench) async {
    await _open(bench, 'brigada');
    await bench.wait(const Duration(seconds: 5));
    final repository = bench.scope.repository;
    await bench.done(repository.people.leave(_id('brigada')));
    await bench.wait(const Duration(seconds: 1));
  },
  'found': (bench) async {
    final id = _id('long');
    final repository = bench.scope.repository;
    final seq = repository.chats.firstWhere((chat) => chat.id == id).lastSeq - 1000;
    await _open(bench, 'long', seq: seq);
    // Until the page round it is here, and then as long as the tone stands.
    for (var tries = 0; tries < 40 && repository.messageAt(id, seq) == null; tries++) {
      await bench.wait(const Duration(milliseconds: 200));
    }
    await bench.wait(const Duration(milliseconds: 200));
  },
  'made-group': (bench) async {
    final made = await bench.done(
      bench.scope.repository.people.createGroup(
        title: 'Тӯи Мадина',
        people: [demoPerson('madina').id],
      ),
    );
    await bench.show(ConversationPage(scope: bench.scope, chatId: made.chat.id));
  },
  'link': (bench) async {
    await _open(bench, 'ocha');
    unawaited(bench.scope.repository.sendText(_id('ocha'), 'https://example.com/a'));
    await bench.wait(const Duration(seconds: 2));
    await bench.tester.tapOnText(find.textRange.ofSubstring('https://example.com/a'));
    await bench.wait(const Duration(seconds: 1));
  },
  'delete-mine': (bench) async {
    await _open(bench, 'oila');
    await _menuOf(bench, 'То 5 аз кор');
    await _delete(bench);
  },
  'delete-theirs': (bench) async {
    await _open(bench, 'oila');
    await _menuOf(bench, 'Соати 7, бо вақти');
    await _delete(bench);
  },
  'deleted-failed': (bench) async {
    await _unsent(bench);
    await _open(bench, 'oila');
    await _menuOf(bench, 'Ба бобо гӯед');
    await _delete(bench);
  },
  'replying': (bench) async {
    await _open(bench, 'oila');
    await _menuOf(bench, 'Соати 7, бо вақти');
    await bench.tester.tap(find.text(L10n(bench.tester.platformDispatcher.locales.first).t('kit.reply')));
    await bench.wait(const Duration(seconds: 1));
  },
  'changing': (bench) async {
    await _open(bench, 'oila');
    await _menuOf(bench, 'То 5 аз кор');
    await bench.tester.tap(find.text(L10n(bench.tester.platformDispatcher.locales.first).t('conversations.edit')));
    await bench.wait(const Duration(seconds: 1));
  },
  'menu-mine': (bench) async {
    await _open(bench, 'oila');
    await _menuOf(bench, 'То 5 аз кор');
  },
  'menu-theirs': (bench) async {
    await _open(bench, 'oila');
    await _menuOf(bench, 'Соати 7, бо вақти');
  },
  'menu-failed': (bench) async {
    await _unsent(bench);
    await _open(bench, 'oila');
    await _menuOf(bench, 'Ба бобо гӯед');
  },
  'menu-waiting': (bench) async {
    await _unsent(bench);
    await _open(bench, 'oila');
    await _menuOf(bench, 'Пулро бегоҳ');
  },
};

void main() {
  for (final phone in phones) {
    for (final MapEntry(key: name, value: state) in _states.entries) {
      testWidgets('$name on ${phone.name}', (tester) async {
        final bench = await openOn(tester, phone);
        await state(bench);
        await look(bench, phone, 'chat.$name');
        bench.server.silent = false;
        // Until then a message that was taken back can be had again.
        if (name == 'deleted-failed') await bench.wait(const Duration(minutes: 1));
        await bench.close();
      });
    }
  }
}
