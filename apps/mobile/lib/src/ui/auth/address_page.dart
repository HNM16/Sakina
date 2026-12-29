// One question: the email address the code is to go to.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../api_exception.dart';
import '../../l10n.dart';
import '../../l10n_problems.dart';
import '../../theme.dart';
import '../moving.dart';
import '../notice.dart';
import '../page_route.dart';
import 'code_page.dart';
import 'ended_page.dart';
import 'entry_field.dart';
import 'sign_in.dart';
import 'step_page.dart';
import 'try_again.dart';

class AddressPage extends StatefulWidget {
  const AddressPage({super.key, required this.signIn});

  final SignIn signIn;

  @override
  State<AddressPage> createState() => _AddressPageState();
}

class _AddressPageState extends State<AddressPage> {
  SignIn get _signIn => widget.signIn;

  final _focus = FocusNode();
  final _field = GlobalKey();
  late final _again = TryAgain(() => unawaited(_send(quietly: true)));

  String? _error;
  bool _busy = false;

  /// The code goes out as soon as there is a connection.
  bool _waiting = false;

  /// What the box held when it was last looked at.
  late String _was;

  @override
  void initState() {
    super.initState();
    _was = _signIn.address.text;
    _signIn.address.addListener(_changed);
  }

  @override
  void dispose() {
    _signIn.address.removeListener(_changed);
    _again.stop();
    _focus.dispose();
    super.dispose();
  }

  /// Another address: what was said about the last one is over, and nothing
  /// goes to it by itself any more.
  void _changed() {
    if (_signIn.address.text == _was) return;
    _was = _signIn.address.text;
    _again.stop();
    if (_error == null && !_waiting) return;
    setState(() {
      _error = null;
      _waiting = false;
    });
  }

  String get _address => _signIn.address.text.trim();

  /// [quietly]: it is tried again without a press, and the page does not move
  /// until the answer is there.
  Future<void> _send({bool quietly = false}) async {
    if (_busy) return;
    final l10n = L10n.of(context);
    final email = _address;
    final fault = addressFault(email);
    if (fault != null) {
      setState(() => _error = l10n.t(fault));
      _focus.requestFocus();
      return;
    }
    if (_signIn.isOnItsWay(email)) return _onward();

    setState(() {
      _busy = true;
      _error = null;
    });
    if (!quietly) Spoken.say(context, l10n.t('arrival.address.sending'));
    try {
      await _signIn.ask(email, locale: l10n.locale.languageCode);
      _again.stop();
      // Somebody who went back, or wrote another address, is not thrown forward.
      if (!mounted || email != _address) return;
      _waiting = false;
      if (RouteHere.of(context)?.isCurrent ?? false) _onward();
    } on ApiException catch (err) {
      if (!mounted || email != _address) return;
      if (err.isNetwork) {
        if (!_waiting) Spoken.say(context, l10n.t('arrival.address.offline'));
        _waiting = true;
        _again.arm();
        return;
      }
      _again.stop();
      _waiting = false;
      if (isBanned(err)) {
        unawaited(Navigator.of(context).push<void>(
          SakinaPageRoute(builder: (_) => const BannedPage()),
        ));
        return;
      }
      _error = l10n.problem(err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onward() {
    setState(() {
      _waiting = false;
      _error = null;
    });
    unawaited(Navigator.of(context).push<void>(
      SakinaPageRoute(builder: (_) => CodePage(signIn: _signIn)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return StepPage(
      banner: _waiting ? l10n.t('arrival.address.offline') : null,
      keep: _field,
      keepFor: _error,
      button: StepButton(
        label: l10n.t(_waiting
            ? 'arrival.address.waiting'
            : _busy
                ? 'arrival.address.sending'
                : 'arrival.address.submit'),
        // While it waits for a connection it can be pressed, to try now.
        busy: _busy && !_waiting,
        onPressed: () => unawaited(_send()),
      ),
      children: [
        StepTitle(l10n.t('arrival.address.title')),
        const SizedBox(height: SakinaSpace.x24),
        EntryField(
          key: _field,
          controller: _signIn.address,
          focusNode: _focus,
          label: l10n.t('arrival.address.label'),
          placeholder: l10n.t('arrival.address.placeholder'),
          foot: l10n.t(Theme.of(context).platform == TargetPlatform.iOS
              ? 'arrival.address.hint.ios'
              : 'arrival.address.hint.android'),
          error: _error,
          keyboard: TextInputType.emailAddress,
          autofill: const [AutofillHints.email],
          formatters: [LockedWhile(() => _busy && !_waiting)],
          action: TextInputAction.send,
          onSubmitted: () => unawaited(_send()),
        ),
      ],
    );
  }
}
