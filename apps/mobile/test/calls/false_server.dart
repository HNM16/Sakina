import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sakina/src/api_client.dart';

const base = 'https://api.test';
const token = 'access-token';

/// What the false server answers to one request.
typedef Answer = ({int status, Object? body});

Answer ok([Object? body = const <String, Object?>{}]) => (status: 200, body: body);
Answer created(Object? body) => (status: 201, body: body);
const Answer noContent = (status: 204, body: null);

Answer refusal(int status, String code, String message, [Map<String, Object?> more = const {}]) => (
      status: status,
      body: {
        'error': {'code': code, 'message': message, ...more},
      },
    );

/// A server that keeps every request and answers from a queue, the last answer
/// standing for all that come after it.
class FalseServer {
  FalseServer(List<Answer> answers) : _answers = [...answers] {
    client = MockClient((request) async {
      requests.add(request);
      final answer = _answers.length > 1 ? _answers.removeAt(0) : _answers.single;
      return http.Response.bytes(
        answer.body == null ? const [] : utf8.encode(jsonEncode(answer.body)),
        answer.status,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    api = ApiClient(baseUrl: base, client: client)..accessToken = token;
  }

  final List<Answer> _answers;
  final requests = <http.Request>[];
  late final http.Client client;
  late final ApiClient api;

  http.Request get only {
    expect(requests, hasLength(1));
    return requests.single;
  }

  /// Method and path with its query, as the document writes them.
  String get asked => line(only);

  static String line(http.Request r) =>
      '${r.method} ${r.url.path}${r.url.hasQuery ? '?${r.url.query}' : ''}';

  Object? get sent => only.body.isEmpty ? null : jsonDecode(only.body);
}

/// Every call of the two extensions is made with the sign-in.
void expectAuthorized(http.Request request) {
  expect(request.headers['authorization'], 'Bearer $token');
  expect(request.url.origin, base);
}

/// The call is refused: the code and status come through as the server sent
/// them.
Future<ApiException> expectRefused(
  Future<Object?> Function(ApiClient api) call,
  Answer answer,
) async {
  final server = FalseServer([answer]);
  final error = (answer.body as Map)['error'] as Map;
  try {
    await call(server.api);
    fail('nothing was thrown');
  } on ApiException catch (err) {
    expect(err.code, error['code']);
    expect(err.status, answer.status);
    return err;
  }
}

final tooMany = refusal(429, 'rate_limited', 'too many changes; try again later');
