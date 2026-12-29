// MOTION: ТОБ — six digits send themselves, and the light crosses their box once
// when the server has taken them.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../api_exception.dart';
import '../../l10n.dart';
import '../../l10n_problems.dart';
import '../../layout.dart';
import '../../motion.dart';
import '../../theme.dart';
import '../button.dart';
import '../icons.dart';
import '../notice.dart';
import 'ended_page.dart';
import 'entry_field.dart';
import 'invite_page.dart';
import 'name_page.dart';
import 'sign_in.dart';
import 'step_page.dart';
import 'try_again.dart';

class CodePage extends StatefulWidget {
  const CodePage({super.key, required this.signIn, this.gone});

  final SignIn signIn;

  /// The code that was out can no longer be used, and this is why.
  final String? gone;

  @override
  State<CodePage> createState() => _CodePageState();
}

/// Why nothing more can be done with the code that is out.
enum _Dead {
  /// It has run out, or was used up: a new one is the way on.
  code,

  /// No account can be made from here: nothing on this page is the way on.
  account,
}

class _CodePageState extends State<CodePage> {
  SignIn get _signIn => widget.signIn;

  static const _length = 6;

  final _focus = FocusNode();
  final _field = GlobalKey();
  late final _again = TryAgain(() => unawaited(_send(quietly: true)));

  String? _error;
  late _Dead? _dead = widget.gone != null ||
          (_signIn.wrong >= SignIn.tries)
      ? _Dead.code
      : null;

  bool _checking = false;

  /// A new code is being asked for.
  bool _asking = false;

  /// The code is checked as soon as there is a connection.
  bool _waiting = false;

  /// A second code has just gone out.
  bool _resent = false;

  /// The server has taken the code.
  bool _passed = false;

  /// The digits that were sent last, so that one set is sent once.
  String _tried = '';
  late String _was;

  Timer? _tick;
  late final AppLifecycleListener _front;

  @override
  void initState() {
    super.initState();
    _error = widget.gone;
    // What a test server says it sent is shown, and sent by the person.
    if (_signIn.devCode != null) _tried = _signIn.devCode!;
    _was = _signIn.code.text;
    _signIn.code.addListener(_changed);
    _front = AppLifecycleListener(onResume: _count);
    _schedule();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_signIn.wrong >= SignIn.tries && _error == null) {
      _error = L10n.of(context).t('arrival.code.error.many');
    }
  }

  @override
  void dispose() {
    _signIn.code.removeListener(_changed);
    _front.dispose();
    _tick?.cancel();
    _again.stop();
    _focus.dispose();
    super.dispose();
  }

  /// Comes back every second while the clock runs.
  void _schedule() {
    _tick?.cancel();
    if (_signIn.wait > 0) _tick = Timer(SakinaMotion.onceASecond, _count);
  }

  /// Shows the clock as it is now. It is counted from the time the server gave,
  /// so it is right after the app was away.
  void _count() {
    _schedule();
    if (mounted) setState(() {});
  }

  void _changed() {
    final text = _signIn.code.text;
    if (text == _was) return;
    _was = text;
    if (text.length < _length) _tried = '';
    _again.stop();
    if (_dead != null) return;
    if (_error != null || _waiting || _resent) {
      setState(() {
        _error = null;
        _waiting = false;
        _resent = false;
      });
    }
    if (text.length == _length && text != _tried) unawaited(_send());
  }

  Future<void> _send({bool quietly = false}) async {
    final digits = _signIn.code.text;
    if (_checking || _passed || _dead != null || digits.length != _length) return;
    final l10n = L10n.of(context);
    _tried = digits;
    setState(() {
      _checking = true;
      _error = null;
    });
    if (!quietly) Spoken.say(context, l10n.t('arrival.code.checking'));
    try {
      final signedIn = await _signIn.verify(digits);
      _again.stop();
      if (!mounted) return _goOn(signedIn);
      _waiting = false;
      await _light();
      if (!mounted) return _goOn(signedIn);
      if (!signedIn.nameless) return _signIn.finish();
      unawaited(Navigator.of(context).pushAndRemoveUntil<void>(
        SakinaPageRoute(builder: (_) => NamePage(signIn: _signIn)),
        (_) => false,
      ));
    } on ApiException catch (err) {
      if (!mounted) return;
      if (digits == _signIn.code.text) _refused(err, l10n);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  /// The page went while the answer was on its way. Whoever still has to say a
  /// name is asked when the app is opened next.
  void _goOn(SignedIn signedIn) {
    if (!signedIn.nameless) _signIn.finish();
  }

  /// The one light of sign-in: something became true.
  Future<void> _light() async {
    setState(() => _passed = true);
    if (SakinaMotion.reduced(context)) return;
    await Future<void>.delayed(SakinaMotion.tob);
  }

  void _refused(ApiException err, L10n l10n) {
    if (err.isNetwork) {
      if (!_waiting) Spoken.say(context, l10n.t('arrival.code.offline'));
      _waiting = true;
      _tried = '';
      _again.arm();
      return;
    }
    _again.stop();
    _waiting = false;

    final navigator = Navigator.of(context);
    if (err.invite != null) {
      // Back from the invitation is the address: this code is spoken for.
      unawaited(navigator.pushReplacement<void, void>(
        SakinaPageRoute(
          builder: (_) => InvitePage(
            signIn: _signIn,
            code: _signIn.code.text,
            refused: err.invite == 'required' ? null : l10n.problem(err),
          ),
        ),
      ));
      return;
    }
    if (isBanned(err)) {
      unawaited(navigator.pushReplacement<void, void>(
        SakinaPageRoute(builder: (_) => const BannedPage()),
      ));
      return;
    }

    final message = err.message;
    if (message.contains('invalid code')) {
      _signIn.wrong += 1;
      if (_signIn.wrong >= SignIn.tries) {
        _dead = _Dead.code;
        _error = l10n.t('arrival.code.error.many');
      } else {
        _error = l10n.problem(err);
        // They stay, to be compared with the letter; the next figure typed
        // takes the place of them all.
        _signIn.code.selection =
            const TextSelection(baseOffset: 0, extentOffset: _length);
        _focus.requestFocus();
      }
      return;
    }
    if (message.contains('request a new code') ||
        message.contains('code expired') ||
        message.contains('no pending code')) {
      _dead = _Dead.code;
      if (message.contains('request a new code')) _signIn.wrong = SignIn.tries;
    } else if (message.contains('created from this')) {
      _dead = _Dead.account;
    }
    _error = l10n.problem(err);
  }

  /// Another code, to the same address.
  Future<void> _askAgain() async {
    if (_asking || _checking) return;
    final l10n = L10n.of(context);
    setState(() {
      _asking = true;
      _waiting = false;
    });
    _again.stop();
    try {
      // The box is emptied for the new one; emptying it is not an answer.
      await _signIn.ask(_signIn.sentTo!, locale: l10n.locale.languageCode);
      if (!mounted) return;
      _was = _signIn.code.text;
      _tried = _was;
      setState(() {
        _dead = null;
        _error = null;
        _resent = true;
      });
      Spoken.say(context, l10n.t('arrival.code.resent'));
      _count();
      // A box that was closed takes the cursor only once it is open again.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    } on ApiException catch (err) {
      if (!mounted) return;
      final wait = err.retryAfter;
      if (wait != null) _signIn.holdFor(wait);
      setState(() => _error = err.isNetwork
          ? l10n.t('arrival.address.offline')
          : l10n.problem(err));
      _count();
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final free = freeHeight(context);
    // The banner takes its share: with it the title moves up sooner.
    final compact = free <= 460 || (_waiting && free <= 540);
    // The smallest phone, its keyboard and the banner: with no connection no
    // new code can be asked for, so the clock gives way.
    final tiny = _waiting && free <= 352;
    final wait = _signIn.wait;
    final address = _signIn.sentTo ?? '';

    final Widget? slot;
    if (_dead == _Dead.account || tiny) {
      slot = null;
    } else if (wait > 0) {
      slot = Text(
        l10n.t('arrival.code.wait', {'time': waitClock(wait)}),
        style: (_dead != null ? SakinaType.body : SakinaType.sub).copyWith(
          color: _dead != null ? palette.ink : palette.ink2,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
    } else {
      slot = SakinaButton(
        label: l10n.t('arrival.code.again'),
        busy: _asking,
        kind: _dead != null ? SakinaButtonKind.filled : SakinaButtonKind.plain,
        wide: true,
        onPressed: () => unawaited(_askAgain()),
      );
    }

    final dev = _signIn.devCode;
    return StepPage(
      headerTitle: compact ? l10n.t('arrival.code.title') : '',
      banner: _waiting ? l10n.t('arrival.code.offline') : null,
      keep: _field,
      keepFor: _error,
      // Only a test server says what it sent; then there is something to press.
      button: dev != null && _signIn.code.text == dev && _dead == null
          ? StepButton(
              label: l10n.t('continue'),
              busy: _checking,
              onPressed: () => unawaited(_send()),
            )
          : null,
      children: [
        if (!compact) ...[
          StepTitle(l10n.t('arrival.code.title')),
          const SizedBox(height: SakinaSpace.x8),
          StepText(l10n.t('arrival.code.sent')),
          const SizedBox(height: SakinaSpace.x8),
        ],
        StepWide(child: _Address(address: address)),
        if (!compact) const SizedBox(height: SakinaSpace.x16),
        StepText(l10n.t('arrival.code.secret'), strong: true, small: true),
        SizedBox(height: compact ? SakinaSpace.x8 : SakinaSpace.x16 + SakinaSpace.x4),
        EntryField(
          key: _field,
          controller: _signIn.code,
          focusNode: _focus,
          label: l10n.t('arrival.code.label'),
          showLabel: !compact,
          foot: _checking
              ? l10n.t('arrival.code.checking')
              : l10n.t(_resent ? 'arrival.code.resent' : 'arrival.code.hint'),
          error: _error,
          code: true,
          dead: _dead != null,
          passed: _passed,
          keyboard: TextInputType.number,
          autofill: const [AutofillHints.oneTimeCode],
          formatters: [
            LockedWhile(() => _passed || (_checking && !_waiting)),
            _SixDigits(),
          ],
          action: TextInputAction.done,
          onSubmitted: () => unawaited(_send()),
        ),
        if (slot != null) ...[
          SizedBox(height: compact ? SakinaSpace.x4 : SakinaSpace.x12),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 44 : 48),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: 1,
              child: slot,
            ),
          ),
        ],
      ],
    );
  }
}

/// The address the letter went to, large enough to see a mistake in it, and the
/// way to change it.
class _Address extends StatelessWidget {
  const _Address({required this.address});

  final String address;

  /// The room round the sign inside its button: by so much the button reaches
  /// into the side of the page, so that the pencil ends where the field does.
  static const double _reach = 12;

  @override
  Widget build(BuildContext context) {
    final gutter = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.only(left: gutter, right: math.max(0, gutter - _reach)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: SakinaLayout.tapTarget),
        child: Row(
          children: [
            Expanded(
              child: Text(
                // A long address breaks before the @ first.
                address.replaceFirst('@', '\u200B@'),
                semanticsLabel: address,
                style: SakinaType.row.copyWith(color: SakinaPalette.of(context).ink),
              ),
            ),
            SakinaIconButton(
              icon: SakinaIcons.edit,
              label: L10n.of(context).t('arrival.code.change'),
              onPressed: () => unawaited(Navigator.of(context).maybePop()),
            ),
          ],
        ),
      ),
    );
  }
}

/// The six figures of a code, from what was typed, pasted or filled in.
class _SixDigits extends TextInputFormatter {
  static final _other = RegExp(r'\D');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue before, TextEditingValue after) {
    var digits = after.text.replaceAll(_other, '');
    if (digits.length > _CodePageState._length) {
      digits = digits.substring(0, _CodePageState._length);
    }
    if (digits == after.text) return after;
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: digits.length),
    );
  }
}
