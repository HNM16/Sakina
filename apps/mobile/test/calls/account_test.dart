import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/api_account.dart';
import 'package:sakina/src/api_client.dart';

import 'false_server.dart';

const user = {
  'id': 'u-me',
  'display_name': 'Некруз',
  'username': 'nekruz',
  'about': 'Душанбе',
  'avatar_key': null,
  'kind': 'human',
};

Map<String, Object?> device(String id) => {
      'id': id,
      'platform': 'android',
      'name': 'Redmi A3',
      'last_seen_at': 5000,
      'created_at': 1000,
      'signed_in_at': null,
    };

final meAnswer = {
  'user': user,
  'devices': [device('this-phone'), {'id': 7}, device('listed-2')],
  'identities': [
    {'kind': 'email', 'value': 'n@example.com', 'verified': true},
  ],
};

const summary = {
  'id': 'c-1',
  'kind': 'group',
  'title': 'Оила',
  'last_seq': 3,
  'read_up_to_seq': 3,
  'members': <Object>[],
};

final codeRequired = refusal(403, 'code_required', 'enter the code from the email');
final notAdmin = refusal(403, 'forbidden', 'only admins can do that');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('me', () {
    test('with its devices; this phone is found by its own id', () async {
      final server = FalseServer([ok(meAnswer)]);
      final me = await server.api.me();
      expect(server.asked, 'GET /v1/me');
      expectAuthorized(server.only);
      expect(me.user.displayName, 'Некруз');
      expect(me.about, 'Душанбе');
      expect(me.devices!.map((d) => d.id), ['this-phone', 'listed-2']);
      expect(me.devices!.where((d) => d.isPhone('THIS-PHONE')).single.name, 'Redmi A3');
      expect(me.devices!.first.signedInAt, isNull);
      expect(me.identities!.single.value, 'n@example.com');
    });

    test('devices alone', () async {
      final server = FalseServer([ok(meAnswer)]);
      expect(await server.api.devices(), hasLength(2));
      expect(server.asked, 'GET /v1/me');
    });
  });

  group('a change of the profile', () {
    test('sends only what is given', () async {
      final server = FalseServer([ok({'user': user})]);
      final me = await server.api.changeMe({'display_name': 'Некруз'});
      expect(server.asked, 'PATCH /v1/me');
      expect(server.sent, {'display_name': 'Некруз'});
      expectAuthorized(server.only);
      expect(me.about, 'Душанбе');
      expect(me.devices, isNull);
    });

    test('a null is sent as null', () async {
      final server = FalseServer([ok({'user': user})]);
      await server.api.changeMe({'about': null, 'username': null});
      expect(server.sent, {'about': null, 'username': null});
    });

    test('the refusals: an empty name, a taken @name, too often', () async {
      await expectRefused((api) => api.changeMe({'display_name': ' '}),
          refusal(400, 'bad_request', 'a name cannot be empty'));
      await expectRefused((api) => api.changeMe({'username': 'umed_k'}),
          refusal(409, 'conflict', '@umed_k is already taken'));
      await expectRefused((api) => api.changeMe({'about': 'x'}), tooMany);
    });
  });

  group('my link', () {
    test('is read, and replaced', () async {
      final get = FalseServer([ok({'token': 'abc'})]);
      expect(await get.api.myLink(), 'abc');
      expect(get.asked, 'GET /v1/me/link');

      final post = FalseServer([ok({'token': 'def'})]);
      expect(await post.api.newLink(), 'def');
      expect(post.asked, 'POST /v1/me/link');
      expectAuthorized(post.only);
    });

    test('a new one too often', () async {
      await expectRefused((api) => api.newLink(), tooMany);
    });
  });

  group('signing phones out', () {
    test('asks for a code, in a language', () async {
      final server = FalseServer([ok({'expires_in': 600, 'resend_after': 60})]);
      final said = await server.api.askDeviceCode(locale: 'tg');
      expect(server.asked, 'POST /v1/devices/code');
      expect(server.sent, {'locale': 'tg'});
      expect(said.resendAfter, 60);
      expect(said.expiresIn, 600);

      final plain = FalseServer([ok({'expires_in': 600, 'dev_code': '123456'})]);
      expect((await plain.api.askDeviceCode()).devCode, '123456');
      expect(plain.sent, <String, Object>{});
    });

    test('a code asked for too soon says how long', () async {
      final err = await expectRefused(
        (api) => api.askDeviceCode(),
        refusal(429, 'rate_limited', 'a code was already sent', {'retry_after': 40}),
      );
      expect(err.retryAfter, 40);
    });

    test('one phone, without a code and with one', () async {
      final bare = FalseServer([noContent]);
      await bare.api.signOutDevice('listed-2');
      expect(bare.asked, 'DELETE /v1/devices/listed-2');
      expect(bare.only.body, isEmpty);
      expectAuthorized(bare.only);

      final proven = FalseServer([noContent]);
      await proven.api.signOutDevice('listed-2', code: '123456');
      expect(proven.sent, {'code': '123456'});
    });

    test('every other phone, without a code and with one', () async {
      final bare = FalseServer([noContent]);
      await bare.api.signOutOthers();
      expect(bare.asked, 'DELETE /v1/devices/others');
      expect(bare.only.body, isEmpty);

      final proven = FalseServer([noContent]);
      await proven.api.signOutOthers(code: '123456');
      expect(proven.sent, {'code': '123456'});
    });

    test('code_required is given on as it is; so are 404 and 429', () async {
      await expectRefused((api) => api.signOutDevice('listed-2'), codeRequired);
      await expectRefused((api) => api.signOutOthers(), codeRequired);
      await expectRefused((api) => api.signOutDevice('nothing'),
          refusal(404, 'not_found', 'device not found'));
      await expectRefused((api) => api.signOutDevice('listed-2', code: '000000'),
          refusal(429, 'rate_limited', 'too many attempts; request a new code'));
    });
  });

  group('invitations', () {
    test('mine, and a new one', () async {
      final list = FalseServer([
        ok({
          'invites': [
            {'code': 'ABCD2345', 'remaining_uses': 2, 'note': null, 'created_at': 1000},
            {'code': 5},
          ],
        }),
      ]);
      final invites = await list.api.invites();
      expect(list.asked, 'GET /v1/auth/invites');
      expect(invites.single.remainingUses, 2);

      final made = FalseServer([created({'code': 'WXYZ6789', 'remaining_uses': 5})]);
      expect((await made.api.newInvite()).code, 'WXYZ6789');
      expect(made.asked, 'POST /v1/auth/invites');
      expectAuthorized(made.only);
    });

    test('none to be had', () async {
      await expectRefused((api) => api.newInvite(),
          refusal(429, 'rate_limited', 'members cannot invite right now'));
    });
  });

  group('photos', () {
    const channel = MethodChannel('sakina/phone');
    final asked = <Map<Object?, Object?>>[];
    String? failWith;

    final ticket = {
      'key': 'photo/new',
      'large': {
        'url': 'https://files.test/large',
        'method': 'PUT',
        'headers': {'content-type': 'image/jpeg', 'x-part': 'large'},
      },
      'small': {
        'url': 'https://files.test/small',
        'method': 'PUT',
        'headers': {'content-type': 'image/jpeg', 'x-part': 'small'},
      },
      'expires_in': 600,
    };

    setUp(() {
      asked.clear();
      failWith = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        final args = call.arguments as Map;
        asked.add(args);
        if (failWith != null) throw PlatformException(code: failWith!);
        final side = args['longestSide'] as int;
        return Uint8List.fromList(List.filled(side, side == 640 ? 1 : 2));
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    final file = '${Directory.systemTemp.path}/picture.jpg';

    test('two clean pictures, a new key, both uploaded', () async {
      final server = FalseServer([created(ticket), ok(null), ok(null)]);
      expect(await server.api.uploadPhoto(file), 'photo/new');

      expect(asked, [
        {'path': file, 'longestSide': 640, 'maxBytes': 150 * 1024},
        {'path': file, 'longestSide': 160, 'maxBytes': 15 * 1024},
      ]);
      expect(server.requests.map(FalseServer.line),
          ['POST /v1/photos', 'PUT /large', 'PUT /small']);
      final [post, large, small] = server.requests;
      expect(post.body, '{"size":640,"small_size":160}');
      expectAuthorized(post);
      expect(large.url.host, 'files.test');
      expect(large.headers['x-part'], 'large');
      expect(large.headers['content-type'], 'image/jpeg');
      expect(large.headers.containsKey('authorization'), isFalse);
      expect(large.bodyBytes, List.filled(640, 1));
      expect(small.bodyBytes, List.filled(160, 2));
    });

    test('a refused upload is upload_failed, and nothing is put up', () async {
      final server = FalseServer([created(ticket), (status: 403, body: null)]);
      await expectLater(
        server.api.uploadPhoto(file),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'upload_failed')
            .having((e) => e.toString(), 'message', isNot(contains('files.test')))),
      );
      expect(server.requests, hasLength(2));
    });

    test('the refusals of POST /v1/photos', () async {
      await expectRefused((api) => api.uploadPhoto(file),
          refusal(400, 'bad_request', 'the large photo may not exceed 150KB'));
      await expectRefused((api) => api.uploadPhoto(file),
          refusal(429, 'rate_limited', 'upload limit reached; try again later'));
    });

    test('a picture the phone cannot read or make small enough', () async {
      final server = FalseServer([created(ticket)]);
      failWith = 'unreadable';
      await expectLater(
        server.api.uploadPhoto(file),
        throwsA(isA<ApiException>()
            .having((e) => e.code, 'code', 'upload_failed')
            .having((e) => e.details['photo'], 'photo', 'unreadable')),
      );
      failWith = 'too_large';
      await expectLater(
        server.api.uploadPhoto(file),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'file_too_large')),
      );
      expect(server.requests, isEmpty);
    });

    test('mine is put up and taken down', () async {
      final put = FalseServer([ok({'user': user})]);
      await put.api.setMyPhoto('photo/new');
      expect(put.asked, 'PUT /v1/me/photo');
      expect(put.sent, {'key': 'photo/new'});
      expectAuthorized(put.only);

      final del = FalseServer([ok({'user': user})]);
      await del.api.removeMyPhoto();
      expect(del.asked, 'DELETE /v1/me/photo');

      await expectRefused((api) => api.setMyPhoto('photo/half'),
          refusal(400, 'bad_request', 'upload both files of the photo first'));
      await expectRefused((api) => api.removeMyPhoto(), tooMany);
    });

    test('a chat’s is put up and taken down', () async {
      final put = FalseServer([ok({...summary, 'avatar_key': 'photo/new'})]);
      final chat = await put.api.setChatPhoto('c-1', 'photo/new');
      expect(put.asked, 'PUT /v1/chats/c-1/photo');
      expect(put.sent, {'key': 'photo/new'});
      expect(chat.avatarKey, 'photo/new');
      expectAuthorized(put.only);

      final del = FalseServer([ok(summary)]);
      await del.api.removeChatPhoto('c-1');
      expect(del.asked, 'DELETE /v1/chats/c-1/photo');

      await expectRefused((api) => api.setChatPhoto('c-1', 'k'), notAdmin);
      await expectRefused((api) => api.setChatPhoto('d-1', 'k'),
          refusal(400, 'bad_request', 'a direct chat has no picture of its own'));
      await expectRefused((api) => api.removeChatPhoto('c-1'), notAdmin);
    });
  });
}
