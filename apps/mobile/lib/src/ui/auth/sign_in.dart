// What the pages of sign-in remember between them, and what they ask the server.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../account_models.dart';
import '../../api_client.dart';
import '../../models.dart';
import '../../session.dart';

/// The clock the wait for a new code is counted by. A test puts its own here.
@visibleForTesting
DateTime Function() signInNow = DateTime.now;

/// The address this phone last signed in with, so that somebody whose phone was
/// signed out finds it filled in.
const _lastAddress = 'arrival.last_address';

/// What a sign-in that went through gave. [nameless]: they are asked for a name
/// before they go on. A new account is, and so is one that never got as far.
typedef SignedIn = ({
  bool newcomer,
  bool nameless,
  PublicUser user,
  PublicUser? invitedBy,
});

/// One way through sign-in. It lives as long as the sign-in page does, so that
/// Back and the pages keep what was typed.
class SignIn {
  SignIn({
    required this.api,
    required this.session,
    required this.onSignedIn,
    required this.onLanguageChanged,
  });

  final ApiClient api;
  final Session session;
  final void Function({required bool newcomer, PublicUser? invitedBy}) onSignedIn;
  final Future<void> Function(String? code) onLanguageChanged;

  final address = TextEditingController();
  final code = TextEditingController();
  final invite = TextEditingController();

  /// The address a code was last sent to.
  String? sentTo;

  /// When another code may be asked for.
  DateTime? canAskAt;

  /// The code a test server says it sent.
  String? devCode;

  /// How often the code that is out has not fitted.
  int wrong = 0;

  /// The code that is out has not fitted five times: the server takes no other
  /// try with it.
  static const tries = 5;

  SignedIn? signedIn;
  bool _told = false;

  /// Fills in the address for somebody whose sign-in was ended, and forgets it
  /// for anybody else.
  Future<void> recall({required bool ended}) async {
    final known = session.email;
    if (ended && known != null && address.text.isEmpty) address.text = known;
    final prefs = await SharedPreferences.getInstance();
    if (!ended) {
      await prefs.remove(_lastAddress);
      return;
    }
    final kept = prefs.getString(_lastAddress);
    if (kept != null && address.text.isEmpty) address.text = kept;
  }

  /// Seconds until a new code may be asked for.
  int get wait {
    final at = canAskAt;
    if (at == null) return 0;
    return math.max(0, (at.difference(signInNow()).inMilliseconds / 1000).ceil());
  }

  /// No new code may be asked for in the next [seconds].
  void holdFor(int seconds) =>
      canAskAt = signInNow().add(Duration(seconds: math.max(0, seconds)));

  /// A code went to this address less than the server's wait ago: it is not
  /// asked for again.
  bool isOnItsWay(String email) => sentTo == email && wait > 0;

  /// Asks for a code for [email]. A code that is already on its way counts as
  /// sent, with the time that is left.
  Future<void> ask(String email, {required String locale}) async {
    try {
      final asked = await api.requestOtp(email, locale: locale);
      _sent(email, asked.resendAfter, asked.devCode);
    } on ApiException catch (err) {
      if (!err.codeIsOnItsWay) rethrow;
      _sent(email, err.retryAfter, null);
    }
  }

  void _sent(String email, int? seconds, String? dev) {
    sentTo = email;
    holdFor(seconds ?? 0);
    devCode = dev;
    wrong = 0;
    code.text = dev ?? '';
    code.selection = TextSelection(baseOffset: 0, extentOffset: code.text.length);
  }

  /// Signs in with the code of the letter, and saves the sign-in.
  Future<SignedIn> verify(String digits, {String? inviteCode}) async {
    final result = await api.verifyOtp(
      email: sentTo!,
      code: digits,
      deviceId: session.deviceId,
      inviteCode: inviteCode,
    );
    await session.save(
      accessToken: result.tokens.accessToken,
      refreshToken: result.tokens.refreshToken,
      user: result.user,
    );
    await session.setEmail(sentTo!);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastAddress, sentTo!);
    _keepSignedIn();
    final nameless = result.isNewUser || result.user.displayName.trim().isEmpty;
    if (nameless) {
      await session.setNameless(Arrival(
        newcomer: result.isNewUser,
        invitedBy: result.tokens.invitedBy,
      ));
    }
    return signedIn = (
      newcomer: result.isNewUser,
      nameless: nameless,
      user: result.user,
      invitedBy: result.tokens.invitedBy,
    );
  }

  /// The name is asked before the app takes over, so this much of keeping signed
  /// in is needed here already.
  void _keepSignedIn() => api
    ..accessToken = session.accessToken
    ..refreshToken = session.refreshToken
    ..onTokensRotated = (tokens) => session.updateTokens(
          accessToken: tokens.accessToken,
          refreshToken: tokens.refreshToken,
        );

  /// Goes on at the question for a name, where the app was closed before it was
  /// answered. False: there is no such question.
  bool resume() {
    final arrival = session.nameless;
    if (arrival == null || !session.isAuthenticated) return false;
    _keepSignedIn();
    signedIn = (
      newcomer: arrival.newcomer,
      nameless: true,
      user: PublicUser(
        id: session.userId!,
        displayName: session.displayName ?? '',
      ),
      invitedBy: arrival.invitedBy,
    );
    return true;
  }

  /// The sign-in ended before a name was said: it begins again.
  Future<void> lapse() async {
    signedIn = null;
    api
      ..accessToken = null
      ..refreshToken = null;
    await session.clear();
  }

  /// Hands over to the app. Once.
  void finish() {
    final done = signedIn;
    if (done == null || _told) return;
    _told = true;
    unawaited(session.setNameless(null));
    onSignedIn(newcomer: done.newcomer, invitedBy: done.invitedBy);
  }

  void dispose() {
    address.dispose();
    code.dispose();
    invite.dispose();
  }
}

/// The server has closed the way in for this person or this phone.
bool isBanned(ApiException err) =>
    err.reason == 'banned' ||
    err.message.contains('has been suspended') ||
    err.message.contains('not allowed to use Sakina');

/// What is wrong with an address before the server is asked, as the key of its
/// sentence, or null.
String? addressFault(String email) {
  if (email.isEmpty) return 'arrival.address.error.empty';
  if (RegExp(r'[\u0400-\u04FF]').hasMatch(email)) {
    return 'arrival.address.error.letters';
  }
  if (RegExp(r'^\+?[\d\s()-]{7,}$').hasMatch(email)) {
    return 'arrival.address.error.phone';
  }
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s.]+$').hasMatch(email)) {
    return 'arrival.address.error.format';
  }
  return null;
}

/// A wait as minutes and seconds: 1:00, 0:59.
String waitClock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
