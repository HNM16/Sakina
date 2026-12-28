import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'account_models.dart' show ChatMember;
import 'api_exception.dart';
import 'models.dart';
import 'phone.dart';

export 'account_models.dart' show ChatMember;
export 'api_exception.dart';

class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    this.invitedBy,
  });

  final String accessToken;
  final String refreshToken;
  final int expiresIn;

  /// Who invited this person. Given at sign-in until they have a name.
  final PublicUser? invitedBy;

  factory AuthTokens.fromJson(Map<String, dynamic> json, {PublicUser? invitedBy}) => AuthTokens(
        accessToken: json['access_token'] as String,
        refreshToken: json['refresh_token'] as String,
        expiresIn: (json['expires_in'] as num).toInt(),
        invitedBy: invitedBy,
      );
}

/// What the server said when a sign-in code was asked for.
class OtpRequested {
  const OtpRequested({this.devCode, this.resendAfter, this.expiresIn});

  /// The code itself, only when the server runs without a mail or SMS service.
  final String? devCode;

  /// Seconds until another code may be asked for, null when there is no wait.
  final int? resendAfter;
  final int? expiresIn;
}

/// The one door to the server over HTTP.
///
/// Every request goes through [call], and whatever goes wrong comes out of it as
/// an [ApiException]. Nothing here writes an address, a token or a body to the
/// log.
class ApiClient {
  /// [about] says what phone this is and [locale] which language it speaks.
  ApiClient({
    required this.baseUrl,
    http.Client? client,
    Future<PhoneInfo> Function()? about,
    String Function()? locale,
    this.onBytes,
    this.onPhotoBytes,
  })  : client = client ?? http.Client(),
        _about = about,
        _locale = locale;

  /// Told how many bytes went out and came in with each request: addresses,
  /// headers and bodies as the app writes and reads them.
  final void Function(int count)? onBytes;

  /// The same of the photos of people and rooms that go up.
  final void Function(int count)? onPhotoBytes;

  final String baseUrl;

  /// Shared with whoever moves files.
  final http.Client client;

  final Future<PhoneInfo> Function()? _about;
  final String Function()? _locale;

  /// How long a request may take, answer included.
  static const patience = Duration(seconds: 20);

  String? _accessToken;

  set accessToken(String? token) {
    _accessToken = token;
    if (token != null) _ended = false;
  }

  String? _refreshToken;

  /// The long-lived half of the pair. Needed here rather than only in
  /// [Session] because rotating is this client's job — every call site would
  /// otherwise have to know how to recover from a 401, and they would each get
  /// it slightly wrong.
  String? get refreshToken => _refreshToken;
  set refreshToken(String? token) {
    _refreshToken = token;
    if (token != null) _ended = false;
  }

  /// Called with the rotated pair so it can be written to disk.
  ///
  /// Not optional in practice: the server **rotates** the refresh token on
  /// every use, so a pair that is not persisted works exactly once and then
  /// locks the account out until the next sign-in.
  Future<void> Function(AuthTokens tokens)? onTokensRotated;

  /// Called once when the server refuses the refresh token, with what it said.
  /// By then the rotation is over, so this may use the client again.
  Future<void> Function(ApiException why)? onSessionExpired;

  /// True from the moment the sign-in ended until new tokens are given.
  bool _ended = false;

  /// The rotation in flight, if any.
  ///
  /// Single-flight on purpose. Opening the app fires several authenticated
  /// requests at once; without this each 401 would start its own refresh, and
  /// because the server rotates on every use, the second one would invalidate
  /// the token the first had just been granted. The bug that produces — signed
  /// out at random, only when the network is busy — is close to unfindable.
  Future<ApiException?>? _rotating;

  /// Asks the server for something and gives its answer; a 204 gives `{}`.
  ///
  /// With [authorized], a 401 means that the access token aged out: the pair is
  /// rotated and the request made once more. Throws only [ApiException].
  Future<Map<String, dynamic>> call(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool authorized = true,
  }) async {
    if (!authorized) return _once(method, path, body: body, query: query);

    final token = _accessToken;
    try {
      return await _once(method, path, body: body, query: query, token: token);
    } on ApiException catch (refused) {
      if (refused.status != 401) rethrow;
      // Somebody else may have renewed the pair while this one was on its way.
      if (_accessToken == token || _accessToken == null) {
        final failed = await _rotate();
        // The network, not the sign-in: say so, so that it is tried again.
        if (failed != null) throw failed.status == 401 ? refused : failed;
      }
      return _once(method, path, body: body, query: query, token: _accessToken);
    }
  }

  Future<Map<String, dynamic>> _once(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    String? token,
  }) async {
    final giveUp = Completer<void>();
    final http.Response response;
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (query != null && query.isNotEmpty) {
        uri = uri.replace(queryParameters: {...uri.queryParameters, ...query});
      }
      final request = http.AbortableRequest(method, uri, abortTrigger: giveUp.future)
        ..headers['content-type'] = 'application/json';
      if (token != null) request.headers['authorization'] = 'Bearer $token';
      if (body != null) request.body = jsonEncode(body);

      onBytes?.call(_weight(
        '$method ${uri.path}${uri.hasQuery ? '?${uri.query}' : ''} HTTP/1.1',
        request.headers,
        request.bodyBytes.length,
      ));
      response = await client.send(request).then(http.Response.fromStream).timeout(patience);
    } on TimeoutException {
      giveUp.complete();
      throw const ApiException('timeout', 'no answer in time');
    } catch (err) {
      // Its kind and not its text: the text has the address in it.
      throw ApiException('network', 'could not reach the server (${err.runtimeType})');
    }

    onBytes?.call(_weight(
      'HTTP/1.1 ${response.statusCode} ${response.reasonPhrase ?? ''}',
      response.headers,
      response.bodyBytes.length,
    ));

    if (response.statusCode == 204) return <String, dynamic>{};

    Object? decoded;
    try {
      decoded = response.bodyBytes.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      decoded = null;
    }

    if (response.statusCode >= 400) {
      final error = decoded is Map ? decoded['error'] : null;
      if (error is! Map || error['code'] is! String) {
        // Something on the way answered instead of the server, or the server is
        // not there. The number says as much as the words would have.
        final wait = int.tryParse(response.headers['retry-after'] ?? '');
        throw ApiException(
          switch (response.statusCode) {
            413 => 'payload_too_large',
            426 => 'update_required',
            429 => 'rate_limited',
            >= 500 => 'internal',
            _ => 'bad_answer',
          },
          'an answer that could not be read',
          status: response.statusCode,
          details: {if (wait != null) 'retry_after': wait},
        );
      }
      final details = Map<String, dynamic>.from(error)
        ..remove('code')
        ..remove('message');
      throw ApiException(
        error['code'] as String,
        error['message'] is String ? error['message'] as String : 'request failed',
        status: response.statusCode,
        details: details,
      );
    }

    if (decoded is! Map) {
      throw ApiException(
        'bad_answer',
        'an answer that could not be read',
        status: response.statusCode,
      );
    }
    return Map<String, dynamic>.from(decoded);
  }

  /// The first line, each header with its colon, the empty line after them, all
  /// with the end of their line, and the body.
  static int _weight(String first, Map<String, String> headers, int body) => headers.entries
      .fold(first.length + 4 + body, (sum, h) => sum + h.key.length + h.value.length + 4);

  /// Reads the fields of an answer; one that lacks them is a `bad_answer`.
  T _shaped<T>(T Function() read) {
    try {
      return read();
    } on ApiException {
      rethrow;
    } catch (err) {
      throw ApiException('bad_answer', 'an answer of another shape (${err.runtimeType})');
    }
  }

  /// Rotates on demand, for a caller that saw the rejection somewhere this
  /// client cannot — the websocket gateway refuses a stale token with an error
  /// frame, not an HTTP status. True when there is a fresh access token.
  Future<bool> rotateTokensNow() async => await _rotate() == null;

  /// Rotates the token pair, at most one rotation at a time. Null when there is
  /// a new pair, otherwise what went wrong.
  ///
  /// Only a 401 from the refresh itself ends the sign-in. With no network, a
  /// server in trouble or an answer that cannot be read, the tokens stay as they
  /// are and the next try sends the same one.
  Future<ApiException?> _rotate() {
    final running = _rotating;
    if (running != null) return running;

    late final Future<ApiException?> started;
    started = _performRotation().then((failed) {
      // Released first: whoever hears of the end may want to use this client.
      if (identical(_rotating, started)) _rotating = null;
      if (failed != null && failed.status == 401) _endSession(failed);
      return failed;
    });
    return _rotating = started;
  }

  Future<ApiException?> _performRotation() async {
    final token = _refreshToken;
    if (token == null) {
      return const ApiException('unauthorized', 'nothing to renew with', status: 401);
    }
    try {
      final rotated = await refresh(token);
      // Signed out, or signed in anew, while this was on its way.
      if (_refreshToken != token) {
        return _refreshToken == null
            ? const ApiException('network', 'signed out meanwhile')
            : null;
      }
      _accessToken = rotated.accessToken;
      _refreshToken = rotated.refreshToken;
      try {
        await onTokensRotated?.call(rotated);
      } catch (err) {
        debugPrint('the new tokens could not be saved (${err.runtimeType})');
      }
      return null;
    } on ApiException catch (err) {
      debugPrint('tokens not renewed: ${err.code}, ${err.status}');
      // Something between here and the server answered, and not in its words.
      if (err.status == 401 && err.code == 'bad_answer') {
        return ApiException('bad_answer', err.message);
      }
      return err;
    }
  }

  void _endSession(ApiException why) {
    if (_ended) return;
    _ended = true;
    _accessToken = null;
    _refreshToken = null;
    final tell = onSessionExpired;
    // Not waited for: the request that found this out has its own answer to give.
    if (tell != null) unawaited(tell(why));
  }

  Future<AuthTokens> refresh(String refreshToken) async {
    final res = await call(
      'POST',
      '/v1/auth/refresh',
      body: {'refresh_token': refreshToken},
      authorized: false,
    );
    return _shaped(() => AuthTokens.fromJson(res));
  }

  /// Tells the server that the sign-in of [refreshToken] is over, or the one of
  /// this phone when nothing is given.
  Future<void> logout([String? refreshToken]) async {
    final token = refreshToken ?? _refreshToken;
    if (token == null) return;
    await call(
      'POST',
      '/v1/auth/logout',
      body: {'refresh_token': token},
      authorized: false,
    );
  }

  /// Asks for a sign-in code.
  ///
  /// Email is the identity that works today; the server also accepts
  /// `kind: 'phone'`, which is what launch in Tajikistan will use.
  Future<OtpRequested> requestOtp(String email, {String? locale}) async {
    final res = await call(
      'POST',
      '/v1/auth/otp/request',
      body: {
        'identity': {'kind': 'email', 'value': email},
        'locale': locale ?? _locale?.call() ?? 'ru',
      },
      authorized: false,
    );
    return _shaped(() => OtpRequested(
          devCode: res['dev_code'] as String?,
          resendAfter: (res['resend_after'] as num?)?.ceil(),
          expiresIn: (res['expires_in'] as num?)?.toInt(),
        ));
  }

  /// Signs this phone in.
  ///
  /// Can be repeated with the same [code] and [deviceId] and another
  /// [inviteCode] after the server refused the invitation. [deviceName] is not
  /// used: the phone says its own name.
  Future<({PublicUser user, AuthTokens tokens, bool isNewUser})> verifyOtp({
    required String email,
    required String code,
    required String deviceId,
    String? deviceName,
    String? inviteCode,
  }) async {
    final phone = await _phone();
    final name = phone?.name.trim() ?? '';
    final locale = _locale?.call();
    final source = phone?.attestationSource;
    final value = phone?.attestationValue;

    final res = await call(
      'POST',
      '/v1/auth/otp/verify',
      body: {
        'identity': {'kind': 'email', 'value': email},
        'code': code,
        'device': {
          'device_id': deviceId,
          'platform': phone?.platform ??
              (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android'),
          if (name.isNotEmpty) 'name': String.fromCharCodes(name.runes.take(40)),
          if (locale != null) 'locale': locale,
          if (source != null && value != null && value.isNotEmpty)
            'attestation': {'source': source, 'value': value},
        },
        if (inviteCode != null && inviteCode.isNotEmpty) 'invite_code': inviteCode,
      },
      authorized: false,
    );

    return _shaped(() {
      final by = res['invited_by'];
      return (
        user: PublicUser.fromJson(Map<String, dynamic>.from(res['user'] as Map)),
        tokens: AuthTokens.fromJson(
          Map<String, dynamic>.from(res['tokens'] as Map),
          invitedBy: by is Map ? PublicUser.fromJson(Map<String, dynamic>.from(by)) : null,
        ),
        isNewUser: res['is_new_user'] as bool? ?? false,
      );
    });
  }

  /// What this phone is, or null when it does not say: a sign-in does not wait
  /// for it.
  Future<PhoneInfo?> _phone() async {
    try {
      return await _about?.call().timeout(const Duration(seconds: 3));
    } catch (_) {
      return null;
    }
  }

  /// Hands the OS-issued push token to the server. Called after the user grants
  /// notification permission, and again whenever the platform rotates it or the
  /// person changes the language.
  Future<void> registerPushToken({
    required String deviceId,
    required String token,
    required String provider,
  }) async {
    final locale = _locale?.call();
    await call(
      'POST',
      '/v1/devices/push-token',
      body: {
        'device_id': deviceId,
        'token': token,
        'provider': provider,
        if (locale != null) 'locale': locale,
      },
    );
  }

  /// Turning notifications off, and what sign-out calls.
  Future<void> clearPushToken() async {
    await call('DELETE', '/v1/devices/push-token');
  }

  /// New words for this person's own message: its text, or the caption of its
  /// file. Gives the message as it now is.
  Future<Message> editMessage(String chatId, int seq, String text) async {
    final res = await call('PATCH', '/v1/chats/$chatId/messages/$seq', body: {'text': text});
    return _shaped(() => Message.fromJson(Map<String, dynamic>.from(res['message'] as Map)));
  }

  Future<void> deleteMessage(String chatId, int seq, {required bool forEveryone}) async {
    await takeAwayMessage(chatId, seq, forEveryone: forEveryone);
  }

  /// [deleteMessage] with what the server answers: the message as it now is, and
  /// for a deletion for oneself the number of it.
  Future<({Message message, int? hideSeq})> takeAwayMessage(
    String chatId,
    int seq, {
    required bool forEveryone,
  }) async {
    final res = await call(
      'DELETE',
      '/v1/chats/$chatId/messages/$seq',
      query: {'for': forEveryone ? 'everyone' : 'me'},
    );
    return _shaped(() => (
          message: Message.fromJson(Map<String, dynamic>.from(res['message'] as Map)),
          hideSeq: (res['hide_seq'] as num?)?.toInt(),
        ));
  }

  /// This person's own settings for a chat. Gives the chat as it now is.
  Future<ChatSummary> changeSettings(
    String chatId, {
    bool? muted,
    bool? pinned,
    bool? archived,
  }) async {
    final res = await call(
      'PATCH',
      '/v1/chats/$chatId/settings',
      body: {
        if (muted != null) 'muted': muted,
        if (pinned != null) 'pinned': pinned,
        if (archived != null) 'archived': archived,
      },
    );
    return _shaped(() => ChatSummary.fromJson(res));
  }

  /// What was changed or deleted in a chat since the two numbers this phone
  /// keeps for it. The `sync` frame asks the same over the socket.
  Future<Map<String, dynamic>> changes(
    String chatId, {
    required int changeSeq,
    required int hideSeq,
    int? upToSeq,
  }) =>
      call(
        'GET',
        '/v1/chats/$chatId/changes',
        query: {
          'change_seq': '$changeSeq',
          'hide_seq': '$hideSeq',
          if (upToSeq != null) 'up_to_seq': '$upToSeq',
        },
      );

  Future<List<ChatSummary>> listChats() async {
    final res = await call('GET', '/v1/chats');
    return _shaped(() => (res['chats'] as List<dynamic>)
        .map((c) => ChatSummary.fromJson(Map<String, dynamic>.from(c as Map)))
        .toList());
  }

  Future<ChatSummary> createDirectChat(String peerId) async {
    final res = await call(
      'POST',
      '/v1/chats',
      body: {'kind': 'direct', 'peer_id': peerId},
    );
    return _shaped(() => ChatSummary.fromJson(res));
  }

  Future<ChatSummary> createGroup({
    required String title,
    required List<String> memberIds,
    String? description,
  }) async =>
      (await openGroup(title: title, memberIds: memberIds, description: description)).chat;

  /// [createGroup], with the ids of those who could not be added. No reason
  /// comes with them.
  Future<({ChatSummary chat, List<String> refused})> openGroup({
    required String title,
    required List<String> memberIds,
    String? description,
  }) async {
    final res = await call(
      'POST',
      '/v1/chats',
      body: {
        'kind': 'group',
        'title': title,
        'member_ids': memberIds,
        if (description != null && description.isNotEmpty) 'description': description,
      },
    );
    return _shaped(() => (chat: ChatSummary.fromJson(res), refused: _refusedIn(res)));
  }

  static List<String> _refusedIn(Map<String, dynamic> res) {
    final refused = res['refused'];
    return refused is List ? refused.whereType<String>().toList() : const [];
  }

  /// A channel with no [username] stays private: subscribers are added, not
  /// found. With one, anybody who has the handle can join.
  Future<ChatSummary> createChannel({
    required String title,
    String? username,
    String? description,
    List<String> memberIds = const [],
  }) async {
    final res = await call(
      'POST',
      '/v1/chats',
      body: {
        'kind': 'channel',
        'title': title,
        'member_ids': memberIds,
        if (username != null && username.isNotEmpty) 'username': username.toLowerCase(),
        if (description != null && description.isNotEmpty) 'description': description,
      },
    );
    return _shaped(() => ChatSummary.fromJson(res));
  }

  Future<ChatSummary> joinChannel(String username) async {
    final res = await call(
      'POST',
      '/v1/chats/join',
      body: {'username': username.toLowerCase().replaceFirst('@', '')},
    );
    return _shaped(() => ChatSummary.fromJson(res));
  }

  /// Gives the ids of those who could not be added. No reason comes with them.
  Future<List<String>> addMembers(String chatId, List<String> userIds) async {
    final res = await call(
      'POST',
      '/v1/chats/$chatId/members',
      body: {'user_ids': userIds},
    );
    return _refusedIn(res);
  }

  /// Removing someone, or — when [userId] is your own — leaving.
  Future<void> removeMember(String chatId, String userId) async {
    await call('DELETE', '/v1/chats/$chatId/members/$userId');
  }

  Future<void> setRole(String chatId, String userId, String role) async {
    await call(
      'POST',
      '/v1/chats/$chatId/role',
      body: {'user_id': userId, 'role': role},
    );
  }

  /// Null leaves a field as it is, and an empty one takes it away. The name of a
  /// room cannot be taken away.
  Future<ChatSummary> updateChat(
    String chatId, {
    String? title,
    String? description,
    String? username,
    bool? newMembersSeeHistory,
  }) async {
    final res = await call(
      'PATCH',
      '/v1/chats/$chatId',
      body: {
        if (title != null) 'title': title,
        if (description != null) 'description': description.isEmpty ? null : description,
        if (username != null)
          'username': username.isEmpty ? null : username.toLowerCase().replaceFirst('@', ''),
        if (newMembersSeeHistory != null) 'new_members_see_history': newMembersSeeHistory,
      },
    );
    return _shaped(() => ChatSummary.fromJson(res));
  }

  Future<({List<ChatMember> members, int total})> listMembers(
    String chatId, {
    int limit = 100,
    int offset = 0,
  }) async {
    final res = await call(
      'GET',
      '/v1/chats/$chatId/members',
      query: {'limit': '$limit', 'offset': '$offset'},
    );
    return _shaped(() => (
          members: (res['members'] as List<dynamic>)
              .map((m) => ChatMember.fromJson(Map<String, dynamic>.from(m as Map)))
              .toList(),
          total: (res['total'] as num).toInt(),
        ));
  }

  /// Step one of sending an attachment: ask where to put the bytes.
  ///
  /// Authorisation happens here, before anything is uploaded — which is also
  /// why a channel subscriber gets refused at this point rather than after
  /// spending their data allowance on a video nobody will see.
  Future<UploadTicket> requestUpload({
    required String chatId,
    required String name,
    required String mime,
    required int size,
    bool thumbnail = false,
  }) async {
    final res = await call(
      'POST',
      '/v1/media/upload',
      body: {
        'chat_id': chatId,
        'name': name,
        'mime': mime,
        'size': size,
        'thumbnail': thumbnail,
      },
    );
    return _shaped(() => UploadTicket.fromJson(res));
  }

  /// A short-lived URL for reading an attachment back. Re-authorised every
  /// time, so leaving a group stops working immediately.
  Future<String> mediaUrl({required String chatId, required String key}) async {
    final res = await call(
      'GET',
      '/v1/media/url',
      query: {'chat_id': chatId, 'key': key},
    );
    return _shaped(() => res['url'] as String);
  }

  /// Deep backfill for scroll-back, and for clients too far behind to catch up
  /// on the socket. [beforeSeq] gives the page that ends just before it,
  /// [afterSeq] the one that begins just after it, and neither the newest.
  Future<({List<Message> messages, bool hasMore})> history(
    String chatId, {
    int? beforeSeq,
    int? afterSeq,
    int limit = 50,
  }) async {
    final res = await call(
      'GET',
      '/v1/chats/$chatId/messages',
      query: {
        'limit': '$limit',
        if (beforeSeq != null) 'before_seq': '$beforeSeq',
        if (afterSeq != null) 'after_seq': '$afterSeq',
      },
    );
    return _shaped(() => (
          messages: (res['messages'] as List<dynamic>)
              .map((m) => Message.fromJson(Map<String, dynamic>.from(m as Map)))
              .toList(),
          hasMore: res['has_more'] as bool,
        ));
  }
}

/// A ticket to upload one file, plus what the server decided about it.
///
/// `kind` comes back from the server rather than being guessed here: the server
/// classifies by mime type and refuses some outright, and a client that decided
/// for itself could label an executable as a photo.
class UploadTicket {
  const UploadTicket({
    required this.key,
    required this.url,
    required this.method,
    required this.headers,
    required this.kind,
    required this.maxSize,
  });

  final String key;
  final String url;
  final String method;
  final Map<String, String> headers;
  final String kind;
  final int maxSize;

  factory UploadTicket.fromJson(Map<String, dynamic> json) => UploadTicket(
        key: json['key'] as String,
        url: json['url'] as String,
        method: json['method'] as String? ?? 'PUT',
        headers: Map<String, String>.from(
          (json['headers'] as Map?) ?? const <String, String>{},
        ),
        kind: json['kind'] as String? ?? 'file',
        maxSize: (json['max_size'] as num?)?.toInt() ?? 0,
      );
}
