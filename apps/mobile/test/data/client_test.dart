// The one door to the server: what comes out of it when something goes wrong,
// and what a phone says of itself when it signs in.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sakina/src/api_client.dart';
import 'package:sakina/src/phone.dart';

import 'support.dart';

ApiClient clientOf(
  FutureOr<http.Response> Function(http.Request request) answer, {
  Future<PhoneInfo> Function()? about,
}) =>
    ApiClient(
      baseUrl: 'https://test',
      client: MockClient((request) async => answer(request)),
      about: about,
      locale: () => 'tg',
    );

Future<ApiException> failureOf(Future<Object?> asked) async {
  try {
    await asked;
  } on ApiException catch (err) {
    return err;
  }
  throw StateError('it did not fail');
}

void main() {
  test('no connection is network, whatever the phone calls it', () async {
    for (final thrown in [
      const SocketException('no route'),
      http.ClientException('closed'),
      const HandshakeException('no'),
    ]) {
      final failure = await failureOf(clientOf((_) => throw thrown).call('GET', '/v1/me'));
      expect(failure.code, 'network');
      expect(failure.isNetwork, isTrue);
      expect(failure.status, 0);
    }
  });

  testWidgets('no answer within twenty seconds is timeout', (tester) async {
    ApiException? failure;
    final api = clientOf((_) => Completer<http.Response>().future);
    unawaited(failureOf(api.call('GET', '/v1/me')).then((err) => failure = err));
    await settle(tester, const Duration(seconds: 19));
    expect(failure, isNull);
    await settle(tester, const Duration(seconds: 1));
    expect(failure?.code, 'timeout');
    expect(failure?.isNetwork, isTrue);
  });

  test('an answer that is not JSON is told by its number', () async {
    for (final (status, code) in [
      (200, 'bad_answer'),
      (404, 'bad_answer'),
      (413, 'payload_too_large'),
      (426, 'update_required'),
      (429, 'rate_limited'),
      (502, 'internal'),
    ]) {
      final failure = await failureOf(
        clientOf((_) => http.Response('<html>hello</html>', status,
            headers: {'retry-after': '30'})).call('GET', '/v1/me'),
      );
      expect(failure.code, code);
      expect(failure.status, status);
      if (status == 429) expect(failure.retryAfter, 30);
    }
  });

  test('a refusal keeps the code, the status and every other field', () async {
    final failure = await failureOf(
      clientOf((_) => refusal(429, 'rate_limited', {'retry_after': 12, 'left': 0}))
          .call('GET', '/v1/me'),
    );
    expect(failure.code, 'rate_limited');
    expect(failure.status, 429);
    expect(failure.retryAfter, 12);
    expect(failure.left, 0);
    expect(failure.details, {'retry_after': 12, 'left': 0});
  });

  test('a 204 is an empty answer', () async {
    expect(await clientOf((_) => http.Response('', 204)).call('DELETE', '/v1/x'), isEmpty);
  });

  test('signing in says the platform, the name, the language and the attestation',
      () async {
    final bodies = <Json>[];
    FutureOr<http.Response> server(http.Request request) {
      bodies.add(jsonDecode(request.body) as Json);
      return answer({
        'user': user(me),
        'tokens': {'access_token': 'a', 'refresh_token': 'r', 'expires_in': 900},
        'is_new_user': true,
        'invited_by': user(them),
      });
    }

    final signedIn = await clientOf(
      server,
      about: () async => PhoneInfo(
        platform: 'ios',
        name: 'i' * 60,
        attestationSource: 'ios_vendor_id',
        attestationValue: 'vendor',
      ),
    ).verifyOtp(email: 'a@b.tj', code: '111111', deviceId: 'device', inviteCode: 'ABCD');
    expect(bodies.single['device'], {
      'device_id': 'device',
      'platform': 'ios',
      'name': 'i' * 40,
      'locale': 'tg',
      'attestation': {'source': 'ios_vendor_id', 'value': 'vendor'},
    });
    expect(bodies.single['invite_code'], 'ABCD');
    expect(signedIn.isNewUser, isTrue);
    expect(signedIn.tokens.invitedBy?.id, them);

    // A phone that says nothing about itself signs in too.
    await clientOf(server, about: () async => throw StateError('nothing'))
        .verifyOtp(email: 'a@b.tj', code: '111111', deviceId: 'device');
    expect(
      (bodies.last['device'] as Map).keys,
      unorderedEquals(['device_id', 'platform', 'locale']),
    );
  });

  test('asking for a code gives the seconds until the next one', () async {
    final asked = await clientOf(
      (_) => answer({'resend_after': 60, 'expires_in': 600, 'dev_code': '111111'}),
    ).requestOtp('a@b.tj');
    expect(asked.resendAfter, 60);
    expect(asked.expiresIn, 600);
    expect(asked.devCode, '111111');
  });
}
