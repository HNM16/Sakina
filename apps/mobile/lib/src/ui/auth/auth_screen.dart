// The way in: language, address, the code of the letter, an invitation where one
// is needed, and the name of a new account. Each is a page over the last one,
// and Back goes one step back with what was typed still there.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../api_client.dart';
import '../../models.dart';
import '../../session.dart';
import '../page_route.dart';
import 'address_page.dart';
import 'ended_page.dart';
import 'language_page.dart';
import 'name_page.dart';
import 'sign_in.dart';

/// Sign-in by email address. Its pages have a navigator of their own, so that
/// all of them go when somebody is signed in.
///
/// Email rather than phone for now, because the team cannot receive +992 SMS
/// from outside Tajikistan. The server treats it as one identity kind among
/// several, so signing in by phone number later is a second button, not a
/// second way through.
class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.api,
    required this.session,
    required this.onSignedIn,
    required this.onLanguageChanged,
    this.ended,
  });

  /// Why the last sign-in is over, when there is something to say about it.
  final ApiException? ended;

  final ApiClient api;
  final Session session;

  /// The sign-in is saved. [newcomer]: the account was made just now.
  /// [invitedBy]: whose invitation it was.
  final void Function({required bool newcomer, PublicUser? invitedBy}) onSignedIn;

  /// Applied immediately, so the rest of sign-up is already in the language
  /// the user just picked. Persisted by the app, and changeable afterwards in
  /// Profile.
  final Future<void> Function(String? code) onLanguageChanged;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _pages = GlobalKey<NavigatorState>();

  late final _signIn = SignIn(
    api: widget.api,
    session: widget.session,
    onSignedIn: ({required newcomer, invitedBy}) =>
        widget.onSignedIn(newcomer: newcomer, invitedBy: invitedBy),
    onLanguageChanged: (code) => widget.onLanguageChanged(code),
  );

  @override
  void initState() {
    super.initState();
    unawaited(_signIn.recall(ended: widget.ended != null));
  }

  @override
  void didUpdateWidget(AuthScreen old) {
    super.didUpdateWidget(old);
    final ended = widget.ended;
    if (ended == null || identical(ended, old.ended)) return;
    unawaited(_signIn.recall(ended: true));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_pages.currentState?.push<void>(_endedRoute(ended)));
    });
  }

  @override
  void dispose() {
    _signIn.dispose();
    super.dispose();
  }

  Route<void> _addressRoute() =>
      SakinaPageRoute(builder: (_) => AddressPage(signIn: _signIn));

  Route<void> _endedRoute(ApiException ended) => SakinaPageRoute(
        builder: (_) => isBanned(ended) ? const BannedPage() : EndedPage(ended: ended),
      );

  Future<void> _pick(String code) async {
    await widget.onLanguageChanged(code);
    if (!mounted) return;
    unawaited(_pages.currentState?.push<void>(_addressRoute()));
  }

  /// The language is asked only where none was chosen on this phone, and stays
  /// one step back from the address. Somebody who closed the app at the question
  /// for their name is asked it again, and nothing before it.
  List<Route<void>> _first(NavigatorState navigator, String _) {
    if (_signIn.resume()) {
      return [SakinaPageRoute(builder: (_) => NamePage(signIn: _signIn))];
    }
    final ended = widget.ended;
    return [
      SakinaPageRoute(
        builder: (_) => LanguagePage(onPick: (code) => unawaited(_pick(code))),
      ),
      if (widget.session.language != null || ended != null) _addressRoute(),
      if (ended != null) _endedRoute(ended),
    ];
  }

  @override
  Widget build(BuildContext context) => HeroControllerScope.none(
        child: NavigatorPopHandler(
          onPopWithResult: (_) => unawaited(_pages.currentState?.maybePop()),
          child: Navigator(
            key: _pages,
            onGenerateInitialRoutes: _first,
          ),
        ),
      );
}
