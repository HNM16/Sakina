/// Errors as sentences: what happened and what to do, in the reader's language.
///
/// The server's `code` and details choose the sentence. Where one code covers
/// several cases, the server's `message` is looked at to tell them apart; it is
/// never shown. The prototype's sentence is used wherever it has one.
library;

import 'api_exception.dart';
import 'l10n.dart';

/// Cases told apart by a piece of the server's message, within one code.
const _byMessage = <String, Map<String, String>>{
  'unauthorized': {
    'invalid code': 'arrival.code.error.wrong',
    'code expired': 'arrival.code.error.expired',
    'no pending code': 'arrival.code.error.expired',
  },
  'code_required': {
    'invalid code': 'arrival.code.error.wrong',
    'code expired': 'arrival.code.error.expired',
    'no pending code': 'arrival.code.error.expired',
  },
  'rate_limited': {
    'request a new code': 'arrival.code.error.many',
    'created from this device': 'arrival.code.error.device',
    'created from this network': 'arrival.code.error.network',
  },
  'forbidden': {
    'disposable email': 'arrival.address.error.refused',
    'email domain is not accepted': 'arrival.address.error.refused',
    'has been suspended': 'arrival.code.banned.title',
    'not allowed to use sakina': 'arrival.code.banned.title',
    'unblock this person first': 'app.problem_unblock_first',
    'only admins can post': 'kit.readonly',
  },
  'bad_request': {
    'does not look like an email': 'arrival.address.error.format',
    'a name cannot be empty': 'arrival.name.error.empty',
    'this name cannot be used': 'app.problem_name_refused',
  },
  'conflict': {
    'is already taken': 'app.problem_taken',
    'a group holds at most': 'app.problem_group_full',
  },
  'internal': {
    'could not deliver verification code': 'arrival.address.error.failed',
  },
};

const _byCode = <String, String>{
  'network': 'app.problem_network',
  'timeout': 'app.problem_timeout',
  'bad_request': 'app.problem_bad_request',
  'bad_frame': 'app.problem_bad_frame',
  // With no reason given, only "sign in again".
  'unauthorized': 'arrival.ended.unknown',
  'forbidden': 'app.problem_forbidden',
  'not_found': 'app.problem_not_found',
  'conflict': 'app.problem_conflict',
  'rate_limited': 'app.problem_rate',
  'payload_too_large': 'app.problem_too_large',
  'too_late': 'app.problem_too_late',
  'code_required': 'app.problem_code_required',
  'update_required': 'app.problem_update',
  'internal': 'app.problem_internal',
  'bad_answer': 'app.problem_bad_answer',
  'upload_failed': 'app.problem_upload',
  'download_failed': 'app.problem_download',
  'file_too_large': 'app.problem_file_big',
};

extension SakinaProblems on L10n {
  /// A full sentence for any error, never a code. [now] stands in for the clock
  /// where the sentence says "today" or "yesterday".
  String problem(Object error, {DateTime? now}) {
    if (error is! ApiException) return t('app.problem_unknown');
    return _stop(_ended(error, now) ?? _said(error));
  }

  String _said(ApiException error) {
    final invite = switch (error.invite) {
      'required' => 'arrival.invite.body',
      'unknown' => 'arrival.invite.error.unknown',
      'used' => 'arrival.invite.error.used',
      'expired' => 'arrival.invite.error.expired',
      _ => null,
    };
    if (invite != null) return t(invite);

    final message = error.message.toLowerCase();
    for (final MapEntry(key: piece, value: key)
        in (_byMessage[error.code] ?? const <String, String>{}).entries) {
      if (message.contains(piece)) return t(key);
    }

    if (error.code == 'upload_failed' && error.details['photo'] == 'unreadable') {
      return t('arrival.name.error.photo');
    }

    final wait = error.retryAfter;
    if (error.code == 'rate_limited' && wait != null) {
      final time = _span(wait);
      final left = error.left;
      if (left != null) {
        return left > 0
            ? t('app.problem_new_people', {'left': left, 'time': time})
            : t('app.problem_new_people_none', {'time': time});
      }
      if (message.contains('code was already sent')) {
        return t('arrival.code.wait', {'time': time});
      }
      return t('app.problem_rate_wait', {'time': time});
    }

    return t(_byCode[error.code] ?? 'app.problem_unknown');
  }

  /// Why the sign-in on this phone is over, when the server says.
  String? _ended(ApiException error, DateTime? now) {
    final again = t('arrival.ended.unknown');
    switch (error.reason) {
      case 'you':
        return '${t('app.ended_you')} $again';
      case 'other_device':
        final device = _oneLine(error.deviceName);
        final at = error.at;
        return [
          device == null
              ? t('app.ended_by_other')
              : t('app.ended_by_device', {'device': device}),
          if (at != null) t('app.ended_when', {'when': _when(at, now ?? DateTime.now())}),
          again,
        ].join(' ');
      case 'banned':
        // Of the sign-in, not of the person.
        return t('arrival.code.banned.title');
      case 'expired':
        return '${_stop(t('arrival.ended.title'))} ${t('arrival.ended.idle')} $again';
      default:
        return null;
    }
  }

  /// A length of time as it follows "in": whole seconds under a minute, then
  /// minutes, then hours, rounded up.
  String _span(int seconds) {
    if (seconds < 60) return n('app.span.seconds', seconds < 1 ? 1 : seconds);
    final minutes = (seconds / 60).ceil();
    if (minutes < 60) return n('app.span.minutes', minutes);
    return n('app.span.hours', (seconds / 3600).ceil());
  }

  String _when(DateTime at, DateTime now) {
    String two(int value) => value.toString().padLeft(2, '0');
    final time = '${two(at.hour)}:${two(at.minute)}';
    final day = DateTime(at.year, at.month, at.day);
    if (day == DateTime(now.year, now.month, now.day)) {
      return t('app.when_today', {'time': time});
    }
    if (day == DateTime(now.year, now.month, now.day - 1)) {
      return t('app.when_yesterday', {'time': time});
    }
    final date = t('conversations.date_${at.month}', {'d': at.day});
    return t('app.when_date', {'date': date, 'time': time});
  }

  /// A phone's name as plain text on one line, at most 40 characters.
  static String? _oneLine(String? name) {
    if (name == null) return null;
    final line = name.replaceAll(RegExp(r'[\u0000-\u001f\u007f-\u009f\u2028\u2029]+'), ' ').trim();
    if (line.isEmpty) return null;
    return String.fromCharCodes(line.runes.take(40));
  }

  /// Ends a sentence that has no stop of its own.
  static String _stop(String sentence) =>
      RegExp(r'[.!?…]$').hasMatch(sentence) ? sentence : '$sentence.';
}
