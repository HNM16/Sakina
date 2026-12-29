// The invitation, asked for only when the server wants one.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../api_exception.dart';
import '../../l10n.dart';
import '../../l10n_problems.dart';
import '../../theme.dart';
import '../notice.dart';
import '../page_route.dart';
import 'code_page.dart';
import 'ended_page.dart';
import 'entry_field.dart';
import 'name_page.dart';
import 'sign_in.dart';
import 'step_page.dart';
import 'try_again.dart';

class InvitePage extends StatefulWidget {
  const InvitePage({
    super.key,
    required this.signIn,
    required this.code,
    this.refused,
  });

  final SignIn signIn;

  /// The code of the letter, which the server keeps good for an hour and takes
  /// again with the invitation.
  final String code;

  /// Why the invitation that was sent before cannot be used.
  final String? refused;

  @override
  State<InvitePage> createState() => _InvitePageState();
}

class _InvitePageState extends State<InvitePage> {
  SignIn get _signIn => widget.signIn;

  /// An invitation has eight signs, or more.
  static const _least = 8;
  static final _foreign = RegExp('[^ABCDEFGHJKMNPQRSTUVWXYZ23456789]');

  final _focus = FocusNode();
  final _field = GlobalKey();
  late final _again = TryAgain(() => unawaited(_send(quietly: true)));

  late String? _error = widget.refused;
  bool _busy = false;
  bool _waiting = false;
  late String _was;

  @override
  void initState() {
    super.initState();
    _was = _signIn.invite.text;
    _signIn.invite.addListener(_changed);
  }

  @override
  void dispose() {
    _signIn.invite.removeListener(_changed);
    _again.stop();
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    final text = _signIn.invite.text;
    if (text == _was) return;
    _was = text;
    _again.stop();
    final error = _foreign.hasMatch(text)
        ? L10n.of(context).t('arrival.invite.error.chars')
        : null;
    if (error == _error && !_waiting) return;
    setState(() {
      _error = error;
      _waiting = false;
    });
  }

  String? _fault(String invite) {
    if (invite.isEmpty) return 'arrival.invite.error.empty';
    if (_foreign.hasMatch(invite)) return 'arrival.invite.error.chars';
    if (invite.length < _least) return 'arrival.invite.error.short';
    return null;
  }

  Future<void> _send({bool quietly = false}) async {
    if (_busy) return;
    final l10n = L10n.of(context);
    final invite = _Tidy.tidy(_signIn.invite.text);
    final fault = _fault(invite);
    if (fault != null) {
      setState(() => _error = l10n.t(fault));
      _focus.requestFocus();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    if (!quietly) Spoken.say(context, l10n.t('arrival.code.checking'));
    try {
      final signedIn =
          await _signIn.verify(widget.code, inviteCode: invite);
      _again.stop();
      if (!signedIn.nameless) return _signIn.finish();
      if (!mounted) return;
      unawaited(Navigator.of(context).pushAndRemoveUntil<void>(
        SakinaPageRoute(builder: (_) => NamePage(signIn: _signIn)),
        (_) => false,
      ));
    } on ApiException catch (err) {
      if (!mounted || invite != _Tidy.tidy(_signIn.invite.text)) return;
      _refused(err, l10n);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _refused(ApiException err, L10n l10n) {
    if (err.isNetwork) {
      if (!_waiting) Spoken.say(context, l10n.t('arrival.code.offline'));
      _waiting = true;
      _again.arm();
      return;
    }
    _again.stop();
    _waiting = false;
    final navigator = Navigator.of(context);
    if (isBanned(err)) {
      unawaited(navigator.pushReplacement<void, void>(
        SakinaPageRoute(builder: (_) => const BannedPage()),
      ));
      return;
    }
    // The code of the letter is over after its hour: a new one is the way on.
    if (err.invite == null &&
        (err.message.contains('code expired') ||
            err.message.contains('no pending code'))) {
      unawaited(navigator.pushReplacement<void, void>(
        SakinaPageRoute(
          builder: (_) => CodePage(signIn: _signIn, gone: l10n.problem(err)),
        ),
      ));
      return;
    }
    _error = l10n.problem(err);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return StepPage(
      banner: _waiting ? l10n.t('arrival.code.offline') : null,
      keep: _field,
      keepFor: _error,
      button: StepButton(
        label: l10n.t(_waiting
            ? 'arrival.address.waiting'
            : _busy
                ? 'arrival.code.checking'
                : 'arrival.invite.submit'),
        // While it waits for a connection it can be pressed, to try now.
        busy: _busy && !_waiting,
        onPressed: () => unawaited(_send()),
      ),
      children: [
        StepTitle(l10n.t('arrival.invite.title')),
        const SizedBox(height: SakinaSpace.x8),
        StepText(l10n.t('arrival.invite.body')),
        const SizedBox(height: SakinaSpace.x24),
        EntryField(
          key: _field,
          controller: _signIn.invite,
          focusNode: _focus,
          label: l10n.t('arrival.invite.label'),
          foot: l10n.t('arrival.invite.hint'),
          error: _error,
          code: true,
          capitals: TextCapitalization.characters,
          formatters: [LockedWhile(() => _busy && !_waiting), _Tidy()],
          action: TextInputAction.go,
          onSubmitted: () => unawaited(_send()),
        ),
      ],
    );
  }
}

/// Makes an invitation out of what was typed or pasted: no spaces and dashes,
/// capitals, and the Cyrillic letters that look like Latin ones become those.
class _Tidy extends TextInputFormatter {
  static final _gaps = RegExp(r'[\s\p{Pd}]', unicode: true);
  static const _cyrillic = 'АВЕКМНРСТУХ';
  static const _latin = 'ABEKMHPCTYX';

  static String tidy(String raw) {
    final capital = raw.replaceAll(_gaps, '').toUpperCase();
    return [
      for (var at = 0; at < capital.length; at++)
        switch (_cyrillic.indexOf(capital[at])) {
          -1 => capital[at],
          final found => _latin[found],
        },
    ].join();
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue before, TextEditingValue after) {
    final text = tidy(after.text);
    if (text == after.text) return after;
    final caret = after.selection.isValid ? after.selection.extentOffset : after.text.length;
    final kept = tidy(after.text.substring(0, caret)).length;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: kept.clamp(0, text.length)),
    );
  }
}
