// Making a channel, and changing a channel or a group: one form.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../models.dart';
import '../../../../motion.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../field.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../section.dart';
import 'people_parts.dart';
import 'room_form.dart';

/// What was typed into a form that was left without saving.
typedef KeptForm = ({String name, String about, String handle, PhotoChange? photo});

/// What the @name field says about what stands in it.
enum _Name { none, letters, start, short, checking, free, own, taken, offline, failed }

class RoomFormPage extends StatefulWidget {
  const RoomFormPage.newChannel({super.key, required this.scope})
      : chatId = null,
        kept = null;

  const RoomFormPage.edit({
    super.key,
    required this.scope,
    required String this.chatId,
    this.kept,
  });

  final SectionScope scope;

  /// The room that is changed. Null: a new channel.
  final String? chatId;

  /// What the page holds again, after changes were left unsaved.
  final KeptForm? kept;

  /// The most letters of what a room is about, as this form takes them.
  static const aboutLongest = 200;
  static const handleLongest = 32;

  @override
  State<RoomFormPage> createState() => _RoomFormPageState();
}

class _RoomFormPageState extends State<RoomFormPage> {
  final _name = TextEditingController();
  final _about = TextEditingController();
  final _handle = TextEditingController();
  final _unanswered = UnansweredRoom();

  /// What the room had when the form opened, to know what was changed.
  String _hadName = '';
  String _hadAbout = '';
  String _hadHandle = '';

  late final bool _channel;
  PhotoChange? _photo;
  _Name _verdict = _Name.none;
  Object? _nameError;
  Timer? _wait;
  bool _busy = false;
  bool _saved = false;
  bool _wasOffline = false;
  Object? _error;

  SectionScope get _scope => widget.scope;
  String? get _room => widget.chatId;
  bool get _edits => _room != null;

  String get _typedHandle => bareName(_handle.text);

  @override
  void initState() {
    super.initState();
    final chat = _room == null ? null : chatById(_scope, _room!);
    _channel = chat == null || chat.kind == 'channel';
    _hadName = chat?.title ?? '';
    _hadAbout = chat?.description ?? '';
    _hadHandle = chat?.username ?? '';
    _name.text = widget.kept?.name ?? _hadName;
    _about.text = widget.kept?.about ?? _hadAbout;
    _handle.text = widget.kept?.handle ?? _hadHandle;
    _photo = widget.kept?.photo;
    _wasOffline = isOffline(_scope.repository);
    _scope.repository.addListener(_heard);
    _verdict = _hadHandle.isEmpty ? _Name.none : _Name.own;
    if (_typedHandle != _hadHandle) _read();
  }

  @override
  void dispose() {
    _scope.repository.removeListener(_heard);
    _wait?.cancel();
    _name.dispose();
    _about.dispose();
    _handle.dispose();
    super.dispose();
  }

  void _heard() {
    final offline = isOffline(_scope.repository);
    if (offline == _wasOffline) return;
    _wasOffline = offline;
    if (_typedHandle != _hadHandle) setState(_read);
  }

  /// Says what can be said of the @name at once, and asks the server a moment
  /// after the last letter.
  void _read() {
    _wait?.cancel();
    _nameError = null;
    final handle = _typedHandle;
    if (handle.isEmpty) {
      _verdict = _Name.none;
    } else if (handle == _hadHandle) {
      _verdict = _Name.own;
    } else if (!RegExp(r'^[a-z0-9_]+$').hasMatch(handle)) {
      _verdict = _Name.letters;
    } else if (!RegExp('^[a-z]').hasMatch(handle)) {
      _verdict = _Name.start;
    } else if (handle.length < 5) {
      _verdict = _Name.short;
    } else if (isOffline(_scope.repository)) {
      _verdict = _Name.offline;
    } else {
      _verdict = _Name.checking;
      _wait = Timer(SakinaMotion.typedPause, () => _ask(handle));
    }
  }

  Future<void> _ask(String handle) async {
    try {
      final status = await _scope.repository.people.nameStatus(handle, chatId: _room);
      if (!mounted || handle != _typedHandle) return;
      setState(() => _verdict = switch (status.state) {
            NameState.free => _Name.free,
            NameState.yours => _Name.own,
            NameState.taken => _Name.taken,
          });
      if (_verdict == _Name.free) {
        Spoken.say(context, L10n.of(context).t('you.username.free', {'name': handle}));
      }
    } on ApiException catch (err) {
      if (!mounted || handle != _typedHandle) return;
      setState(() {
        _verdict = _Name.failed;
        _nameError = err;
      });
    }
  }

  bool get _dirty =>
      _name.text.trim() != _hadName ||
      _about.text.trim() != _hadAbout ||
      (_channel && _typedHandle != _hadHandle) ||
      _photo != null;

  bool get _ready =>
      _name.text.trim().isNotEmpty &&
      !isOffline(_scope.repository) &&
      (!_channel || const {_Name.none, _Name.free, _Name.own}.contains(_verdict)) &&
      (!_edits || _dirty);

  void _face(BuildContext pressed) {
    final chat = _room == null ? null : chatById(_scope, _room!);
    final has = _photo == null ? chat?.avatarKey != null : _photo!.photo != null;
    unawaited(choosePhoto(
      pressed,
      _scope,
      page: context,
      has: has,
      // Taking away what was never there is no change.
      onChange: (change) => setState(() => _photo =
          change.photo == null && chat?.avatarKey == null ? null : change),
    ));
  }

  Future<void> _send() async {
    if (_busy || !_ready) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final handle = _typedHandle;
    try {
      if (_edits) {
        await _save(handle);
      } else {
        await _make(handle);
      }
    } on ApiException catch (err) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        // Somebody took the @name since it was asked about.
        if (err.code == 'conflict' && err.message.contains('is already taken')) {
          _verdict = _Name.taken;
        } else {
          _error = err;
        }
      });
    }
  }

  Future<void> _make(String handle) async {
    final repository = _scope.repository;
    final title = _name.text.trim();
    final l10n = L10n.of(context);
    final navigator = Navigator.of(context);
    var chat = await _unanswered.alreadyMade(repository, kind: 'channel', title: title);
    if (chat == null) {
      chat = await _unanswered.send<ChatSummary>(
        repository,
        title,
        () => repository.people.createChannel(
          title: title,
          description: _about.text.trim().isEmpty ? null : _about.text.trim(),
          username: handle.isEmpty ? null : handle,
          photo: _photo?.photo,
        ),
      );
    } else if (_photo?.photo case final photo?) {
      await repository.people.setRoomPhoto(chat.id, photo).catchError((Object _) {});
    }
    if (!mounted) return;
    _scope.pages.chat(context, _scope, chat.id, fresh: true).ignore();
    Spoken.say(navigator.context, l10n.t('people.made.channel'));
  }

  Future<void> _save(String handle) async {
    final people = _scope.repository.people;
    final room = _room!;
    final navigator = Navigator.of(context);
    if (_photo case final change?) {
      await people.setRoomPhoto(room, change.photo);
      // Done, whatever comes of the rest.
      _photo = null;
    }
    final name = _name.text.trim();
    final about = _about.text.trim();
    final renamed = name != _hadName;
    final told = about != _hadAbout;
    final moved = _channel && handle != _hadHandle;
    if (renamed || told || moved) {
      await people.changeRoom(
        room,
        title: renamed ? name : null,
        description: told ? about : null,
        username: moved ? handle : null,
      );
    }
    _saved = true;
    if (mounted) await navigator.maybePop();
  }

  /// Left with changes that were not saved: say so, and offer the page again.
  void _left(bool popped, Object? result) {
    if (!popped || !_edits || _saved || _busy || !_dirty) return;
    final navigator = Navigator.of(context);
    final scope = _scope;
    final room = _room!;
    final KeptForm kept = (
      name: _name.text,
      about: _about.text,
      handle: _handle.text,
      photo: _photo,
    );
    final l10n = L10n.of(context);
    showSakinaSnack(
      navigator.context,
      l10n.t('you.edit.unsaved'),
      action: l10n.t('kit.undo'),
      onAction: () => navigator
          .push<void>(
            SakinaPageRoute(
              builder: (_) => RoomFormPage.edit(scope: scope, chatId: room, kept: kept),
            ),
          )
          .ignore(),
    );
  }

  @override
  Widget build(BuildContext context) => PopScope(
        onPopInvokedWithResult: _left,
        child: PeopleView(scope: _scope, builder: _page),
      );

  Widget _page(BuildContext context) {
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    final palette = SakinaPalette.of(context);
    final offline = isOffline(repository);
    final chat = _room == null ? null : chatById(_scope, _room!);
    final owns = !_edits || chat?.role == 'owner';
    final named = _name.text.trim().isNotEmpty;

    final banner = !offline
        ? null
        : _edits
            ? ConnectionBanner(repository: repository)
            : SakinaBanner(icon: SakinaIcons.offline, text: l10n.t('people.make.offline'));

    return SakinaPage(
      title: SakinaTitle(
        l10n.t(
          !_edits
              ? 'people.new.channel'
              : _channel
                  ? 'people.channel.edit_title'
                  : 'people.group.edit_title',
        ),
      ),
      banner: banner,
      slivers: [
        sliverOf([
          FormColumn(
            children: [
              NameRow(
                scope: _scope,
                chat: chat,
                name: _name,
                hint: l10n.t(
                  _channel ? 'people.channel.name_hint' : 'people.group.name_hint',
                ),
                channel: _channel,
                photo: _photo,
                onFace: _face,
                onChanged: (_) => setState(() => _error = null),
              ),
              SakinaField(
                controller: _about,
                label: l10n.t(_channel ? 'people.channel.about' : 'people.group.about'),
                foot: l10n.t(
                  _channel ? 'people.channel.about_hint' : 'people.group.about_hint',
                ),
                lines: 3,
                // What is longer already is not cut by opening the page.
                maxLength: math.max(RoomFormPage.aboutLongest, _hadAbout.length),
                capitals: TextCapitalization.sentences,
                onChanged: (_) => setState(() => _error = null),
              ),
              if (_channel) _nameField(l10n, owns: owns),
            ],
          ),
        ]),
      ],
      foot: SakinaFoot(
        children: [
          if (_error case final Object error)
            Semantics(
              liveRegion: true,
              child: Text(
                l10n.problem(error),
                style: SakinaType.sub.copyWith(color: palette.lossInk),
              ),
            ),
          SakinaButton(
            label: l10n.t(
              _edits
                  ? 'people.save'
                  : named
                      ? 'people.channel.create'
                      : 'people.make.name_first',
            ),
            kind: SakinaButtonKind.filled,
            busy: _busy,
            onPressed: _ready ? _send : null,
          ),
        ],
      ),
    );
  }

  Widget _nameField(L10n l10n, {required bool owns}) {
    final handle = _typedHandle;
    final String? foot = switch (_verdict) {
      _Name.none || _Name.own => l10n.t('app.channel_name_hint'),
      _Name.checking => l10n.t('people.channel.link_checking'),
      _Name.free => l10n.t('you.username.free', {'name': handle}),
      _Name.offline => l10n.t('you.username.offline'),
      _ => null,
    };
    final String? wrong = switch (_verdict) {
      _Name.letters => l10n.t('you.username.letters'),
      _Name.start => l10n.t('you.username.start'),
      _Name.short => l10n.t('people.channel.link_short'),
      _Name.taken => l10n.t('app.channel_name_taken', {
          'name': handle,
          // An example of the shape that is still free to be taken.
          'try': '${handle.substring(0, math.min(handle.length, 22))}_dushanbe',
        }),
      _Name.failed => l10n.problem(_nameError!),
      _ => null,
    };
    return SakinaField(
      controller: _handle,
      label: l10n.t('app.channel_name'),
      prefix: '@',
      foot: foot,
      error: wrong,
      maxLength: RoomFormPage.handleLongest,
      keyboard: TextInputType.url,
      action: TextInputAction.done,
      enabled: owns,
      onChanged: (_) => setState(() {
        _error = null;
        _read();
      }),
    );
  }
}
