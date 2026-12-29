/// Your own account: name, link, photo, signed-in phones and invitations.
/// Everything goes through [ApiClient.call]; the files of a photo go straight
/// to storage with [ApiClient.client].
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'account_models.dart';
import 'api_client.dart';
import 'models.dart';
import 'phone.dart';

export 'account_models.dart';

/// The two sizes of a photo, as the server takes them.
const photoLargeSide = 640;
const photoLargeBytes = 150 * 1024;
const photoSmallSide = 160;
const photoSmallBytes = 15 * 1024;

const _uploadTimeout = Duration(seconds: 60);

/// The fields `PATCH /v1/me` takes.
const _profileFields = {'display_name', 'about', 'username'};

String _segment(String value) => Uri.encodeComponent(value);

Map<String, dynamic>? _proof(String? code) => code == null ? null : {'code': code};

extension SakinaAccount on ApiClient {
  Future<Me> me() async {
    final res = await call('GET', '/v1/me');
    return readAnswer(res, Me.fromJson);
  }

  /// Saves the fields in [changed] and only those: `display_name`, `about`,
  /// `username`. A null `about` clears it, a null `username` gives the @name up.
  /// The answer carries no lists; see [Me.devices].
  Future<Me> changeMe(Map<String, Object?> changed) async {
    assert(changed.keys.every(_profileFields.contains), 'a field a profile does not have');
    final res = await call('PATCH', '/v1/me', body: Map<String, dynamic>.of(changed));
    return readAnswer(res, Me.fromJson);
  }

  /// The token of your own link. The app builds the address round it.
  Future<String> myLink() async {
    final res = await call('GET', '/v1/me/link');
    return readAnswer(res, (json) => json['token'] as String);
  }

  /// A new token; the old link stops working at once.
  Future<String> newLink() async {
    final res = await call('POST', '/v1/me/link');
    return readAnswer(res, (json) => json['token'] as String);
  }

  /// The phones signed in; [DeviceEntry.isPhone] finds this one.
  Future<List<DeviceEntry>> devices() async {
    final res = await call('GET', '/v1/me');
    return readList(res['devices'], DeviceEntry.fromJson);
  }

  /// Asks for the emailed code that signing other phones out can need. The
  /// answer says how long to wait before asking again.
  Future<OtpRequested> askDeviceCode({String? locale}) async {
    final res = await call(
      'POST',
      '/v1/devices/code',
      body: {if (locale != null) 'locale': locale},
    );
    return OtpRequested(
      devCode: res['dev_code'] is String ? res['dev_code'] as String : null,
      resendAfter: res['resend_after'] is num ? (res['resend_after'] as num).toInt() : null,
      expiresIn: res['expires_in'] is num ? (res['expires_in'] as num).toInt() : null,
    );
  }

  /// Signs out one phone, by its id in the list. When the server answers
  /// `code_required`, ask with [askDeviceCode] and call again with [code].
  Future<void> signOutDevice(String id, {String? code}) async {
    await call('DELETE', '/v1/devices/${_segment(id)}', body: _proof(code));
  }

  /// Signs out every phone but this one; [code] as for [signOutDevice].
  Future<void> signOutOthers({String? code}) async {
    await call('DELETE', '/v1/devices/others', body: _proof(code));
  }

  /// Every invitation you have made, used ones too.
  Future<List<Invite>> invites() async {
    final res = await call('GET', '/v1/auth/invites');
    return readList(res['invites'], Invite.fromJson);
  }

  /// Your invitation: the same one until all its uses are taken.
  Future<Invite> newInvite() async {
    final res = await call('POST', '/v1/auth/invites');
    return readAnswer(res, Invite.fromJson);
  }

  /// Makes the two sizes of the picture at [path], uploads both and gives the
  /// key to put up with [setMyPhoto] or [setChatPhoto]. A new key each time.
  Future<String> uploadPhoto(String path) async {
    final large = await _picture(path, photoLargeSide, photoLargeBytes);
    final small = await _picture(path, photoSmallSide, photoSmallBytes);

    final res = await call(
      'POST',
      '/v1/photos',
      body: {'size': large.length, 'small_size': small.length},
    );
    final ticket = readAnswer(
      res,
      (json) => (
        key: json['key'] as String,
        large: _Put.fromJson(Map<String, dynamic>.from(json['large'] as Map)),
        small: _Put.fromJson(Map<String, dynamic>.from(json['small'] as Map)),
      ),
    );
    await _upload(ticket.large, large);
    await _upload(ticket.small, small);
    return ticket.key;
  }

  Future<void> setMyPhoto(String key) async {
    await call('PUT', '/v1/me/photo', body: {'key': key});
  }

  Future<void> removeMyPhoto() async {
    await call('DELETE', '/v1/me/photo');
  }

  Future<ChatSummary> setChatPhoto(String chatId, String key) async {
    final res = await call('PUT', '/v1/chats/${_segment(chatId)}/photo', body: {'key': key});
    return readAnswer(res, ChatSummary.fromJson);
  }

  Future<ChatSummary> removeChatPhoto(String chatId) async {
    final res = await call('DELETE', '/v1/chats/${_segment(chatId)}/photo');
    return readAnswer(res, ChatSummary.fromJson);
  }

  /// One size of a photo, made by the phone. A picture it cannot read is
  /// `upload_failed` with `photo: unreadable` in the details.
  Future<Uint8List> _picture(String path, int side, int bytes) async {
    try {
      return await Phone.cleanJpeg(path: path, longestSide: side, maxBytes: bytes);
    } on PlatformException catch (err) {
      if (err.code == 'too_large') {
        throw const ApiException('file_too_large', 'the picture could not be made small enough');
      }
      throw const ApiException('upload_failed', 'the picture could not be read',
          details: {'photo': 'unreadable'});
    } on MissingPluginException {
      throw const ApiException('upload_failed', 'this machine cannot prepare pictures');
    }
  }

  Future<void> _upload(_Put to, Uint8List bytes) async {
    final int status;
    try {
      final request = http.Request(to.method, Uri.parse(to.url))
        ..headers.addAll(to.headers)
        ..bodyBytes = bytes;
      onPhotoBytes?.call(bytes.length);
      final answer = await client.send(request).timeout(_uploadTimeout);
      await answer.stream.drain<void>().timeout(_uploadTimeout);
      status = answer.statusCode;
    } on TimeoutException {
      throw const ApiException('timeout', 'the upload took too long');
    } catch (_) {
      // Not repeated in the message: it can carry the address.
      throw const ApiException('network', 'the upload did not go through');
    }
    if (status >= 300) {
      throw ApiException('upload_failed', 'storage refused the photo', status: status);
    }
  }
}

/// Where one file of a photo is put.
class _Put {
  const _Put({required this.url, required this.method, required this.headers});

  final String url;
  final String method;
  final Map<String, String> headers;

  factory _Put.fromJson(Map<String, dynamic> json) => _Put(
        url: json['url'] as String,
        method: json['method'] as String? ?? 'PUT',
        headers: Map<String, String>.from((json['headers'] as Map?) ?? const {}),
      );
}
