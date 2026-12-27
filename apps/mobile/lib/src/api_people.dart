/// Finding one person, blocking and reporting. Everything goes through
/// [ApiClient.call], so a refusal is an [ApiException] that L10n turns into a
/// sentence (`l10n.problem`).
library;

import 'account_models.dart';
import 'api_client.dart';

export 'account_models.dart';

/// The server's page of the blocked list, and a bound on how many are asked for.
const _blockedPage = 200;
const _blockedPages = 50;

/// An @name as it is put in an address: without the sign, in small letters.
String _name(String typed) => typed.trim().replaceFirst(RegExp('^@'), '').toLowerCase();

String _segment(String value) => Uri.encodeComponent(value);

/// Null for "there is no such thing", which the server says of everything that
/// cannot be found, whatever the reason.
Future<T?> _found<T>(Future<T> Function() ask) async {
  try {
    return await ask();
  } on ApiException catch (err) {
    if (err.code == 'not_found') return null;
    rethrow;
  }
}

extension SakinaPeople on ApiClient {
  /// The person or channel with exactly this @name, or null.
  Future<LinkTarget?> byName(String username) async {
    final name = _name(username);
    if (name.isEmpty || name == '.' || name == '..') return null;
    return _found(() async {
      final res = await call('GET', '/v1/names/${_segment(name)}');
      return readAnswer(res, LinkTarget.fromJson);
    });
  }

  /// The person with exactly this @name, or null; see [byName] for channels.
  Future<PersonCard?> personByName(String username) async {
    final found = await byName(username);
    return found is PersonTarget ? found.person : null;
  }

  /// Whether an @name is free. With [chatId], for a channel you own.
  Future<NameStatus> nameStatus(String username, {String? chatId}) async {
    final res = await call(
      'GET',
      '/v1/names/${_segment(_name(username))}/status',
      query: chatId == null ? null : {'chat_id': chatId},
    );
    return readAnswer(res, NameStatus.fromJson);
  }

  /// The card of someone you can already see, or null.
  Future<PersonCard?> person(String userId) => _found(() async {
        final res = await call('GET', '/v1/people/${_segment(userId)}');
        return readAnswer(res, PersonCard.fromJson);
      });

  /// What a person's link leads to, or null. What is thrown carries the code,
  /// status and details, with a message of its own.
  Future<LinkTarget?> openLink(String token) async {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(token)) return null;
    try {
      return await _found(() async {
        final res = await call('GET', '/v1/links/$token');
        return readAnswer(res, LinkTarget.fromJson);
      });
    } on ApiException catch (err) {
      throw ApiException(err.code, 'the link was not opened',
          status: err.status, details: err.details);
    }
  }

  Future<void> block(String userId) async {
    await call('PUT', '/v1/blocks/${_segment(userId)}');
  }

  Future<void> unblock(String userId) async {
    await call('DELETE', '/v1/blocks/${_segment(userId)}');
  }

  /// Everyone you have blocked, newest first.
  Future<List<PersonCard>> blocked() async {
    final people = <PersonCard>[];
    var offset = 0;
    for (var page = 0; page < _blockedPages; page++) {
      final res = await call(
        'GET',
        '/v1/blocks',
        query: {'limit': '$_blockedPage', 'offset': '$offset'},
      );
      people.addAll(readList(res['blocks'], (json) {
        final user = Map<String, dynamic>.from(json['user'] as Map);
        final at = json['blocked_at'] as num?;
        return PersonCard(
          id: user['id'] as String,
          displayName: user['display_name'] as String,
          username: user['username'] as String?,
          blocked: true,
          blockedAt: at == null ? null : DateTime.fromMillisecondsSinceEpoch(at.toInt()),
        );
      }));
      final answered = (res['blocks'] as List).length;
      offset += answered;
      final total = res['total'];
      if (answered == 0 || total is! num || offset >= total) break;
    }
    return people;
  }

  /// Sends a report. A new one and one already open are answered alike.
  Future<void> report(ReportDraft draft) async {
    await call('POST', '/v1/reports', body: draft.toJson());
  }

  /// Your reports that have been answered, the latest first.
  Future<List<ReportEntry>> reports() async {
    final res = await call('GET', '/v1/reports');
    return readList(res['reports'], ReportEntry.fromJson);
  }
}
