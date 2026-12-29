import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api_account.dart';
import 'api_client.dart';
import 'chat_repository.dart';
import 'media_service.dart';
import 'models.dart';
import 'over.dart';
import 'still.dart';

/// This person's own account: what others see of them, the phones that are
/// signed in, and the invitation they can give.
///
/// Like [ChatRepository.people]: what was asked before is on the phone and is
/// given at once, and everything that asks the server throws [ApiException].
class AccountBook extends ChangeNotifier with QuietOnceOver, SaysWhenStill {
  AccountBook(this._repository);

  final ChatRepository _repository;
  ApiClient get _api => _repository.api;

  static const _kMe = 'me';
  static const _kInvite = 'invite';
  static const _kLink = 'link';

  Me? _me;
  Invite? _invite;
  String? _link;

  /// The link was given by the server in this run, and does not only come from
  /// an earlier one.
  bool _linkIsNew = false;

  /// A new invitation was asked for in this run.
  bool _madeInvite = false;
  bool _disposed = false;

  void _say() {
    if (!_disposed) notifyListeners();
  }

  static Map<String, dynamic> _map(Object? json) => Map<String, dynamic>.from(json! as Map);

  /// What the phone knows from before. Called by the repository at its start.
  Future<void> read() async {
    final store = _repository.store;
    final me = await store.kept(_kMe);
    if (me != null) _me ??= Me.fromJson(_map(me.json));
    final invite = await store.kept(_kInvite);
    if (invite != null) _invite ??= Invite.fromJson(_map(invite.json));
    final link = await store.kept(_kLink);
    if (link != null) _link ??= link.json as String;
    _say();
  }

  Future<void> _keep(String name, Object json) => _repository.store.keep(name, json, DateTime.now());

  // ------------------------------------------------------------------- the person

  /// The account as this phone last had it, or null when it was never asked.
  Me? get me => _me;

  Future<void>? _loading;

  Future<void> loadMe() => _loading ??= _loadMe().whenComplete(() {
        _loading = null;
      });

  Future<void> _loadMe() async => _take(await _api.me());

  /// The lists of the last [loadMe] stay when an answer carries none.
  Future<void> _take(Me next) async {
    _me = Me(
      user: next.user,
      about: next.about,
      devices: next.devices ?? _me?.devices,
      identities: next.identities ?? _me?.identities,
    );
    await _keep(_kMe, _me!.toJson());
    await _repository.takeMyself(_me!);
    _say();
  }

  /// Null leaves a field as it is; an empty [about] or [username] takes it
  /// away. A name cannot be empty.
  Future<void> change({String? name, String? about, String? username}) async {
    final changed = <String, Object?>{
      if (name != null) 'display_name': name.trim(),
      if (about != null) 'about': about.trim().isEmpty ? null : about.trim(),
      if (username != null) 'username': _handle(username),
    };
    if (changed.isEmpty) return;
    await _take(await _api.changeMe(changed));
  }

  static String? _handle(String typed) {
    final name = typed.trim().replaceFirst(RegExp('^@'), '').toLowerCase();
    return name.isEmpty ? null : name;
  }

  /// Null takes the photo away.
  Future<void> setPhoto(PickedMedia? photo) async {
    if (photo == null) {
      await _api.removeMyPhoto();
      final before = _me;
      if (before == null) return loadMe();
      final user = before.user;
      return _take(Me(
        user: PublicUser(
          id: user.id,
          displayName: user.displayName,
          username: user.username,
          kind: user.kind,
        ),
        about: before.about,
      ));
    }
    await _api.setMyPhoto(await _api.uploadPhoto(photo.file.path));
    // The key others see it by is the server's to say. The photo is up by now,
    // so an answer that does not come is not a failure of it.
    try {
      await loadMe();
    } on ApiException catch (err) {
      debugPrint('the account was not read after its photo (${err.code})');
    }
  }

  // ------------------------------------------------------------------- the phones

  /// The phones that are signed in, or null when they were never asked for.
  List<DeviceEntry>? get devices => _me?.devices;

  Future<void> loadDevices() => loadMe();

  /// Signs one phone out. 'code_required' when the server first wants a code:
  /// see `askDeviceCode`.
  Future<void> signOutDevice(String id, {String? code}) async {
    await _api.signOutDevice(id, code: code);
    await _withDevices((device) => device.id != id);
  }

  /// Signs every phone out but this one.
  Future<void> signOutOthers({String? code}) async {
    await _api.signOutOthers(code: code);
    try {
      await loadMe();
    } on ApiException catch (err) {
      debugPrint('the phones were not read again (${err.code})');
      final own = _repository.socket.deviceId;
      if (own != null) await _withDevices((device) => device.isPhone(own));
    }
  }

  /// Asks for the code that signing another phone out can need.
  Future<OtpRequested> askDeviceCode() => _api.askDeviceCode();

  Future<void> _withDevices(bool Function(DeviceEntry) stays) async {
    final me = _me;
    final devices = me?.devices;
    if (me == null || devices == null) return;
    await _take(Me(
      user: me.user,
      about: me.about,
      devices: devices.where(stays).toList(),
    ));
  }

  // --------------------------------------------------------------- the invitation

  /// The invitation to give away, or null when none was asked for. One without
  /// uses left is given when there is no other.
  Invite? get invite => _invite;

  Future<void>? _inviting;

  /// The newest invitation with uses left. When there is none the server is
  /// asked for one, once in a run: it gives the same as long as one can be used.
  Future<void> loadInvite() => _inviting ??= _loadInvite().whenComplete(() {
        _inviting = null;
      });

  Future<void> _loadInvite() async {
    final made = await _api.invites()
      ..sort((a, b) => _at(b).compareTo(_at(a)));
    var chosen = made.where((invite) => invite.remainingUses > 0).firstOrNull;
    if (chosen == null && !_madeInvite) {
      chosen = await _api.newInvite();
      _madeInvite = true;
    }
    chosen ??= made.firstOrNull ?? _invite;
    if (chosen == null) return;
    _invite = chosen;
    await _keep(_kInvite, chosen.toJson());
    _say();
  }

  static int _at(Invite invite) => invite.createdAt?.millisecondsSinceEpoch ?? 0;

  Future<String>? _linking;

  /// The token of this person's own link. Asked for once in a run; without a
  /// network the one from before serves.
  Future<String> linkToken() async {
    final known = _link;
    if (known != null && _linkIsNew) return known;
    try {
      return await (_linking ??= _askLink());
    } on ApiException catch (err) {
      if (known != null && const {'network', 'timeout'}.contains(err.code)) return known;
      rethrow;
    } finally {
      _linking = null;
    }
  }

  Future<String> _askLink() async {
    final token = await _api.myLink();
    _link = token;
    _linkIsNew = true;
    await _keep(_kLink, token);
    return token;
  }

  // ------------------------------------------------------------------ the arrival

  /// This account was made on this phone and has written to nobody yet.
  bool get newcomer =>
      (_repository.arrival?.newcomer ?? false) &&
      _repository.chats.every((chat) => !chat.answered);

  /// Whose invitation brought this person here, when it was on this phone.
  PublicUser? get invitedBy {
    final by = _repository.arrival?.invitedBy;
    return by == null ? null : _repository.person(by.id) ?? by;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
