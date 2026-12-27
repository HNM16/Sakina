import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../api_client.dart';
import '../../l10n.dart';
import '../../l10n_problems.dart';
import '../../layout.dart';
import '../../session.dart';
import '../../theme.dart';

/// Two steps: address, then the six-digit code.
///
/// Email rather than phone for now, because the team cannot receive +992 SMS
/// from outside Tajikistan. The server treats it as one identity kind among
/// several, so adding "continue with phone number" later is a second button,
/// not a second flow.
///
/// Three of Nielsen's heuristics do real work on this screen and are worth
/// naming, because sign-in is where a messenger loses people before it has ever
/// shown them anything:
///
///  - **User control and freedom** (#3). Every step has a way back, by the
///    button and by the phone's Back, and what was typed stays. A typo'd
///    address with no way back is a dead end, and a dead end on the first screen
///    is an uninstall.
///  - **Recognition rather than recall** (#6). The code step shows which address
///    the code went to, so nobody has to remember what they typed thirty
///    seconds ago in a different app.
///  - **Error prevention** (#5). The address is checked for shape before the
///    request goes out, so the common mistake is caught without a round trip.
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
  final VoidCallback onSignedIn;

  /// Applied immediately, so the rest of sign-up is already in the language
  /// the user just picked. Persisted by the app, and changeable afterwards in
  /// Profile.
  final Future<void> Function(String? code) onLanguageChanged;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

enum _Step { language, address, code }

class _AuthScreenState extends State<AuthScreen> with WidgetsBindingObserver {
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _inviteController = TextEditingController();

  /// Asked once, before anything else.
  ///
  /// Everything after this screen is text the user has to read, so the language
  /// is the first thing worth knowing. Someone who has already chosen — on this
  /// install or a previous sign-in, since the choice survives sign-out — skips
  /// straight past it.
  late _Step _step =
      widget.session.language == null ? _Step.language : _Step.address;
  bool _busy = false;
  String? _error;
  bool _needsInvite = false;
  String? _inviteError;

  /// The address a code was last sent to.
  String? _sentTo;

  /// The address the wait below belongs to.
  String? _waitingFor;

  /// Seconds until a new code may be asked for.
  int _wait = 0;
  DateTime? _waitEnds;
  Timer? _ticking;

  /// A second code has just gone out.
  bool _resent = false;

  /// Why the last sign-in ended has been read: the person has moved on.
  bool _endedRead = false;

  String get _email => _emailController.text.trim();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticking?.cancel();
    _emailController.dispose();
    _codeController.dispose();
    _inviteController.dispose();
    super.dispose();
  }

  /// The clock stands still while the app is away, and the wait does not.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ends = _waitEnds;
    if (state != AppLifecycleState.resumed || ends == null || _wait == 0) return;
    final left = (ends.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    setState(() => _wait = math.max(0, math.min(_wait, left)));
  }

  void _countDown(int? seconds, String email) {
    _ticking?.cancel();
    _wait = math.max(0, seconds ?? 0);
    _waitingFor = email;
    _waitEnds = DateTime.now().add(Duration(seconds: _wait));
    if (_wait == 0) return;
    _ticking = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_wait <= 1) timer.cancel();
      setState(() => _wait = math.max(0, _wait - 1));
    });
  }

  bool get _emailLooksValid {
    final value = _email;
    final at = value.lastIndexOf('@');
    return at > 0 && at < value.length - 1 && value.substring(at).contains('.');
  }

  /// The button under the address.
  Future<void> _continueWithEmail() async {
    if (_busy) return;
    if (!_emailLooksValid) {
      setState(() => _error = L10n.of(context).t('email_invalid'));
      return;
    }
    // A code is already on its way to this address: back to where it is typed.
    if (_email == _sentTo && _email == _waitingFor && _wait > 0) {
      setState(() {
        _step = _Step.code;
        _endedRead = true;
        _error = null;
      });
      return;
    }
    await _requestCode();
  }

  Future<void> _requestCode({bool again = false}) async {
    final l10n = L10n.of(context);
    final email = _email;
    setState(() {
      _busy = true;
      _error = null;
      _resent = false;
    });

    try {
      final locale = Localizations.localeOf(context).languageCode;
      final asked = await widget.api.requestOtp(email, locale: locale);
      if (!mounted) return;
      setState(() {
        if (again || email != _sentTo) _codeController.clear();
        _sentTo = email;
        _step = _Step.code;
        _endedRead = true;
        _resent = again;
        _countDown(asked.resendAfter, email);
        // Present only while the server runs a stub provider, so the app is
        // testable before any email vendor is wired up.
        final devCode = asked.devCode;
        if (devCode != null) _codeController.text = devCode;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        // The code is on its way to this address already: what is left to do is
        // to type it.
        if (err is ApiException && err.codeIsOnItsWay) {
          _sentTo = email;
          _step = _Step.code;
          _endedRead = true;
          _countDown(err.retryAfter, email);
          return;
        }
        _error = l10n.problem(err);
        if (err is ApiException && err.retryAfter != null) {
          _countDown(err.retryAfter, email);
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_busy) return;
    final l10n = L10n.of(context);
    setState(() {
      _busy = true;
      _error = null;
      _inviteError = null;
      _resent = false;
    });

    try {
      final result = await widget.api.verifyOtp(
        email: _email,
        code: _codeController.text.trim(),
        deviceId: widget.session.deviceId,
        inviteCode: _inviteController.text.trim(),
      );

      await widget.session.save(
        accessToken: result.tokens.accessToken,
        refreshToken: result.tokens.refreshToken,
        user: result.user,
      );
      await widget.session.setEmail(_email);

      widget.api.accessToken = result.tokens.accessToken;
      widget.onSignedIn();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        // The server only reveals invite-only status at verify time, so the
        // field appears exactly when it becomes relevant. The code from the
        // email stays as typed for the next try.
        if (err is ApiException && err.invite != null) {
          _needsInvite = true;
          _inviteError = l10n.problem(err);
        } else {
          _error = l10n.problem(err);
          if (err is ApiException && err.retryAfter != null) {
            _countDown(err.retryAfter, _email);
          }
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// One step back, keeping what was typed.
  void _back() {
    if (_busy) return;
    setState(() {
      _step = _step == _Step.code ? _Step.address : _Step.language;
      _error = null;
      _resent = false;
    });
  }

  Future<void> _chooseLanguage(String code) async {
    await widget.onLanguageChanged(code);
    if (!mounted) return;
    setState(() => _step = _Step.address);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final first = _step == _Step.language;

    return PopScope(
      canPop: first,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: first
            ? null
            : AppBar(
                // The escape hatch. Without it a mistyped address is
                // unrecoverable.
                leading: IconButton(
                  icon: const BackButtonIcon(),
                  tooltip: l10n.t('kit.back'),
                  onPressed: _busy ? null : _back,
                ),
                title: _step == _Step.code ? Text(l10n.t('code_title')) : null,
              ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: switch (_step) {
                      _Step.language => _languageStep(),
                      _Step.address => _addressStep(l10n),
                      _Step.code => _codeStep(l10n),
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Pick a language, before the app has asked you to read anything.
  ///
  /// Three decisions here are the screen rather than decoration on it.
  ///
  /// **The heading is in all three languages at once.** Everywhere else in the
  /// app a heading can assume a language; this is the one screen where it
  /// cannot, because the person reading it has by definition not said yet.
  ///
  /// **No flags.** A flag is a country and this is a language: Russian is not
  /// only Russia, and Tajik is written in Cyrillic here and in Perso-Arabic
  /// across the border. A flag would be wrong information rather than
  /// decoration that happens to be redundant.
  ///
  /// **One tap commits and moves on.** A confirm button would be a second step
  /// asking someone to confirm that they can read — and the tap on your own
  /// language is not an ambiguous gesture.
  List<Widget> _languageStep() {
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final text = Theme.of(context).textTheme;
    final active = widget.session.language ??
        Localizations.localeOf(context).languageCode;

    return [
      const Center(child: ChorkhonaMark(size: 56)),
      SizedBox(height: layout.gap * 1.5),
      Text(
        // "Язык · Забон · Language", assembled from the same key resolved in
        // each locale — so it stays correct if the wording is ever revised.
        L10n.supportedLocales
            .map((locale) => L10n(locale).t('you.language'))
            .join('  ·  '),
        textAlign: TextAlign.center,
        style: text.bodyMedium?.copyWith(color: palette.ink2),
      ),
      SizedBox(height: layout.gap * 1.5),
      for (final locale in L10n.supportedLocales)
        Padding(
          padding: EdgeInsets.only(bottom: layout.gap * 0.6),
          child: _LanguageChoice(
            code: locale.languageCode,
            // Endonymic: every language named in itself. "Russian" written in
            // English is no help to somebody who only reads Tajik, which is
            // the entire point of this screen.
            name: L10n.languageNames[locale.languageCode] ?? locale.languageCode,
            selected: locale.languageCode == active,
            onTap: () => _chooseLanguage(locale.languageCode),
          ),
        ),
    ];
  }

  /// What the wait is, as minutes and seconds.
  String get _clock =>
      '${_wait ~/ 60}:${(_wait % 60).toString().padLeft(2, '0')}';

  Widget _note(String words) => Text(
        words,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium,
      );

  List<Widget> _addressStep(L10n l10n) {
    final ended = widget.ended;
    final waiting = _wait > 0 && _email == _waitingFor;
    // With a code already sent, the button leads back to it; without one there
    // is nothing to do until the wait is over.
    final held = waiting && _email != _sentTo;

    return [
      if (ended != null && !_endedRead) ...[
        if (ended.reason == null) ...[
          // Nobody said why. What is known is said: that it is over, and that
          // the chats are where they were.
          Text(
            l10n.t('arrival.ended.title'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          _note(l10n.problem(ended)),
          const SizedBox(height: 8),
          _note(l10n.t('arrival.ended.kept')),
        ] else
          _note(l10n.problem(ended)),
        const SizedBox(height: 24),
      ],
      const Center(child: ChorkhonaMark(size: 64)),
      const SizedBox(height: 20),
      Text(
        l10n.t('arrival.app_name'),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
      const SizedBox(height: 8),
      _note(l10n.t('sign_in_subtitle')),
      const SizedBox(height: 32),
      TextField(
        controller: _emailController,
        scrollPadding: _withTheButton,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        autofillHints: const [AutofillHints.email],
        textInputAction: TextInputAction.go,
        onSubmitted: (_) {
          if (!held) _continueWithEmail();
        },
        onChanged: (_) => setState(() => _error = null),
        decoration: InputDecoration(
          labelText: l10n.t('email_title'),
          hintText: l10n.t('email_hint'),
          hintMaxLines: 3,
          errorText: _error,
          errorMaxLines: 6,
        ),
      ),
      const SizedBox(height: 24),
      _submitButton(
        _busy ? l10n.t('arrival.address.sending') : l10n.t('continue'),
        held ? null : _continueWithEmail,
      ),
      if (held) ...[
        const SizedBox(height: 8),
        _note(l10n.t('arrival.code.wait', {'time': _clock})),
      ],
    ];
  }

  /// How far around the caret the page comes into sight over the keyboard: down
  /// to the button that follows. A phone on its side has room for the field only.
  EdgeInsets get _withTheButton => EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.sizeOf(context).height <= SakinaLayout.shortHeight
            ? 20
            : 88 + MediaQuery.textScalerOf(context).scale(48),
      );

  List<Widget> _codeStep(L10n l10n) => [
        // Recognition, not recall: the address is on screen, not in memory.
        _note(l10n.t('code_sent_to')),
        const SizedBox(height: 4),
        Text(
          _email,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _codeController,
          scrollPadding: _withTheButton,
          keyboardType: TextInputType.number,
          autofocus: true,
          maxLength: 6,
          autofillHints: const [AutofillHints.oneTimeCode],
          textInputAction: TextInputAction.go,
          onSubmitted: (_) => _verify(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          decoration: InputDecoration(
            labelText: l10n.t('code_title'),
            hintText: l10n.t('code_hint'),
            counterText: '',
            errorText: _error,
            errorMaxLines: 6,
          ),
        ),
        if (_needsInvite) ...[
          const SizedBox(height: 16),
          TextField(
            controller: _inviteController,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            onSubmitted: (_) => _verify(),
            onChanged: (_) {
              if (_inviteError != null) setState(() => _inviteError = null);
            },
            decoration: InputDecoration(
              labelText: l10n.t('arrival.invite.title'),
              hintText: l10n.t('invite_hint'),
              errorText: _inviteError,
              errorMaxLines: 6,
            ),
          ),
        ],
        const SizedBox(height: 24),
        _submitButton(
          _busy ? l10n.t('arrival.code.checking') : l10n.t('continue'),
          _verify,
        ),
        const SizedBox(height: 8),
        if (_resent) _note(l10n.t('arrival.code.resent')),
        if (_wait > 0 && _email == _waitingFor)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: _note(l10n.t('arrival.code.wait', {'time': _clock})),
          )
        else
          TextButton(
            onPressed: _busy ? null : () => _requestCode(again: true),
            child: Text(l10n.t('arrival.code.again')),
          ),
        TextButton(
          onPressed: _busy ? null : _back,
          child: Text(l10n.t('arrival.code.change')),
        ),
      ];

  Widget _submitButton(String label, VoidCallback? onPressed) => FilledButton(
        onPressed: _busy ? null : onPressed,
        // Visibility of system status: on a slow connection these words are the
        // only thing telling the user anything is happening.
        child: Text(label, textAlign: TextAlign.center),
      );
}

/// One language, as a row you tap.
///
/// Deliberately a plain bordered row rather than a card: this screen is a list
/// of three equal choices, and a card would imply a hierarchy among them that
/// does not exist.
class _LanguageChoice extends StatelessWidget {
  const _LanguageChoice({
    required this.code,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String code;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final corner =
        BorderRadius.circular(SakinaShape.of(context).control);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: corner,
        child: Semantics(
          selected: selected,
          button: true,
          child: Container(
            constraints:
                const BoxConstraints(minHeight: SakinaLayout.tapTarget),
            padding: EdgeInsets.symmetric(
              horizontal: layout.gutter,
              vertical: layout.gap,
            ),
            decoration: BoxDecoration(
              borderRadius: corner,
              border: Border.all(
                color: selected ? palette.ink : palette.pressed,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (selected) Icon(Icons.check, size: 20, color: palette.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
