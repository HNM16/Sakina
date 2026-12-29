import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/api_people.dart';

import 'false_server.dart';

const card = {
  'id': 'u-1',
  'display_name': 'Умед',
  'username': 'umed_k',
  'about': null,
  'avatar_key': null,
};
const byName = {'kind': 'person', 'user': card};
const byChannel = {
  'kind': 'channel',
  'chat': {
    'id': 'c-1',
    'title': 'Хабарҳо',
    'username': 'khabar',
    'description': null,
    'member_count': 12,
    'avatar_key': 'photo/x',
  },
};
final notFound = refusal(404, 'not_found', 'not found');

void main() {
  group('a person by @name', () {
    test('is found, with the @ and the capitals read past', () async {
      final server = FalseServer([ok(byName)]);
      final person = await server.api.personByName(' @Umed_K ');
      expect(person!.id, 'u-1');
      expect(person.displayName, 'Умед');
      expect(person.blocked, isFalse);
      expect(server.asked, 'GET /v1/names/umed_k');
      expectAuthorized(server.only);
    });

    test('a channel is no person, and byName gives it', () async {
      expect(await FalseServer([ok(byChannel)]).api.personByName('khabar'), isNull);
      final found = await FalseServer([ok(byChannel)]).api.byName('khabar');
      expect((found as ChannelTarget).channel.memberCount, 12);
    });

    test('404 is null, 429 is thrown, an empty name asks nothing', () async {
      expect(await FalseServer([notFound]).api.personByName('nobody_at_all'), isNull);
      await expectRefused((api) => api.personByName('umed_k'), tooMany);
      final server = FalseServer([notFound]);
      expect(await server.api.personByName(' @ '), isNull);
      expect(server.requests, isEmpty);
    });

    test('an answer of another shape is a bad_answer', () async {
      await expectLater(
        FalseServer([ok({'kind': 'room'})]).api.byName('umed_k'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'bad_answer')),
      );
    });
  });

  group('the status of a name', () {
    test('free, yours and taken, with the name as the server reads it', () async {
      for (final (status, state) in [
        ('free', NameState.free),
        ('yours', NameState.yours),
        ('taken', NameState.taken),
      ]) {
        final server = FalseServer([ok({'username': 'umed_k', 'status': status})]);
        final answer = await server.api.nameStatus('Umed_K');
        expect(answer.state, state);
        expect(answer.username, 'umed_k');
        expect(server.asked, 'GET /v1/names/umed_k/status');
      }
    });

    test('for a channel, with chat_id', () async {
      final server = FalseServer([ok({'username': 'khabar', 'status': 'free'})]);
      await server.api.nameStatus('khabar', chatId: 'c-1');
      expect(server.asked, 'GET /v1/names/khabar/status?chat_id=c-1');
    });

    test('the refusals: shape, not the owner, too often', () async {
      await expectRefused((api) => api.nameStatus('ab'), refusal(400, 'bad_request', 'shape'));
      await expectRefused((api) => api.nameStatus('khabar', chatId: 'c-1'),
          refusal(403, 'forbidden', 'only the owner can change the public handle'));
      await expectRefused((api) => api.nameStatus('umed_k'), tooMany);
    });
  });

  group('a card', () {
    test('by id', () async {
      final server = FalseServer([ok({...card, 'blocked': true})]);
      final person = await server.api.person('u-1');
      expect(person!.blocked, isTrue);
      expect(server.asked, 'GET /v1/people/u-1');
      expectAuthorized(server.only);
    });

    test('404 is null', () async {
      expect(await FalseServer([notFound]).api.person('u-2'), isNull);
    });
  });

  group('a link', () {
    test('is opened by its token', () async {
      final server = FalseServer([ok(byName)]);
      final found = await server.api.openLink('Ab-_9');
      expect((found as PersonTarget).person.username, 'umed_k');
      expect(server.asked, 'GET /v1/links/Ab-_9');
      expectAuthorized(server.only);
    });

    test('404 is null, and something that is no token asks nothing', () async {
      expect(await FalseServer([notFound]).api.openLink('abc'), isNull);
      final server = FalseServer([ok(byName)]);
      expect(await server.api.openLink('../me'), isNull);
      expect(await server.api.openLink(''), isNull);
      expect(server.requests, isEmpty);
    });

    test('429 is thrown with the call’s own message', () async {
      final err = await expectRefused(
        (api) => api.openLink('Ab3xQ'),
        refusal(429, 'rate_limited', 'slow down, Ab3xQ'),
      );
      expect(err.message, 'the link was not opened');
    });
  });

  group('blocking', () {
    test('block and unblock', () async {
      final put = FalseServer([noContent]);
      await put.api.block('u-1');
      expect(put.asked, 'PUT /v1/blocks/u-1');
      expect(put.sent, isNull);
      expectAuthorized(put.only);

      final del = FalseServer([noContent]);
      await del.api.unblock('u-1');
      expect(del.asked, 'DELETE /v1/blocks/u-1');
    });

    test('the refusals: yourself, nobody, too often', () async {
      await expectRefused((api) => api.block('me'),
          refusal(400, 'bad_request', 'you cannot block yourself'));
      await expectRefused((api) => api.block('u-9'), notFound);
      await expectRefused((api) => api.block('u-1'), tooMany);
      await expectRefused((api) => api.unblock('u-1'), tooMany);
    });

    Map<String, Object?> row(String id) => {
          'user': {'id': id, 'display_name': id, 'username': null},
          'blocked_at': 1754553600000,
        };

    test('the list, page by page, leaving out an entry that cannot be read', () async {
      final server = FalseServer([
        ok({
          'blocks': [row('a'), {'user': 'broken'}],
          'total': 3,
        }),
        ok({
          'blocks': [row('b')],
          'total': 3,
        }),
      ]);
      final people = await server.api.blocked();
      expect(people.map((p) => p.id), ['a', 'b']);
      expect(people.first.blocked, isTrue);
      expect(people.first.blockedAt, DateTime.fromMillisecondsSinceEpoch(1754553600000));
      expect(server.requests.map(FalseServer.line), [
        'GET /v1/blocks?limit=200&offset=0',
        'GET /v1/blocks?limit=200&offset=2',
      ]);
    });

    test('an answer with no list is a bad_answer', () async {
      await expectLater(
        FalseServer([ok({'total': 0})]).api.blocked(),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'bad_answer')),
      );
    });
  });

  group('a report', () {
    test('takes each of the six reasons', () async {
      const wire = ['spam', 'fraud', 'abuse', 'other', 'sexual', 'child_harm'];
      expect(ReportReason.values.map((r) => r.wire), wire);
      for (final reason in ReportReason.values) {
        final server = FalseServer([created({'received': true})]);
        await server.api.report(
            ReportDraft(reason: reason, target: const ReportTarget.person('u-1')));
        expect(server.asked, 'POST /v1/reports');
        expect(server.sent, {
          'reason': reason.wire,
          'target': {'kind': 'user', 'id': 'u-1'},
        });
        expectAuthorized(server.only);
      }
    });

    test('is about a room, a channel or a message too; 200 and 201 read alike', () async {
      final room = FalseServer([ok({'received': true})]);
      await room.api.report(const ReportDraft(
          reason: ReportReason.spam, target: ReportTarget.room('c-1')));
      expect((room.sent as Map)['target'], {'kind': 'chat', 'id': 'c-1'});

      final message = FalseServer([created({'received': true})]);
      await message.api.report(const ReportDraft(
          reason: ReportReason.abuse, target: ReportTarget.message(chatId: 'c-1', seq: 7)));
      expect((message.sent as Map)['target'], {'kind': 'message', 'chat_id': 'c-1', 'seq': 7});
    });

    test('the refusals: yourself, not there, too many', () async {
      const draft = ReportDraft(reason: ReportReason.spam, target: ReportTarget.person('u'));
      await expectRefused((api) => api.report(draft),
          refusal(400, 'bad_request', 'you cannot report yourself'));
      await expectRefused((api) => api.report(draft), notFound);
      await expectRefused((api) => api.report(draft), tooMany);
    });

    test('my reports: acted or stays', () async {
      final server = FalseServer([
        ok({
          'reports': [
            {'id': 'r1', 'outcome': 'acted', 'reported_at': 1000, 'closed_at': 2000},
            {'id': 'r2', 'outcome': 'something new', 'reported_at': 1, 'closed_at': 2},
            {'id': 'r3', 'outcome': 'stays', 'reported_at': 3000, 'closed_at': 4000},
          ],
        }),
      ]);
      final reports = await server.api.reports();
      expect(server.asked, 'GET /v1/reports');
      expect(reports.map((r) => (r.id, r.outcome)),
          [('r1', ReportOutcome.acted), ('r3', ReportOutcome.stays)]);
      expect(reports.first.closedAt, DateTime.fromMillisecondsSinceEpoch(2000));
    });
  });
}
