// For a new account: what people should call you, and a photo if you like.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../api_account.dart';
import '../../api_exception.dart';
import '../../l10n.dart';
import '../../l10n_problems.dart';
import '../../media_service.dart';
import '../../photo_store.dart';
import '../../theme.dart';
import '../button.dart';
import '../face.dart';
import '../field.dart';
import '../from_phone.dart';
import '../icons.dart';
import '../notice.dart';
import '../page_route.dart';
import '../row.dart';
import 'address_page.dart';
import 'name_later.dart';
import 'sign_in.dart';
import 'step_page.dart';
import 'try_again.dart';

class NamePage extends StatefulWidget {
  const NamePage({super.key, required this.signIn});

  final SignIn signIn;

  @override
  State<NamePage> createState() => _NamePageState();
}

class _NamePageState extends State<NamePage> {
  SignIn get _signIn => widget.signIn;

  static const _face = 72.0;
  static const _longest = 64;

  final _name = TextEditingController();
  final _focus = FocusNode();
  final _field = GlobalKey();
  /// Whose name it is. Kept, since a page that is on its way out is still drawn
  /// after the sign-in it stood for has ended.
  late final String _me;

  late final _picker = MediaService(_signIn.api);
  late final _photos = PhotoStore(_signIn.api);
  late final _again = TryAgain(() => unawaited(_look()));

  File? _photo;
  String? _error;
  String? _photoError;
  bool _busy = false;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _me = _signIn.signedIn!.user.id;
    _restore();
    unawaited(_look());
  }

  /// What was here when the app was left.
  void _restore() {
    final draft = _signIn.session.nameDraft;
    if (draft == null) return;
    _name.value = TextEditingValue(
      text: draft.name,
      selection: TextSelection.collapsed(offset: draft.name.length),
    );
    final path = draft.photo;
    if (path != null && File(path).existsSync()) _photo = File(path);
  }

  /// Kept with every change: the phone may close the app without a word.
  void _keepDraft() {
    // The sign-in has ended, and what was typed went with it.
    if (_signIn.signedIn == null) return;
    unawaited(_signIn.session.setNameDraft(
      name: _name.text,
      photo: _photo?.path,
    ));
  }

  @override
  void dispose() {
    _again.stop();
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Whether the server can be reached, so that it can be said before the
  /// button is pressed.
  Future<void> _look() async {
    try {
      await _signIn.api.me();
      _again.stop();
      if (mounted && _offline) setState(() => _offline = false);
    } on ApiException catch (err) {
      if (err.code == 'unauthorized') return _over();
      if (!mounted || !err.isNetwork) return;
      _again.arm();
      if (_offline) return;
      Spoken.say(context, L10n.of(context).t('arrival.name.offline'));
      setState(() => _offline = true);
    }
  }

  /// The sign-in has ended meanwhile: it begins again with the address.
  Future<void> _over() async {
    await _signIn.lapse();
    if (!mounted) return;
    unawaited(Navigator.of(context).pushAndRemoveUntil<void>(
      SakinaPageRoute(builder: (_) => AddressPage(signIn: _signIn)),
      (_) => false,
    ));
  }

  void _choose(BuildContext pressed) => unawaited(offerPhoto(
        pressed,
        page: context,
        media: _picker,
        title: L10n.of(context).t('arrival.name.photo'),
        onChosen: (photo) => unawaited(_chosen(photo!)),
        onUnreadable: _unreadable,
      ));

  Future<void> _chosen(PickedMedia photo) async {
    var opens = true;
    await precacheImage(
      FileImage(photo.file),
      context,
      onError: (error, stack) => opens = false,
    );
    if (!mounted) return;
    if (!opens) return _unreadable();
    setState(() {
      _photo = photo.file;
      _photoError = null;
    });
    _keepDraft();
  }

  void _unreadable() {
    final said = L10n.of(context).t('arrival.name.error.photo');
    Spoken.say(context, said);
    setState(() => _photoError = said);
  }

  Future<void> _save() async {
    if (_busy) return;
    final l10n = L10n.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = l10n.t('arrival.name.error.empty'));
      _focus.requestFocus();
      return;
    }
    // Without a connection the phone keeps it and nobody waits.
    if (_offline) return _later(name: name);

    setState(() {
      _busy = true;
      _error = null;
    });
    Spoken.say(context, l10n.t('arrival.name.saving'));
    try {
      await _signIn.api.changeMe({'display_name': name});
      await _signIn.session.setDisplayName(name);
    } on ApiException catch (err) {
      if (err.isNetwork) return _later(name: name);
      if (err.code == 'unauthorized') return _over();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = l10n.problem(err);
      });
      _focus.requestFocus();
      return;
    }

    final photo = _photo;
    if (photo != null) {
      try {
        await _signIn.api.setMyPhoto(await _signIn.api.uploadPhoto(photo.path));
      } on ApiException catch (err) {
        if (err.isNetwork) return _later();
        if (err.details['photo'] == 'unreadable' && mounted) {
          setState(() {
            _photo = null;
            _busy = false;
          });
          _keepDraft();
          return _unreadable();
        }
        // A photo is never a reason to be stopped here.
        debugPrint('the photo was not taken (${err.code})');
      }
    }
    _signIn.finish();
  }

  /// Keeps what was not sent, goes on, and sends it when it can be.
  Future<void> _later({String? name}) async {
    if (name != null) await _signIn.session.setDisplayName(name);
    await NameLater.keep(
      _me,
      name: name,
      photo: _photo?.path,
    );
    unawaited(NameLater.send(_signIn.api, _signIn.session));
    _signIn.finish();
  }

  Widget _picture(String typed) {
    final palette = SakinaPalette.of(context);
    final photo = _photo;
    if (photo == null && typed.isEmpty) {
      return Container(
        width: _face,
        height: _face,
        decoration: BoxDecoration(color: palette.raised, shape: BoxShape.circle),
        child: Icon(SakinaIcons.camera, size: 28, color: palette.mountain),
      );
    }
    // The colour that will be theirs in everybody's list.
    return SakinaFace(
      photos: _photos,
      id: _me,
      name: typed,
      file: photo,
      size: _face,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final has = _photo != null;
    return PopScope(
      // The account is there: the button is the way on.
      canPop: !_busy,
      child: StepPage(
        back: false,
        banner: _offline ? l10n.t('arrival.name.offline') : null,
        keep: _field,
        keepFor: _error,
        button: StepButton(
          label: l10n.t(_busy ? 'arrival.name.saving' : 'arrival.name.submit'),
          busy: _busy,
          onPressed: () => unawaited(_save()),
        ),
        children: [
          StepTitle(l10n.t('arrival.name.title')),
          const SizedBox(height: SakinaSpace.x8),
          // The row has its own side room, which is that of the page.
          StepWide(
            child: ValueListenableBuilder(
              valueListenable: _name,
              builder: (context, value, _) => SakinaRow(
                face: _picture(value.text.trim()),
                // The short words: the longer ones of this page were cut in
                // Tajik, and a title here has one line.
                title: l10n.t(has ? 'you.edit.another' : 'arrival.name.photo'),
                sub: _photoError ?? (has ? null : l10n.t('arrival.name.photo.later')),
                subLines: 3,
                trailing: has
                    ? SakinaIconButton(
                        icon: SakinaIcons.close,
                        label: l10n.t('arrival.name.photo.remove'),
                        onPressed: _busy
                            ? null
                            : () {
                                setState(() => _photo = null);
                                _keepDraft();
                              },
                      )
                    : null,
                onTap: _busy ? null : () => _choose(context),
              ),
            ),
          ),
          const SizedBox(height: SakinaSpace.x12),
          SakinaField(
            key: _field,
            controller: _name,
            focusNode: _focus,
            autofocus: true,
            label: l10n.t('arrival.name.label'),
            foot: l10n.t('arrival.name.hint'),
            error: _error,
            maxLength: _longest,
            capitals: TextCapitalization.words,
            autofill: const [AutofillHints.name],
            action: TextInputAction.done,
            onChanged: (_) {
              _keepDraft();
              if (_error != null) setState(() => _error = null);
            },
            onSubmitted: (_) => unawaited(_save()),
          ),
        ],
      ),
    );
  }
}
