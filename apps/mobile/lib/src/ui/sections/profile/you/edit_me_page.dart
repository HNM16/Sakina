import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../account_book.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../media_service.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../field.dart';
import '../../../from_phone.dart';
import '../../../moving.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../../row.dart';
import '../../section.dart';
import 'username_page.dart';

/// Name, "about" and picture.
///
/// A chosen photo is shown from its file at once and goes up with Save. What
/// was typed stays until it is saved; going back with changes offers to save
/// them after all.
class EditMePage extends StatelessWidget {
  const EditMePage({super.key, required this.scope});

  final SectionScope scope;

  @override
  Widget build(BuildContext context) => _Editor(scope: scope);
}

/// What the page holds that the server does not yet.
class _Draft {
  _Draft({required this.baseName, required this.baseAbout})
      : name = baseName,
        about = baseAbout;

  /// What the server had when the page was opened.
  final String baseName;
  final String baseAbout;

  String name;
  String about;

  /// A photo chosen and not sent.
  PickedMedia? photo;

  /// The photo is to be taken away.
  bool removed = false;

  /// Why it was not saved the last time.
  Object? failed;

  bool get changed =>
      name.trim() != baseName ||
      about.trim() != baseAbout ||
      photo != null ||
      removed;

  /// Sends what is not on the server yet. What went through is not sent again
  /// by a second try.
  Future<void> send(AccountBook account, MediaService media) async {
    final chosen = photo;
    if (chosen != null) {
      await account.setPhoto(await media.smaller(chosen));
      photo = null;
      removed = false;
    } else if (removed) {
      await account.setPhoto(null);
      removed = false;
    }
    final newName = name.trim();
    final newAbout = about.trim();
    await account.change(
      name: newName == baseName || newName.isEmpty ? null : newName,
      about: newAbout == baseAbout ? null : newAbout,
    );
  }
}

class _Editor extends StatefulWidget {
  const _Editor({required this.scope, this.draft});

  final SectionScope scope;

  /// What was left unsaved and could not be saved afterwards.
  final _Draft? draft;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  static const double _face = 96;

  late _Draft _draft = widget.draft ?? _fresh();
  late final _name = TextEditingController(text: _draft.name);
  late final _about = TextEditingController(text: _draft.about);
  final _nameFocus = FocusNode();

  bool _saving = false;
  bool _saved = false;
  bool _nameMissing = false;
  bool _typed = false;

  late NavigatorState _navigator;
  late L10n _l10n;

  SectionScope get _scope => widget.scope;
  AccountBook get _account => _scope.repository.account;

  _Draft _fresh() {
    final me = _account.me;
    return _Draft(
      baseName: (me?.user.displayName ?? _scope.selfName ?? '').trim(),
      baseAbout: me?.about ?? '',
    );
  }

  @override
  void initState() {
    super.initState();
    _typed = widget.draft != null;
    _account.addListener(_accountChanged);
    _name.addListener(_read);
    _about.addListener(_read);
    if (_account.me == null) {
      unawaited(_account.loadMe().then((_) {}, onError: (Object _) {}));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _navigator = Navigator.of(context);
    _l10n = L10n.of(context);
  }

  @override
  void dispose() {
    _account.removeListener(_accountChanged);
    _name.dispose();
    _about.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  void _accountChanged() {
    if (!mounted) return;
    // Nothing was touched: the page shows what the server has now.
    if (!_typed && !_draft.changed && !_saving) {
      _draft = _fresh();
      _name.text = _draft.name;
      _about.text = _draft.about;
    }
    setState(() {});
  }

  void _read() {
    if (_name.text == _draft.name && _about.text == _draft.about) return;
    _typed = true;
    final was = _draft.name;
    _draft
      ..name = _name.text
      ..about = _about.text;
    // The letter on the face, and the error that no longer holds.
    if (was != _draft.name) setState(() => _nameMissing = false);
  }

  void _offer(BuildContext pressed) => unawaited(offerPhoto(
        pressed,
        page: context,
        media: _scope.media,
        title: _l10n.t('you.edit.pick'),
        onChosen: (photo) => setState(() {
          _draft
            ..photo = photo
            ..removed = false
            ..failed = null;
        }),
      ));

  void _remove() {
    final had = _account.me?.user.avatarKey != null;
    setState(() {
      _draft
        ..photo = null
        ..removed = had
        ..failed = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_draft.name.trim().isEmpty) {
      setState(() => _nameMissing = true);
      _nameFocus.requestFocus();
      return;
    }
    final draft = _draft;
    final account = _account;
    final media = _scope.media;
    final scope = _scope;
    final navigator = _navigator;
    final l10n = _l10n;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      draft.failed = null;
    });
    try {
      await draft.send(account, media);
    } catch (err) {
      draft.failed = err;
      if (mounted) {
        setState(() => _saving = false);
      } else {
        _unsaved(scope, draft, navigator, l10n);
      }
      return;
    }
    _saved = true;
    if (!mounted) return;
    setState(() => _saving = false);
    // A question of the phone's own may lie over the page; then it stays.
    if (RouteHere.of(context)?.isCurrent ?? false) navigator.pop();
  }

  /// Says that the changes were left, and offers to save them after all.
  static void _unsaved(
    SectionScope scope,
    _Draft draft,
    NavigatorState navigator,
    L10n l10n,
  ) {
    if (!navigator.mounted) return;
    // A name cannot be emptied, so without one there is nothing to offer.
    final offered = draft.name.trim().isNotEmpty;
    showSakinaSnack(
      navigator.context,
      l10n.t('you.edit.unsaved'),
      action: offered ? l10n.t('you.save') : null,
      onAction: offered
          ? () => unawaited(_saveLater(scope, draft, navigator))
          : null,
    );
  }

  static Future<void> _saveLater(
    SectionScope scope,
    _Draft draft,
    NavigatorState navigator,
  ) async {
    try {
      await draft.send(scope.repository.account, scope.media);
    } catch (err) {
      draft.failed = err;
      // It opens again as it was left, and says why.
      if (navigator.mounted) {
        unawaited(navigator.push<void>(SakinaPageRoute<void>(
          builder: (_) => _Editor(scope: scope, draft: draft),
        )));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final gutter = SakinaLayout.of(context).gutter;
    final me = _account.me;
    final hasPhoto = _draft.photo != null ||
        (!_draft.removed && me?.user.avatarKey != null);
    final username = me?.user.username;
    final email = _scope.selfEmail;
    final failed = _draft.failed;

    return PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped && !_saved && !_saving && _draft.changed) {
          _unsaved(_scope, _draft, _navigator, _l10n);
        }
      },
      child: SakinaPage(
        title: SakinaTitle(l10n.t('you.edit')),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                gutter,
                SakinaSpace.x8,
                gutter,
                SakinaSpace.x16,
              ),
              child: Row(
                spacing: SakinaSpace.x16,
                children: [
                  SakinaFace(
                    photos: _scope.photos,
                    id: _scope.repository.selfId,
                    name: _draft.name,
                    photoKey: _draft.removed ? null : me?.user.avatarKey,
                    file: _draft.photo?.file,
                    size: _face,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: SakinaSpace.x8,
                      children: [
                        Builder(
                          builder: (pressed) => SakinaButton(
                            label: l10n.t(hasPhoto
                                ? 'you.edit.another'
                                : 'you.edit.pick'),
                            wide: false,
                            onPressed:
                                _saving ? null : () => _offer(pressed),
                          ),
                        ),
                        if (hasPhoto)
                          SakinaButton(
                            label: l10n.t('you.edit.remove'),
                            wide: false,
                            onPressed: _saving ? null : _remove,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: gutter,
                vertical: SakinaSpace.x8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: SakinaSpace.x16,
                children: [
                  SakinaField(
                    controller: _name,
                    focusNode: _nameFocus,
                    label: l10n.t('you.edit.name'),
                    error: _nameMissing
                        ? l10n.t('you.edit.name_error')
                        : null,
                    maxLength: 64,
                    capitals: TextCapitalization.words,
                    autofill: const [AutofillHints.name],
                    enabled: !_saving,
                  ),
                  SakinaField(
                    controller: _about,
                    label: l10n.t('you.edit.about'),
                    foot: l10n.t('you.edit.about_hint'),
                    maxLength: 120,
                    lines: 3,
                    capitals: TextCapitalization.sentences,
                    enabled: !_saving,
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SakinaGroup(
              foot: email == null ? null : l10n.t('you.edit.email_foot'),
              children: [
                SakinaRow(
                  title: l10n.t('you.username'),
                  value: username == null || username.isEmpty
                      ? (me == null ? null : l10n.t('you.none'))
                      : '@$username',
                  goesOn: true,
                  onTap: _saving
                      ? null
                      : () => unawaited(Navigator.of(context).push<void>(
                            SakinaPageRoute<void>(
                              builder: (_) => UsernamePage(scope: _scope),
                            ),
                          )),
                ),
                if (email != null)
                  SakinaRow(title: l10n.t('you.edit.email'), value: email),
              ],
            ),
          ),
        ],
        foot: SakinaFoot(
          children: [
            if (failed != null)
              Semantics(
                liveRegion: true,
                child: Text(
                  failed is ApiException &&
                          (failed.code == 'network' || failed.code == 'timeout')
                      ? l10n.t('you.edit.failed')
                      : l10n.problem(failed),
                  style: SakinaType.sub.copyWith(color: palette.ink),
                ),
              ),
            SakinaButton(
              label: l10n.t(_saving ? 'you.edit.saving' : 'you.save'),
              kind: SakinaButtonKind.filled,
              busy: _saving,
              onPressed: () => unawaited(_save()),
            ),
          ],
        ),
      ),
    );
  }
}
