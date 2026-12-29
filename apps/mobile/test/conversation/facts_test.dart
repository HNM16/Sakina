/// What is true of a message in its chat, without drawing anything.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/ui/bubble.dart';
import 'package:sakina/src/ui/sections/chats/conversation/message_facts.dart';

import 'support.dart';

/// What the menu of [message] offers.
List<MessageAct> _menu(
  Message message, {
  ChatKindOf kind = ChatKindOf.group,
  bool canWrite = true,
  bool stranger = false,
  bool here = true,
  Duration later = Duration.zero,
}) =>
    actsOf(
      message,
      selfId: 'me',
      kind: kind,
      canWrite: canWrite,
      stranger: stranger,
      here: here,
      now: message.createdAt.add(later),
    );

void main() {
  const again = MessageAct.again, answer = MessageAct.answer, copy = MessageAct.copy;
  const forward = MessageAct.forward, change = MessageAct.change;
  const report = MessageAct.report, delete = MessageAct.delete;

  final mine = said('салом', from: 'me', seq: 1);
  final theirs = said('салом', seq: 2);
  final waiting = said('салом', from: 'me');
  final failed = said('салом', from: 'me', state: MessageState.failed);

  group('the menu has what works, in this order:', () {
    test('mine', () => expect(_menu(mine), [answer, copy, forward, change, delete]));
    test('theirs in a group',
        () => expect(_menu(theirs), [answer, copy, forward, report, delete]));
    test('theirs in a chat of two',
        () => expect(_menu(theirs, kind: ChatKindOf.direct), [answer, copy, forward, delete]));
    test('from a stranger', () {
      expect(
        _menu(theirs, kind: ChatKindOf.direct, stranger: true),
        [answer, copy, forward, report, delete],
      );
    });
    test('one that was not sent', () => expect(_menu(failed), [again, copy, change, delete]));
    test('one that waits', () => expect(_menu(waiting), [copy, change, delete]));
    test('mine until the last minute of 48 hours, and after it', () {
      expect(_menu(mine, later: const Duration(hours: 47, minutes: 59)), contains(change));
      expect(
        _menu(mine, later: const Duration(hours: 48)),
        [answer, copy, forward, delete],
      );
    });
    test('in a channel', () {
      expect(_menu(theirs, kind: ChatKindOf.channel, canWrite: false), [copy, forward, report]);
      expect(_menu(mine, kind: ChatKindOf.channel), [copy, forward, change]);
    });
    test('where this person may not write', () {
      expect(_menu(mine, canWrite: false), [copy, forward, delete]);
      expect(_menu(theirs, canWrite: false), [copy, forward, report, delete]);
      expect(_menu(failed, canWrite: false), [copy, delete]);
    });
    test('when they are no longer in the group', () {
      expect(_menu(theirs, canWrite: false, here: false), [copy, forward]);
      expect(_menu(failed, canWrite: false, here: false), [copy, delete]);
      expect(_menu(sentFile('image', seq: 3), canWrite: false, here: false), isEmpty);
    });
    test('without words there is nothing to copy or to change', () {
      expect(_menu(sentFile('image', from: 'me', seq: 3)), [answer, forward, delete]);
      expect(_menu(sentFile('voice', from: 'me', seq: 3)), [answer, forward, delete]);
      expect(
        _menu(sentFile('image', from: 'me', seq: 3, caption: 'нон')),
        [answer, copy, forward, change, delete],
      );
    });
    test('nothing for a line of the service or what is gone', () {
      expect(_menu(service('created', const {}, seq: 4)), isEmpty);
      expect(_menu(said('', seq: 5, deleted: true)), isEmpty);
    });
  });

  group('a run', () {
    Message at(Duration after, {String from = 'u1'}) =>
        said('а', from: from, seq: 1, at: noon.add(after));

    test('is of one writer, within five minutes', () {
      final first = at(Duration.zero);
      expect(runsOn(null, first), isFalse);
      expect(runsOn(first, at(const Duration(minutes: 5))), isTrue);
      expect(runsOn(first, at(const Duration(minutes: 5, seconds: 1))), isFalse);
      expect(runsOn(first, at(const Duration(minutes: 1), from: 'u2')), isFalse);
      expect(runsOn(service('created', const {}, seq: 1), first), isFalse);
    });
    test('ends with the day', () {
      final late = said('а', seq: 1, at: DateTime(2026, 12, 26, 23, 59));
      final early = said('б', seq: 2, at: DateTime(2026, 12, 27, 0, 1));
      expect(runsOn(late, early), isFalse);
    });
    test('has a corner at its last', () {
      expect(chainOf(fromAbove: false, goesOn: false), BubbleChain.only);
      expect(chainOf(fromAbove: false, goesOn: true), BubbleChain.first);
      expect(chainOf(fromAbove: true, goesOn: true), BubbleChain.middle);
      expect(chainOf(fromAbove: true, goesOn: false), BubbleChain.last);
    });
  });

  test('the ticks say what is known and no more', () {
    TickState tick(Message message, {int? read, bool online = true}) =>
        tickOf(message, othersRead: read, online: online);
    expect(tick(waiting), TickState.sending);
    expect(tick(waiting, online: false), TickState.waiting);
    expect(tick(failed), TickState.failed);
    expect(tick(mine, read: 0), TickState.sent);
    expect(tick(mine, read: 1), TickState.read);
    // Nobody tells who has read a post.
    expect(tick(mine), TickState.sent);
  });

  group('said in one breath:', () {
    String say(
      Message message, {
      String language = 'ru',
      String who = 'Нозанин',
      String? answers,
      TickState? tick,
      bool links = true,
    }) =>
        spokenMessage(words(language), message,
            who: who, answers: answers, tick: tick, links: links);
    final at = DateTime(2026, 12, 27, 9, 5);

    test('who, when and what', () {
      expect(say(said('Хайр писарам', seq: 1, at: at)), 'Нозанин, 09:05: Хайр писарам');
    });
    test('that it was changed and how it stands', () {
      expect(
        say(
          said('Хайр', from: 'me', seq: 1, at: at, editedAt: at),
          who: 'Вы',
          tick: TickState.read,
        ),
        'Вы, 09:05: Хайр, изменено, прочитано',
      );
      expect(
        say(said('Хайр', from: 'me', at: at), who: 'Вы', tick: TickState.failed),
        'Вы, 09:05: Хайр, не отправлено',
      );
    });
    test('whom it answers', () {
      expect(
        say(said('Соати 7', seq: 1, at: at), answers: 'Фаррух'),
        startsWith('Нозанин, 09:05: ${words().t('conversations.said_reply', {'who': 'Фаррух'})}'),
      );
    });
    test('an address by the name of its site', () {
      final one = said('бинед https://example.com/a/very/long/path?with=things', seq: 1, at: at);
      expect(say(one), 'Нозанин, 09:05: бинед ссылка example.com');
      // Where it is not a link it is not called one.
      expect(say(one, links: false), contains('/a/very/long/path'));
    });
    test('a photo, a video and a file by what they are', () {
      expect(say(sentFile('image', seq: 1, caption: 'нон')), endsWith('Фото. нон'));
      expect(say(sentFile('file', seq: 1)), contains('ҳуҷҷат.pdf'));
      expect(say(sentFile('video', seq: 1)), contains('42'));
    });
    test('in Tajik and in English too', () {
      final one = said('салом', from: 'me', seq: 1, at: at);
      expect(say(one, language: 'tg', who: 'Шумо', tick: TickState.sent), isNot(contains('kit.')));
      expect(say(one, language: 'en', who: 'You', tick: TickState.sent), isNot(contains('kit.')));
    });
  });
}
