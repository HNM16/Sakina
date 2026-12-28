// Where a message is written: the field, the clip and Send, with what is being
// answered or changed over them.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../motion.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../glass.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../person.dart';
import '../../section.dart';
import '../chat_words.dart';
import '../send_button.dart';
import '../voice/voice_row.dart';
import 'attach.dart';
import 'limits.dart';
import 'send_page.dart';

/// Where a message is written.
class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.scope,
    required this.chatId,
    this.replyTo,
    this.editing,
    required this.onLeaveReply,
    required this.onLeaveEditing,
    required this.onSent,
    this.focusFirst = false,
    this.arrived,
  });

  final SectionScope scope;
  final String chatId;

  /// The message that is being answered.
  final Message? replyTo;

  /// The message whose words are being changed.
  final Message? editing;
  final VoidCallback onLeaveReply;
  final VoidCallback onLeaveEditing;

  /// Given the clientId of what was just put on its way.
  final ValueChanged<String> onSent;

  /// The keyboard comes up with the page.
  final bool focusFirst;

  /// A camera photo that Android gave back late.
  final PickedMedia? arrived;

  @override
  State<Composer> createState() => _ComposerState();
}

/// What of the composer follows the words in the field: it is built anew only
/// when one of these changes.
typedef _Follows = ({bool send, bool may, String? note, bool over});

class _ComposerState extends State<Composer> {
  final _text = TextEditingController();
  late final _focus = FocusNode(onKeyEvent: _key);
  final _fieldKey = GlobalKey();
  late _Follows _follows;

  /// The answered message that was kept with the draft.
  Message? _kept;

  /// Its number, while that message is not read from the phone yet.
  int? _wanted;

  /// What stood in the field while a message is changed.
  String _aside = '';

  /// Something is being recorded.
  bool _busy = false;
  bool _sending = false;

  SectionScope get _scope => widget.scope;
  Message? get _reply => widget.editing != null ? null : widget.replyTo ?? _kept;

  @override
  void initState() {
    super.initState();
    final draft = _scope.repository.draftOf(widget.chatId);
    final editing = widget.editing;
    if (editing != null) {
      _aside = draft?.text ?? '';
      _write(_wordsOf(editing));
    } else {
      _write(draft?.text ?? '');
    }
    if (widget.replyTo == null) _wanted = draft?.replyToSeq;
    _find();
    if (_wanted != null) _scope.repository.addListener(_find);
    _follows = _look();
    _text.addListener(_followed);
    final arrived = widget.arrived;
    if (arrived != null) _openLate(arrived);
  }

  @override
  void didUpdateWidget(Composer old) {
    super.didUpdateWidget(old);
    final editing = widget.editing;
    var focus = false;
    if (old.editing?.clientId != editing?.clientId) {
      if (editing != null) {
        if (old.editing == null) _aside = _text.text;
        _write(_wordsOf(editing));
        focus = true;
      } else {
        _write(_left(old));
      }
    }
    if (old.replyTo?.clientId != widget.replyTo?.clientId) {
      _kept = null;
      _forget();
      focus = focus || widget.replyTo != null;
      if (editing == null) _keep();
    }
    if (focus) _focus.requestFocus();
    if (widget.arrived != null && widget.arrived != old.arrived) _openLate(widget.arrived!);
    _follows = _look();
  }

  @override
  void dispose() {
    _scope.repository.removeListener(_find);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- the draft

  void _write(String words) => _text.value = TextEditingValue(
        text: words,
        selection: TextSelection.collapsed(offset: words.length),
      );

  /// Reads the answered message of the draft, once the phone has it.
  void _find() {
    final seq = _wanted;
    if (seq == null) return;
    final message = _scope.repository.messageAt(widget.chatId, seq);
    if (message == null) return;
    _forget();
    if (message.deleted) return;
    if (!mounted) return;
    setState(() => _kept = message);
  }

  void _forget() {
    if (_wanted == null) return;
    _wanted = null;
    _scope.repository.removeListener(_find);
  }

  void _keep() => unawaited(_scope.repository.saveDraft(
        widget.chatId,
        _text.text,
        replyToSeq: _reply?.seq ?? _wanted,
      ));

  /// A person typed: a message of one's own is kept, and the others are told.
  void _typed(String words) {
    _scope.voices.touched();
    if (widget.editing != null) return;
    _keep();
    if (words.trim().isNotEmpty) _scope.repository.notifyTyping(widget.chatId);
  }

  /// What stands in the field after a message was changed there: what stood
  /// there before. New words for a message that somebody deleted meanwhile stay
  /// too, to be sent as a message of their own or taken away.
  String _left(Composer old) {
    final seq = old.editing?.seq;
    final written = _text.text.trim();
    if (seq == null ||
        !_scope.repository.wasDeleted(widget.chatId, seq) ||
        written.isEmpty ||
        written == _wordsOf(old.editing!).trim()) {
      return _aside;
    }
    final both = _aside.trim().isEmpty ? written : '$_aside\n$written';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keep();
    });
    return both;
  }

  // ------------------------------------------------------------------ counting

  static String _wordsOf(Message message) =>
      (message.isMedia ? message.caption : message.text) ?? '';

  _Follows _look() {
    final words = _text.text.trim();
    final editing = widget.editing;
    final most = editing != null && editing.isMedia ? captionLimit : textLimit;
    final length = words.length;
    final over = length > most;
    final String? note = over
        ? 'conversations.too_long|${length - most}'
        : length >= most - warnBefore
            ? 'conversations.letters_left|${most - length}'
            : null;
    final changed = editing == null || words != _wordsOf(editing).trim();
    // A caption may be taken away; a message cannot be made empty.
    final empty = words.isEmpty && !(editing != null && editing.isMedia);
    return (
      send: !_busy && (editing != null || words.isNotEmpty),
      may: !over && !empty && changed && !_sending,
      note: note,
      over: over,
    );
  }

  void _followed() {
    final now = _look();
    if (now != _follows) setState(() => _follows = now);
  }

  // ------------------------------------------------------------------- sending

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final enter = event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    // With Shift it is a new line, which the field makes by itself.
    if (!enter || HardwareKeyboard.instance.isShiftPressed) return KeyEventResult.ignored;
    if (_text.value.composing.isValid && !_text.value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) unawaited(_send());
    return KeyEventResult.handled;
  }

  Future<void> _send() async {
    if (_sending || !_look().may) return;
    final written = _text.text;
    final editing = widget.editing;
    final l10n = L10n.of(context);
    final repository = _scope.repository;
    setState(() {
      _sending = true;
      _follows = _look();
    });
    try {
      if (editing != null) {
        final seq = editing.seq;
        seq == null
            ? await repository.rewrite(widget.chatId, editing.clientId, written.trim())
            : await repository.editText(widget.chatId, seq, written.trim());
        if (mounted) widget.onLeaveEditing();
        return;
      }
      final reply = _reply;
      final id = await repository.sendText(widget.chatId, written, replyToSeq: reply?.seq);
      if (id == null || !mounted) return;
      // What was typed meanwhile stays.
      final now = _text.text;
      if (now.startsWith(written)) _write(now.substring(written.length));
      _sent(id, reply);
      if (_text.text.isNotEmpty) _keep();
    } catch (err) {
      debugPrint('a message was not sent (${err.runtimeType})');
      if (mounted) {
        showSakinaSnack(
            context, err is ApiException ? l10n.problem(err) : l10n.t('app.not_kept'));
      }
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
          _follows = _look();
        });
      }
    }
  }

  /// Something is on its way: whoever is told, and the answer is over.
  void _sent(String id, Message? reply) {
    SakinaHaptics.sent(context);
    widget.onSent(id);
    if (reply == null) return;
    _leaveReply();
  }

  void _leaveReply() {
    setState(() => _kept = null);
    _forget();
    widget.onLeaveReply();
  }

  // ------------------------------------------------------------------ attaching

  void _attach(BuildContext button) => unawaited(showAttach(
        button,
        page: context,
        scope: _scope,
        chatId: widget.chatId,
        onPicked: _preview,
      ));

  void _preview(PickedMedia picked) {
    final reply = _reply;
    unawaited(openSendPage(
      context,
      scope: _scope,
      chatId: widget.chatId,
      picked: picked,
      replyToSeq: reply?.seq,
      onSent: (id) {
        if (!mounted) return;
        _sent(id, reply);
        if (widget.editing == null) _keep();
      },
    ));
  }

  /// The page of a photo that came back late opens by itself.
  void _openLate(PickedMedia photo) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _preview(photo);
      });

  // ------------------------------------------------------------------- drawing

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final media = MediaQuery.of(context);
    final note = _follows.note;
    final strip = _strip(context);
    // On a wide screen it stands in the column of the chat.
    final aside =
        math.max(0.0, SakinaPageSides.of(context) - SakinaLayout.of(context).gutter);

    final row = VoiceRow(
      key: const ValueKey('row'),
      scope: _scope,
      chatId: widget.chatId,
      replyToSeq: _reply?.seq,
      onGlass: strip != null || note != null,
      onSent: (id) {
        if (mounted) _sent(id, _reply);
      },
      onBusy: (busy) {
        if (!mounted || busy == _busy) return;
        setState(() {
          _busy = busy;
          _follows = _look();
        });
      },
      resting: _row,
    );

    final parts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (strip != null) strip,
        if (note != null) _Note(note, over: _follows.over),
        row,
      ],
    );

    if (!apple) {
      return ColoredBox(
        color: palette.bar,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            aside + SakinaSpace.x8 + media.padding.left,
            SakinaSpace.x8,
            aside + SakinaSpace.x8 + media.padding.right,
            SakinaSpace.x8 + media.padding.bottom,
          ),
          child: parts,
        ),
      );
    }

    final side = math.max(SakinaSpace.x16, SakinaLayout.of(context).gutter) + aside;
    final low = math.max(SakinaSpace.x8, media.padding.bottom - 10);
    // With something over the field all of it is one piece of glass, eight
    // wider than the pieces are; without, each of the three is its own. The
    // pieces are 44 in places of 48 to a finger.
    final one = strip != null || note != null;
    final inside = one ? SakinaSpace.x8 : 0.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        side + media.padding.left - (one ? SakinaSpace.x8 : _overhang),
        one ? SakinaSpace.x8 : SakinaSpace.x8 - _overhang,
        side + media.padding.right - (one ? SakinaSpace.x8 : _overhang),
        one ? low : low - _overhang,
      ),
      // Always the same tree, so that the field is not made anew.
      child: Stack(
        children: [
          if (one)
            Positioned.fill(
              key: const ValueKey('piece'),
              child: SakinaGlass(
                borderRadius: BorderRadius.circular(30),
                child: const SizedBox.expand(),
              ),
            ),
          Padding(
            key: const ValueKey('parts'),
            padding: EdgeInsets.fromLTRB(
              inside == 0 ? 0 : inside - _overhang,
              inside,
              inside == 0 ? 0 : inside - _overhang,
              inside == 0 ? 0 : inside - _overhang,
            ),
            child: parts,
          ),
        ],
      ),
    );
  }

  /// What the place of a button reaches past its piece of glass.
  static const double _overhang = 2;

  /// What is answered or changed, with the cross that leaves it.
  Widget? _strip(BuildContext context) {
    final editing = widget.editing;
    final message = editing ?? _reply;
    if (message == null) return null;
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final repository = _scope.repository;
    final line = messageLine(l10n, message);

    final String title;
    if (editing != null) {
      title = l10n.t('conversations.editing');
    } else if (message.senderId == repository.selfId) {
      title = l10n.t('conversations.you');
    } else {
      final chat = repository.chats.where((c) => c.id == widget.chatId).firstOrNull;
      title = personName(l10n,
          known: repository.nameOf(message.senderId),
          user: memberOf(chat, message.senderId));
    }

    final quote = Padding(
      padding: apple
          ? const EdgeInsets.symmetric(horizontal: 14, vertical: 2)
          : const EdgeInsets.fromLTRB(14, 5, 14, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SakinaType.label.copyWith(color: palette.ink),
          ),
          Row(
            spacing: SakinaSpace.x4,
            children: [
              if (line.icon != null) Icon(line.icon, size: 16, color: palette.ink),
              Expanded(
                child: Text(
                  line.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SakinaType.sub.copyWith(color: palette.ink),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final cross = SakinaPlateScope(
      plate: apple ? SakinaPlate.round : null,
      child: SakinaIconButton(
        icon: SakinaIcons.close,
        label: l10n.t('kit.close'),
        color: apple ? palette.ink : palette.mountain,
        onPressed: editing != null ? widget.onLeaveEditing : _leaveReplyAndKeep,
      ),
    );

    return Padding(
      // Its words start where the field's words do.
      padding: apple
          ? const EdgeInsets.only(left: 52, bottom: SakinaSpace.x4)
          : const EdgeInsets.only(bottom: 6),
      child: Row(
        spacing: SakinaSpace.x4,
        children: [
          Expanded(
            child: apple
                ? quote
                : DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.raised,
                      borderRadius: BorderRadius.circular(SakinaShape.of(context).control),
                    ),
                    child: quote,
                  ),
          ),
          cross,
        ],
      ),
    );
  }

  void _leaveReplyAndKeep() {
    _leaveReply();
    // The page takes its message away with the next frame.
    unawaited(_scope.repository.saveDraft(widget.chatId, _text.text));
  }

  /// The clip, the field and Send or the microphone.
  Widget _row(BuildContext context, Widget microphone) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final shape = SakinaShape.of(context);
    final scale = MediaQuery.textScalerOf(context);
    final line = scale.scale(22);
    // The buttons stay beside the middle of the last line.
    final lift = math.max(0.0, (line - 22) / 2);
    // Over a piece of glass there is no more glass under a button.
    final one = _reply != null || widget.editing != null || _follows.note != null;
    final plate = apple && !one ? SakinaPlate.alone : null;

    Widget placed(Widget button) => Padding(
          padding: EdgeInsets.only(bottom: lift),
          child: SakinaPlateScope(plate: plate, child: button),
        );

    final attach = placed(Builder(
      builder: (button) => SakinaIconButton(
        icon: SakinaIcons.attach,
        label: l10n.t('kit.attach'),
        color: apple ? palette.ink : palette.ink2,
        onPressed: _busy ? null : () => _attach(button),
      ),
    ));

    final field = TextField(
      // It moves between what it stands on, and is not made anew: the keyboard
      // stays with it.
      key: _fieldKey,
      controller: _text,
      focusNode: _focus,
      autofocus: widget.focusFirst || widget.replyTo != null || widget.editing != null,
      minLines: 1,
      maxLines: 5,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      textCapitalization: TextCapitalization.sentences,
      style: SakinaType.body.copyWith(color: palette.ink),
      onChanged: _typed,
      decoration: InputDecoration(
        hintText: l10n.t('kit.message'),
        hintMaxLines: 1,
        hintStyle: SakinaType.body.copyWith(color: SakinaGlass.quiet(context)),
        isDense: true,
        filled: false,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: EdgeInsets.fromLTRB(14, apple ? 11 : 13, apple ? 14 : 0, apple ? 11 : 13),
        constraints: const BoxConstraints(),
      ),
    );

    final trailing = _follows.send
        ? Padding(
            padding: EdgeInsets.only(bottom: lift),
            child: SendButton(onPressed: _follows.may ? () => unawaited(_send()) : null),
          )
        : placed(microphone);

    final radius = BorderRadius.circular(apple ? 22 : shape.control);
    Widget box = ConstrainedBox(
      constraints: BoxConstraints(minHeight: apple ? 44 : SakinaLayout.tapTarget),
      child: apple
          ? field
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [Expanded(child: field), attach],
            ),
    );
    // The ring of the field that is written in.
    box = ListenableBuilder(
      listenable: _focus,
      builder: (context, child) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: _focus.hasPrimaryFocus
              ? Border.all(color: palette.accent, width: 2)
              : null,
        ),
        child: child,
      ),
      child: box,
    );
    box = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _focus.requestFocus,
      child: box,
    );
    if (apple) {
      // On a piece of glass the field is a fill of the ink and no glass.
      box = one
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: palette.ink.withValues(alpha: SakinaIconButton.fill(context)),
                borderRadius: radius,
              ),
              child: box,
            )
          : SakinaGlass(borderRadius: radius, child: box);
      box = Padding(padding: const EdgeInsets.symmetric(vertical: _overhang), child: box);
    } else {
      box = DecoratedBox(
        decoration: BoxDecoration(color: palette.fieldBar, borderRadius: radius),
        child: box,
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      // Four on Android; on an iPhone eight between the pieces.
      spacing: apple ? SakinaSpace.x8 - _overhang : SakinaSpace.x4,
      children: [
        if (apple) attach,
        Expanded(child: box),
        trailing,
      ],
    );
  }
}

/// How many letters are left, or how many are over.
class _Note extends StatelessWidget {
  const _Note(this.note, {required this.over});

  /// The key of the sentence and its number.
  final String note;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    final [key, count] = note.split('|');
    return Padding(
      padding: const EdgeInsets.fromLTRB(SakinaSpace.x8, 0, SakinaSpace.x8, 6),
      child: Semantics(
        liveRegion: over,
        child: Text(
          L10n.of(context).t(key, {'n': count}),
          style: SakinaType.sub.copyWith(color: over ? palette.lossInk : palette.ink2),
        ),
      ),
    );
  }
}
