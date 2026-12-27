/// The one kind of failure that leaves [ApiClient].
///
/// [code] is the server's own, or one of these made on the phone:
/// `network`, `timeout`, `bad_answer`, `upload_failed`, `download_failed`,
/// `file_too_large`. A screen turns it into a sentence through L10n; [message]
/// is for the log and is never shown.
class ApiException implements Exception {
  const ApiException(
    this.code,
    this.message, {
    this.status = 0,
    this.details = const {},
  });

  final String code;
  final String message;

  /// The HTTP status, 0 when no answer came.
  final int status;

  /// Every other field of the server's `error` object, as it was sent.
  final Map<String, dynamic> details;

  /// The server was never reached, or did not answer in time.
  bool get isNetwork => code == 'network' || code == 'timeout';

  /// Seconds until the same request may be made again.
  int? get retryAfter => _number('retry_after');

  /// A code went to this address a moment ago and is still good. The server has
  /// no code of its own for it, so it is told by the words.
  bool get codeIsOnItsWay =>
      code == 'rate_limited' && message.toLowerCase().contains('code was already sent');

  /// How many new people can still be reached today.
  int? get left => _number('left');

  /// `required`, `unknown`, `used` or `expired`.
  String? get invite => _word('invite');

  /// Why a sign-in ended: `you`, `other_device`, `banned` or `expired`.
  String? get reason => _word('reason');

  /// When it ended.
  DateTime? get at {
    final ms = _number('at');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// The name of the phone that ended it, as that phone gave it.
  String? get deviceName => _word('device_name');

  int? _number(String field) {
    final value = details[field];
    return value is num && value.isFinite ? value.ceil() : null;
  }

  String? _word(String field) {
    final value = details[field];
    return value is String && value.isNotEmpty ? value : null;
  }

  @override
  String toString() => 'ApiException($code, $status): $message';
}
