// The client keeping itself signed in.
//
// Access tokens last fifteen minutes. Everything here is about what happens at
// minute sixteen, which before this was: every request 401s, the socket
// reconnects forever against a token the gateway has already refused, and the
// only way out is for the user to sign out and back in.
//
// The single-flight test is the one worth keeping. The server *rotates* the
// refresh token on every use, so two concurrent refreshes do not merely waste
// a round trip — the second spends a token the first has already replaced, and
// the account is signed out. It happens only when several requests are in
// flight at once, which is to say only on a slow connection, which is to say
// only for the people this app is for.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:sakina/src/api_client.dart';

/// A server that refuses one named access token and accepts any other.
class _FakeServer {
  _FakeServer({required this.staleToken});

  final String staleToken;
  int refreshCalls = 0;
  int chatCalls = 0;
  String issued = 'access-2';

  /// Set to fail the rotation, standing in for a revoked or spent refresh
  /// token — the case where signing out is the only honest answer.
  bool refuseRefresh = false;

  /// What the rotation answers with instead, when set.
  FutureOr<http.Response> Function()? onRefresh;
  final refreshTokensSeen = <Object?>[];
  int logoutCalls = 0;

  http.Client get client => MockClient((request) async {
        if (request.url.path == '/v1/auth/refresh') {
          refreshCalls += 1;
          refreshTokensSeen.add((jsonDecode(request.body) as Map)['refresh_token']);
          final own = onRefresh;
          if (own != null) return own();
          if (refuseRefresh) {
            return http.Response(
              jsonEncode({'error': {'code': 'unauthorized', 'message': 'spent'}}),
              401,
            );
          }
          return http.Response(
            jsonEncode({
              'access_token': issued,
              'refresh_token': 'refresh-2',
              'expires_in': 900,
            }),
            200,
          );
        }

        if (request.url.path == '/v1/auth/logout') {
          logoutCalls += 1;
          return http.Response('', 204);
        }

        chatCalls += 1;
        if (request.headers['authorization'] == 'Bearer $staleToken') {
          return http.Response(
            jsonEncode({'error': {'code': 'unauthorized', 'message': 'expired'}}),
            401,
          );
        }
        return http.Response(jsonEncode({'chats': <dynamic>[]}), 200);
      });
}

void main() {
  test('an expired access token is rotated and the request retried', () async {
    final server = _FakeServer(staleToken: 'access-1');
    final api = ApiClient(baseUrl: 'http://test', client: server.client)
      ..accessToken = 'access-1'
      ..refreshToken = 'refresh-1';

    AuthTokens? rotated;
    api.onTokensRotated = (tokens) async => rotated = tokens;

    // Succeeds, rather than throwing, which is the whole point.
    await api.listChats();

    expect(server.refreshCalls, 1);
    expect(server.chatCalls, 2, reason: 'the original call and one retry');
    expect(rotated?.accessToken, 'access-2',
        reason: 'the rotated pair has to be handed out for persisting — the '
            'server rotates the refresh token, so an unsaved pair works once');
    expect(rotated?.refreshToken, 'refresh-2');
  });

  test('concurrent expiries rotate exactly once', () async {
    final server = _FakeServer(staleToken: 'access-1');
    final api = ApiClient(baseUrl: 'http://test', client: server.client)
      ..accessToken = 'access-1'
      ..refreshToken = 'refresh-1';

    await Future.wait([
      api.listChats(),
      api.listChats(),
      api.listChats(),
      api.listChats(),
    ]);

    expect(server.refreshCalls, 1,
        reason: 'a second rotation would spend the token the first was just '
            'granted, and sign the user out at random');
  });

  test('a refused refresh ends the session rather than looping', () async {
    final server = _FakeServer(staleToken: 'access-1')..refuseRefresh = true;
    final api = ApiClient(baseUrl: 'http://test', client: server.client)
      ..accessToken = 'access-1'
      ..refreshToken = 'dead';

    var expired = 0;
    api.onSessionExpired = (_) async => expired += 1;

    await expectLater(api.listChats(), throwsA(isA<ApiException>()));
    expect(expired, 1);
    expect(server.refreshCalls, 1, reason: 'tried once, not in a loop');
  });

  test('with no refresh token at all the session ends immediately', () async {
    final server = _FakeServer(staleToken: 'access-1');
    final api = ApiClient(baseUrl: 'http://test', client: server.client)
      ..accessToken = 'access-1';

    var expired = 0;
    api.onSessionExpired = (_) async => expired += 1;

    await expectLater(api.listChats(), throwsA(isA<ApiException>()));
    expect(expired, 1);
    expect(server.refreshCalls, 0, reason: 'nothing to rotate with');
  });

  final notTheEnd = <String, FutureOr<http.Response> Function()>{
    '503': () => http.Response(
          jsonEncode({'error': {'code': 'unavailable', 'message': 'later'}}),
          503,
        ),
    '429': () => http.Response(
          jsonEncode({
            'error': {'code': 'rate_limited', 'message': 'slower', 'retry_after': 5},
          }),
          429,
        ),
    'no connection': () => throw const SocketException('no route'),
    'a page of HTML': () => http.Response('<html>sign in to the network</html>', 200),
    'a page of HTML with status 401': () => http.Response('<html></html>', 401),
  };
  notTheEnd.forEach((name, answer) {
    test('a rotation answered with $name keeps the tokens for the next try', () async {
      final server = _FakeServer(staleToken: 'access-1')..onRefresh = answer;
      final api = ApiClient(baseUrl: 'http://test', client: server.client)
        ..accessToken = 'access-1'
        ..refreshToken = 'refresh-1';
      var expired = 0;
      api.onSessionExpired = (_) async => expired += 1;

      await expectLater(
        api.listChats(),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', isNot(401))),
      );
      expect(expired, 0);
      expect(api.refreshToken, 'refresh-1');

      server.onRefresh = null;
      await api.listChats();
      expect(server.refreshTokensSeen, ['refresh-1', 'refresh-1']);
      expect(api.refreshToken, 'refresh-2');
      expect(expired, 0);
    });
  });

  testWidgets('a rotation that is never answered keeps the tokens for the next try',
      (tester) async {
    final server = _FakeServer(staleToken: 'access-1')
      ..onRefresh = () => Completer<http.Response>().future;
    final api = ApiClient(baseUrl: 'http://test', client: server.client)
      ..accessToken = 'access-1'
      ..refreshToken = 'refresh-1';
    var expired = 0;
    api.onSessionExpired = (_) async => expired += 1;

    Object? failure;
    unawaited(api.listChats().then((_) {}, onError: (Object err) => failure = err));
    await tester.pump();
    await tester.pump(const Duration(seconds: 21));
    await tester.pump();
    expect(failure, isA<ApiException>().having((e) => e.code, 'code', 'timeout'));
    expect(expired, 0);

    server.onRefresh = null;
    await api.listChats();
    expect(server.refreshTokensSeen, ['refresh-1', 'refresh-1']);
  });

  test('a 401 ends the session once and says why', () async {
    final server = _FakeServer(staleToken: 'access-1')
      ..onRefresh = () => http.Response(
            jsonEncode({
              'error': {
                'code': 'unauthorized',
                'message': 'ended',
                'reason': 'other_device',
                'at': 1754553600000,
                'device_name': 'Redmi A3',
              },
            }),
            401,
          );
    final api = ApiClient(baseUrl: 'http://test', client: server.client)
      ..accessToken = 'access-1'
      ..refreshToken = 'refresh-1';
    final reasons = <ApiException>[];
    api.onSessionExpired = (why) async => reasons.add(why);

    await Future.wait([
      for (var i = 0; i < 4; i++)
        expectLater(api.listChats(), throwsA(isA<ApiException>())),
    ]);
    expect(await api.rotateTokensNow(), isFalse);
    expect(reasons, hasLength(1));
    expect(reasons.single.reason, 'other_device');
    expect(reasons.single.deviceName, 'Redmi A3');
    expect(reasons.single.at, DateTime.fromMillisecondsSinceEpoch(1754553600000));
    expect(server.refreshCalls, 1);
  });

  test('signing out from inside a rotation completes', () async {
    final server = _FakeServer(staleToken: 'access-1')..refuseRefresh = true;
    final api = ApiClient(baseUrl: 'http://test', client: server.client)
      ..accessToken = 'access-1'
      ..refreshToken = 'dead';
    final signedOut = Completer<void>();
    api.onSessionExpired = (_) async {
      // What the app does then: it asks the server for something once more.
      try {
        await api.clearPushToken();
      } on ApiException {
        // Refused, which is an answer too.
      }
      await api.logout();
      signedOut.complete();
    };
    await expectLater(api.listChats(), throwsA(isA<ApiException>()));
    await signedOut.future.timeout(const Duration(seconds: 5));
    expect(server.refreshCalls, 1);
  });

  test('a rotation that ends after signing out brings nobody back', () async {
    final answered = Completer<http.Response>();
    final server = _FakeServer(staleToken: 'access-1')..onRefresh = () => answered.future;
    final api = ApiClient(baseUrl: 'http://test', client: server.client)
      ..accessToken = 'access-1'
      ..refreshToken = 'refresh-1';
    var saved = 0;
    api.onTokensRotated = (_) async => saved += 1;
    final asked = expectLater(api.listChats(), throwsA(isA<ApiException>()));
    await Future<void>.delayed(Duration.zero);
    api
      ..accessToken = null
      ..refreshToken = null;
    answered.complete(http.Response(
      jsonEncode({'access_token': 'a', 'refresh_token': 'r', 'expires_in': 900}),
      200,
    ));
    await asked;
    expect(saved, 0);
    expect(api.refreshToken, isNull);
  });

  test('new tokens that could not be saved are still used', () async {
    final server = _FakeServer(staleToken: 'access-1');
    final api = ApiClient(baseUrl: 'http://test', client: server.client)
      ..accessToken = 'access-1'
      ..refreshToken = 'refresh-1'
      ..onTokensRotated = (_) async => throw StateError('full');
    await api.listChats();
    expect(api.refreshToken, 'refresh-2');
  });
}
