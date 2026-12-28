// A file as a message: a button, its name and its size.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../phone.dart';
import '../../../../settings.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../bubble.dart';
import '../../../button.dart';
import '../../../icons.dart';
import '../../../../layout.dart';
import '../../../motion_primitives.dart';
import '../../../moving.dart';
import '../../../notice.dart';
import '../../section.dart';
import 'file_name.dart';
import 'holding.dart';
import 'picture_block.dart' show goingWords;

class FileRow extends StatefulWidget {
  const FileRow({
    super.key,
    required this.scope,
    required this.message,
    required this.mine,
    required this.stamp,
  });

  final SectionScope scope;
  final Message message;
  final bool mine;

  /// The time, beside the size. Null where it stands under the words.
  final SakinaStamp? stamp;

  static const double button = 44;
  static const double _apart = 10;
  static const double _end = 6;

  /// A press on it is taken so far round the button and the words, which makes
  /// it 48 high to a finger.
  static const double _round = (SakinaLayout.tapTarget - button) / 2;

  @override
  State<FileRow> createState() => _FileRowState();
}

class _FileRowState extends State<FileRow> {
  late Listenable _heard;

  Message get _message => widget.message;

  @override
  void initState() {
    super.initState();
    _listen();
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  void _listen() => _heard = widget.scope.media.loading..addListener(_look);

  @override
  void didUpdateWidget(FileRow old) {
    super.didUpdateWidget(old);
    if (old.scope.media != widget.scope.media) {
      _heard.removeListener(_look);
      _listen();
    }
    if (old.message.here != _message.here) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _look());
    }
  }

  @override
  void dispose() {
    _heard.removeListener(_look);
    super.dispose();
  }

  void _look() {
    if (!mounted) return;
    final here = _message.here;
    if (here != null && widget.scope.media.waitingNow(here) == null) {
      unawaited(widget.scope.media.waiting(here).then((file) {
        if (mounted && file != null) setState(() {});
      }));
    }
    setState(() {});
  }

  String get _name => _message.mediaName ?? L10n.of(context).t('kit.file');

  /// Hands the file to whatever on the phone opens its kind.
  Future<void> _open(File file) async {
    final l10n = L10n.of(context);
    final name = _name;
    final mime = _message.payload['mime'] as String? ?? MediaService.mimeFor(name);
    final opened = await Phone.openFile(path: file.path, mime: mime);
    if (opened || !mounted) return;
    showSakinaSnack(context, l10n.t('app.file_cannot_open', {'name': name}));
  }

  /// Fetches the file and opens it, unless the person has gone elsewhere by
  /// then.
  Future<void> _fetch() async {
    final file = await bring(widget.scope, _message,
        key: _message.mediaKey!, sort: LoadSort.files, size: _message.mediaSize);
    if (file == null || !mounted || !(RouteHere.of(context)?.isCurrent ?? false)) return;
    await _open(file);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final ink = BubbleInk.of(context, mine: widget.mine);
    final held = heldOf(widget.scope.media, _message);
    final repository = widget.scope.repository;
    final size = sizeWords(l10n, _message.mediaSize);
    final going = held.held == Held.sending && _message.state != MessageState.failed;

    return ListenableBuilder(
      listenable: going
          ? Listenable.merge([repository, repository.progressOf(_message.clientId)])
          : held.held == Held.loading
              ? widget.scope.media.receivedOf(_message.mediaKey!)
              : const AlwaysStoppedAnimation(0),
      builder: (context, _) {
        final IconData icon;
        var facts = size;
        var moving = false;
        VoidCallback? press;
        String said;
        switch (held.held) {
          case Held.sending when going:
            final words = goingWords(l10n, repository, _message);
            icon = SakinaIcons.close;
            facts = words.shown;
            moving = words.moving;
            said = '${l10n.t('kit.cancel')}. ${words.said}';
            press = () => unawaited(repository.discard(_message.chatId, _message.clientId));
          case Held.sending:
            // It has not gone. A press on it is a press on its message, which has
            // what can be done about that.
            icon = SakinaIcons.file;
            said = size;
          case Held.here:
            icon = SakinaIcons.file;
            facts = '';
            said = l10n.t('kit.file');
            final file = held.file;
            if (file != null) press = () => unawaited(_open(file));
          case Held.away:
            icon = SakinaIcons.bring;
            said = l10n.t('kit.download', {'size': size});
            if (_message.mediaKey != null) press = () => unawaited(_fetch());
          case Held.loading:
            icon = SakinaIcons.close;
            facts = shareWords(
                l10n,
                widget.scope.media.receivedOf(_message.mediaKey!).value,
                _message.mediaSize);
            moving = true;
            said = '${l10n.t('kit.cancel')}. $facts';
            press = () => stopBringing(widget.scope, _message.mediaKey!);
          case Held.failed:
            icon = SakinaIcons.failed;
            facts = l10n.t('kit.not_downloaded');
            said = '${l10n.t('kit.not_downloaded')}. ${l10n.t('kit.retry')}';
            press = () => unawaited(_fetch());
        }

        final sign = Icon(icon, color: ink.ink);
        final corner = isApple(context) ? 14.0 : 12.0;
        final time = widget.stamp;
        return SakinaPress(
          onTap: press,
          button: press != null,
          label: '$_name. $said',
          corner: corner + FileRow._round,
          child: Padding(
            padding: const EdgeInsets.all(FileRow._round),
            child: Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: ink.within,
                  borderRadius: BorderRadius.circular(corner),
                ),
                child: SizedBox.square(
                  dimension: FileRow.button,
                  child: moving ? Breathing(waiting: true, child: sign) : sign,
                ),
              ),
              const SizedBox(width: FileRow._apart),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: FileRow._end),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FileName(
                        _name,
                        style: SakinaType.body
                            .copyWith(color: ink.ink, fontWeight: FontWeight.w500),
                      ),
                      if (facts.isNotEmpty || time != null)
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: SakinaSpace.x8,
                          children: [
                            Text(facts, style: SakinaType.num.copyWith(color: ink.ink2)),
                            if (time != null) time,
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          ),
        );
      },
    );
  }
}
