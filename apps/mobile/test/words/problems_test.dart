import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_exception.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/l10n_problems.dart';

const ru = L10n(Locale('ru'));
const tg = L10n(Locale('tg'));
const en = L10n(Locale('en'));
const all = [ru, tg, en];

/// The server's codes, the phone's own, and the socket's.
const codes = [
  'bad_request', 'unauthorized', 'forbidden', 'not_found', 'conflict', 'rate_limited',
  'payload_too_large', 'too_late', 'code_required', 'update_required', 'internal', 'bad_frame',
  'network', 'timeout', 'bad_answer', 'upload_failed', 'download_failed', 'file_too_large',
];

/// Latin that is a name: of an address, the app's own, or a phone's.
final names = RegExp(r'gmail\.com|Samsung A15|Wi-Fi|Android|iPhone');

/// The server's words, which must never be on the screen.
const serverWords = 'quartz refusal 7731';

void expectSentence(L10n l, ApiException error, String why) {
  final said = l.problem(error);
  expect(said, isNotEmpty, reason: why);
  expect(said, matches(r'[.!?…]$'), reason: '$why: $said');
  expect(said, isNot(contains(serverWords)), reason: why);
  expect(said, isNot(matches(r'[{}]')), reason: '$why: $said');
  expect(said, isNot(matches(r'\b[a-z]+_[a-z_]+\b')), reason: '$why: $said');
  expect(said, isNot(startsWith('app.')), reason: why);
  if (l.language != 'en') {
    final rest = said.replaceAll(names, '');
    expect(rest, isNot(matches(r'[A-Za-z]{2,}')), reason: '$why: $said');
  }
}

void main() {
  group('every code has a sentence in three languages', () {
    test('the list here holds every code of the protocol', () {
      Set<String> quoted(String text) =>
          {for (final m in RegExp(r'"([a-z_]+)"').allMatches(text)) m[1]!};
      final frames = File('../../packages/protocol/src/frames.ts').readAsStringSync();
      final start = frames.indexOf('export const ErrorCode');
      final socket = quoted(frames.substring(start, frames.indexOf(']', start)));
      final errors = File('../../packages/core/src/errors.ts').readAsStringSync();
      final http = quoted(errors.substring(
          errors.indexOf('export type DomainErrorCode'), errors.indexOf('export class')));
      final document = File('../../docs/PROTOCOL.md').readAsStringSync();
      final at = document.indexOf('Error codes:');
      final listed = {
        for (final m in RegExp(r'`([a-z_]+)`')
            .allMatches(document.substring(at, document.indexOf('\n\n', at))))
          m[1]!,
      };
      expect(socket, isNotEmpty);
      expect(http, isNotEmpty);
      expect(listed, isNotEmpty);
      expect(codes.toSet(), containsAll({...socket, ...http, ...listed}));
    });

    test('with no details', () {
      for (final code in codes) {
        for (final l in all) {
          expectSentence(l, ApiException(code, serverWords), '$code in ${l.language}');
        }
      }
    });

    test('each code its own sentence, except where two mean the same', () {
      final said = {for (final c in codes) c: ru.problem(ApiException(c, serverWords))};
      expect(said.values.toSet(), hasLength(codes.length), reason: '$said');
    });

    test('an unknown code and a plain exception get the calm one', () {
      for (final l in all) {
        final calm = l.t('app.problem_unknown');
        expect(l.problem(const ApiException('teapot', serverWords)), calm);
        expect(l.problem(Exception(serverWords)), calm);
        expect(l.problem(StateError(serverWords)), calm);
        expect(l.problem('a string'), calm);
      }
    });
  });

  group('by details', () {
    test('every value of invite', () {
      for (final invite in ['required', 'unknown', 'used', 'expired']) {
        for (final l in all) {
          final error = ApiException('forbidden', 'that invite $serverWords',
              status: 403, details: {'invite': invite});
          expectSentence(l, error, 'invite $invite');
          expect(l.problem(error), isNot(l.problem(const ApiException('forbidden', serverWords))));
        }
      }
      expect(
        ru.problem(const ApiException('forbidden', 'x', details: {'invite': 'used'})),
        'Этот код уже использовали. Попросите новый.',
      );
    });

    final now = DateTime(2026, 12, 27, 18, 0);
    ApiException ended(String reason, [Map<String, Object?> more = const {}]) => ApiException(
          'unauthorized',
          serverWords,
          status: 401,
          details: {'reason': reason, ...more},
        );

    test('every value of reason', () {
      for (final reason in ['you', 'other_device', 'banned', 'expired']) {
        for (final l in all) {
          expectSentence(l, ended(reason), 'reason $reason');
          expectSentence(
            l,
            ended(reason, {'device_name': 'Samsung A15', 'at': now.millisecondsSinceEpoch}),
            'reason $reason with all',
          );
        }
      }
    });

    test('another phone, named in quotes, with the time', () {
      String said(L10n l, DateTime at, [String? name = 'Samsung A15']) => l.problem(
            ended('other_device', {'device_name': name, 'at': at.millisecondsSinceEpoch}),
            now: now,
          );
      expect(
        said(ru, DateTime(2026, 12, 27, 9, 5)),
        'Этот телефон отключили с устройства «Samsung A15». Это было сегодня в 09:05. '
        'Войдите снова, код придёт на почту.',
      );
      expect(said(ru, DateTime(2026, 12, 26, 23, 59)), contains('вчера в 23:59'));
      expect(said(ru, DateTime(2026, 12, 12, 14, 0)), contains('12 декабря в 14:00'));
      expect(said(tg, DateTime(2026, 12, 12, 14, 0)), contains('12 декабр, соати 14:00'));
      expect(said(en, DateTime(2026, 12, 27, 14, 0)), contains('“Samsung A15”'));
      expect(said(ru, now, null), startsWith('Этот телефон отключили с другого устройства.'));
      // A name is shown as one line of plain text.
      expect(said(ru, now, 'Один\n\n\nДва'), contains('«Один Два»'));
      expect(said(ru, now, 'x' * 200), contains('«${'x' * 40}»'));
    });

    test('a closed sign-in speaks of the sign-in', () {
      expect(ru.problem(ended('banned')), 'Вход для этого телефона или аккаунта закрыт.');
      expect(
        ru.problem(const ApiException('forbidden', 'this account has been suspended',
            status: 403, details: {'reason': 'banned'})),
        'Вход для этого телефона или аккаунта закрыт.',
      );
    });

    test('a wait, in Russian', () {
      String said(int seconds) => ru.problem(
          ApiException('rate_limited', serverWords, details: {'retry_after': seconds}));
      expect(said(1), 'Слишком часто. Попробуйте через 1 секунду.');
      expect(said(2), contains('через 2 секунды.'));
      expect(said(40), contains('через 40 секунд.'));
      expect(said(60), contains('через 1 минуту.'));
      expect(said(125), contains('через 3 минуты.'));
      expect(said(1260), contains('через 21 минуту.'));
      expect(said(3599), contains('через 1 час.'));
      expect(said(3600), contains('через 1 час.'));
      expect(said(7200), contains('через 2 часа.'));
      expect(said(86400), contains('через 24 часа.'));
      for (final seconds in [1, 40, 60, 125, 3600, 86400]) {
        for (final l in all) {
          expectSentence(
            l,
            ApiException('rate_limited', serverWords, details: {'retry_after': seconds}),
            '$seconds s',
          );
        }
      }
    });

    test('a code asked for too soon takes the prototype’s words', () {
      const error = ApiException(
          'rate_limited', 'a code was already sent; wait before requesting another',
          status: 429, details: {'retry_after': 40});
      expect(ru.problem(error), 'Новый код можно попросить через 40 секунд.');
      expect(en.problem(error), 'You can ask for a new code in 40 seconds.');
      expect(tg.problem(error), contains('баъди 40 сония'));
    });

    test('how many new people are left', () {
      for (final left in [0, 3]) {
        final error = ApiException('rate_limited', serverWords,
            details: {'retry_after': 7200, 'left': left});
        for (final l in all) {
          expectSentence(l, error, 'left $left');
        }
      }
      expect(
        ru.problem(const ApiException('rate_limited', 'x', details: {'retry_after': 7200, 'left': 3})),
        'Столько новых людей сразу нельзя. Сейчас можно ещё: 3. Больше — через 2 часа.',
      );
      expect(
        ru.problem(const ApiException('rate_limited', 'x', details: {'retry_after': 40, 'left': 0})),
        'Новых людей на сегодня больше нельзя. Попробуйте через 40 секунд.',
      );
    });
  });

  group('where one code covers several cases', () {
    // The server's own messages, as services/api and packages/core send them.
    const cases = <(String, String, String)>[
      ('unauthorized', 'invalid code', 'arrival.code.error.wrong'),
      ('unauthorized', 'code expired', 'arrival.code.error.expired'),
      ('unauthorized', 'no pending code for this address', 'arrival.code.error.expired'),
      ('unauthorized', 'invalid or expired token', 'arrival.ended.unknown'),
      ('code_required', 'enter the code from the email to sign out that phone',
          'app.problem_code_required'),
      ('code_required', 'invalid code', 'arrival.code.error.wrong'),
      ('rate_limited', 'too many attempts; request a new code', 'arrival.code.error.many'),
      ('rate_limited', 'too many accounts created from this device; try again tomorrow',
          'arrival.code.error.device'),
      ('rate_limited', 'too many accounts created from this network; try again tomorrow',
          'arrival.code.error.network'),
      ('forbidden', 'disposable email addresses are not accepted',
          'arrival.address.error.refused'),
      ('forbidden', 'that email domain is not accepted right now',
          'arrival.address.error.refused'),
      ('forbidden', 'unblock this person first', 'app.problem_unblock_first'),
      ('forbidden', 'only admins can post in this channel', 'kit.readonly'),
      ('forbidden', 'this message cannot be sent', 'app.problem_forbidden'),
      ('forbidden', 'this chat cannot be started', 'app.problem_forbidden'),
      ('bad_request', 'that does not look like an email address',
          'arrival.address.error.format'),
      ('bad_request', 'a name cannot be empty', 'arrival.name.error.empty'),
      ('bad_request', 'this name cannot be used', 'app.problem_name_refused'),
      ('conflict', '@umed is already taken', 'app.problem_taken'),
      ('conflict', 'a group holds at most 1000 people', 'app.problem_group_full'),
      ('internal', 'could not deliver verification code', 'arrival.address.error.failed'),
    ];

    test('each gets its sentence, in three languages', () {
      for (final (code, message, key) in cases) {
        for (final l in all) {
          final words = l.t(key);
          expect(words, isNot(key));
          expect(l.problem(ApiException(code, message)), startsWith(words),
              reason: '$code "$message" in ${l.language}');
          expectSentence(l, ApiException(code, message), '$code "$message"');
        }
      }
    });

    test('everything that is not to be found has the same words', () {
      for (final message in ['not found', 'user not found', 'peer not found', 'device not found']) {
        expect(ru.problem(ApiException('not_found', message, status: 404)),
            ru.t('app.problem_not_found'));
      }
    });

    test('a picture the phone cannot read, and a failed download', () {
      expect(
        ru.problem(const ApiException('upload_failed', 'x', details: {'photo': 'unreadable'})),
        'Это фото не открылось. Выберите другое.',
      );
      expect(ru.problem(const ApiException('download_failed', 'x')),
          isNot(ru.problem(const ApiException('upload_failed', 'x'))));
    });
  });
}
