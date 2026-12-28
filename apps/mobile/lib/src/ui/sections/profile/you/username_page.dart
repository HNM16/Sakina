import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../account_book.dart';
import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../motion.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../field.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../section.dart';

/// What the line under the field says about what is in it.
enum _Line {
  rule,
  checking,
  free,
  taken,
  short,
  letters,
  start,
  empty,
  offline,

  /// The server said something else, in its own sentence.
  problem,
}

/// The @name people find this person by.
///
/// The server is asked once, when the typing has paused. Saving can be undone,
/// which gives the name before back; the server keeps it for its owner.
class UsernamePage extends StatefulWidget {
  const UsernamePage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<UsernamePage> createState() => _UsernamePageState();
}

class _UsernamePageState extends State<UsernamePage> {
  /// So long a name that is too short is not yet called so.
  static const _shortAfter = Duration(milliseconds: 800);

  static const int _longest = 32;
  static const int _shortest = 5;
  static final _signs = RegExp(r'^[a-z0-9_]*$');
  static final _letter = RegExp(r'^[a-z]');

  late final _name = TextEditingController(text: _own ?? '');

  /// What is in the field, so that a move of the cursor checks nothing.
  late String _checked = _name.text;
  late _Line _line = _own == null ? _Line.empty : _Line.rule;
  Object? _problem;
  Timer? _timer;
  bool _saving = false;
  bool _typed = false;

  ChatRepository get _repository => widget.scope.repository;
  AccountBook get _account => _repository.account;

  String? get _own {
    final name = _account.me?.user.username;
    return name == null || name.isEmpty ? null : name;
  }

  @override
  void initState() {
    super.initState();
    _account.addListener(_accountChanged);
    _repository.addListener(_lineChanged);
    _name.addListener(_onTyped);
    if (_account.me == null) {
      unawaited(_account.loadMe().then((_) {}, onError: (Object _) {}));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _account.removeListener(_accountChanged);
    _repository.removeListener(_lineChanged);
    _name.dispose();
    super.dispose();
  }

  void _accountChanged() {
    if (!mounted || _typed) return;
    final own = _own ?? '';
    _checked = own;
    _name.text = own;
    setState(() => _line = own.isEmpty ? _Line.empty : _Line.rule);
  }

  void _lineChanged() {
    if (mounted && _line == _Line.offline && _repository.line == LineState.fine) {
      _check();
    }
  }

  void _onTyped() {
    if (_name.text == _checked) return;
    _checked = _name.text;
    _typed = true;
    _check();
  }

  void _show(_Line line, [Object? problem]) {
    if (mounted) {
      setState(() {
        _line = line;
        _problem = problem;
      });
    }
  }

  void _check() {
    _timer?.cancel();
    final name = _name.text;
    if (name.isEmpty) return _show(_Line.empty);
    if (!_signs.hasMatch(name)) return _show(_Line.letters);
    if (!_letter.hasMatch(name)) return _show(_Line.start);
    if (name == _own) return _show(_Line.rule);
    if (name.length < _shortest) {
      _show(_Line.rule);
      _timer = Timer(_shortAfter, () => _show(_Line.short));
      return;
    }
    if (_repository.line != LineState.fine) return _show(_Line.offline);
    _show(_Line.checking);
    _timer = Timer(SakinaMotion.ask, () => unawaited(_ask(name)));
  }

  Future<void> _ask(String name) async {
    try {
      final status = await _repository.people.nameStatus(name);
      if (!mounted || _name.text != name) return;
      _show(status.state == NameState.taken ? _Line.taken : _Line.free);
    } on ApiException catch (err) {
      if (!mounted || _name.text != name) return;
      if (err.code == 'network' || err.code == 'timeout') {
        _show(_Line.offline);
      } else {
        _show(_Line.problem, err);
      }
    }
  }

  /// A free name can be saved, and so can an empty field where there is a name
  /// to give up.
  bool get _can =>
      !_saving &&
      (_line == _Line.free || (_line == _Line.empty && _own != null));

  Future<void> _save() async {
    if (!_can) return;
    _timer?.cancel();
    final name = _name.text;
    final before = _own;
    final account = _account;
    final l10n = L10n.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await account.change(username: name);
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() => _saving = false);
      _show(err.code == 'conflict' ? _Line.taken : _Line.problem, err);
      return;
    }
    if (!mounted) return;
    navigator.pop();
    showSakinaSnack(
      navigator.context,
      name.isEmpty
          ? l10n.t('you.username.empty')
          : l10n.t('you.username.saved', {'name': name}),
      action: l10n.t('kit.undo'),
      onAction: () => unawaited(
        account.change(username: before ?? '').then((_) {},
            onError: (Object err) {
          if (navigator.mounted) {
            showSakinaSnack(navigator.context, l10n.problem(err));
          }
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final gutter = SakinaLayout.of(context).gutter;
    final name = _name.text;

    final error = switch (_line) {
      _Line.taken => l10n.t('you.username.taken', {
          'name': name,
          'try': _suggestion(name),
        }),
      _Line.short => l10n.t('you.username.short'),
      _Line.letters => l10n.t('you.username.letters'),
      _Line.start => l10n.t('you.username.start'),
      _Line.problem => l10n.problem(_problem!),
      _ => null,
    };
    final note = switch (_line) {
      _Line.rule => l10n.t('you.username.rule'),
      _Line.checking => l10n.t('you.username.checking'),
      _Line.free => l10n.t('you.username.free', {'name': name}),
      _Line.empty => l10n.t('you.username.empty'),
      _Line.offline => l10n.t('you.username.offline'),
      _ => null,
    };

    return SakinaPage(
      title: SakinaTitle(l10n.t('you.username')),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: gutter,
              vertical: SakinaSpace.x8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SakinaField(
                  controller: _name,
                  prefix: '@',
                  hint: l10n.t('you.username'),
                  error: error,
                  maxLength: _longest,
                  enabled: !_saving,
                  keyboard: TextInputType.visiblePassword,
                  autofill: const [AutofillHints.username],
                  formatters: const [TextInputFormatter.withFunction(_small)],
                  action: TextInputAction.done,
                  onSubmitted: (_) => unawaited(_save()),
                ),
                if (note != null) ...[
                  const SizedBox(height: SakinaSpace.x4),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      note,
                      style: SakinaType.sub.copyWith(
                        color:
                            _line == _Line.free ? palette.ink : palette.ink2,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: SakinaSpace.x16),
                Text(
                  l10n.t('you.username.foot'),
                  style: SakinaType.sub.copyWith(color: palette.ink2),
                ),
              ],
            ),
          ),
        ),
      ],
      foot: SakinaFoot(
        children: [
          SakinaButton(
            label: l10n.t(_saving ? 'you.edit.saving' : 'you.save'),
            kind: SakinaButtonKind.filled,
            busy: _saving,
            onPressed: _can ? () => unawaited(_save()) : null,
          ),
        ],
      ),
    );
  }

  /// A longer name to try where the typed one is taken.
  static String _suggestion(String name) {
    final longer = '${name}_khujand';
    return longer.length > _longest ? longer.substring(0, _longest) : longer;
  }

  /// Capitals become small letters as they are typed.
  static TextEditingValue _small(TextEditingValue _, TextEditingValue typed) {
    final low = typed.text.toLowerCase();
    if (low == typed.text) return typed;
    return low.length == typed.text.length
        ? typed.copyWith(text: low)
        : TextEditingValue(
            text: low,
            selection: TextSelection.collapsed(offset: low.length),
          );
  }
}
