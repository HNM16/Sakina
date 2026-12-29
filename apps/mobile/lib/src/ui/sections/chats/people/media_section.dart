// The photos and files of a chat, from what this phone holds: the newest on the
// page of a person or a room, and all of them on a page of their own.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../still.dart';
import '../../../../when.dart';
import '../../../icons.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../../row.dart';
import '../../section.dart';
import '../media/picture_tile.dart';
import 'people_parts.dart';

bool _isPicture(Message message) =>
    message.mediaKind == 'image' || message.mediaKind == 'video';

/// Reads the media of a chat, and reads it again when the chats change.
class _Media extends StatefulWidget {
  const _Media({super.key, required this.scope, required this.chatId, required this.builder});

  final SectionScope scope;
  final String chatId;
  final Widget Function(BuildContext context, List<Message> media) builder;

  @override
  State<_Media> createState() => _MediaState();
}

class _MediaState extends State<_Media> {
  List<Message> _media = const [];
  bool _reading = false;
  bool _again = false;

  @override
  void initState() {
    super.initState();
    widget.scope.repository.addListener(_read);
    _read();
  }

  @override
  void dispose() {
    widget.scope.repository.removeListener(_read);
    super.dispose();
  }

  Future<void> _read() async {
    if (_reading) {
      _again = true;
      return;
    }
    _reading = true;
    do {
      _again = false;
      final found = await widget.scope.repository.people.mediaIn(widget.chatId);
      if (!mounted) return;
      if (!listEquals(
        [for (final one in found) one.clientId],
        [for (final one in _media) one.clientId],
      )) {
        takeWhenStill(() => _media = found);
      }
    } while (_again);
    _reading = false;
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _media);
}

/// Three squares across, 4 apart.
class _Grid extends StatelessWidget {
  const _Grid({required this.scope, required this.pictures});

  final SectionScope scope;
  final List<Message> pictures;

  @override
  Widget build(BuildContext context) {
    final side = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: LayoutBuilder(
        builder: (context, room) {
          final size = (room.maxWidth - 8) / 3;
          return Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final picture in pictures)
                PictureTile(
                  key: ValueKey(picture.clientId),
                  scope: scope,
                  message: picture,
                  size: size,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// A file opens the chat where it was sent.
Widget _fileRow(BuildContext context, SectionScope scope, Message file) {
  final l10n = L10n.of(context);
  return SakinaRow(
    key: ValueKey(file.clientId),
    icon: SakinaIcons.file,
    title: file.mediaName ?? l10n.t('kit.file'),
    sub: '${sizeWords(l10n, file.mediaSize)}, ${dateWords(l10n, file.createdAt)}',
    onTap: () => scope.pages.chat(context, scope, file.chatId, seq: file.seq),
  );
}

/// The section of a page: nothing at all while there is nothing.
class MediaSection extends StatelessWidget {
  const MediaSection({
    super.key = const ValueKey('media'),
    required this.scope,
    required this.chatId,
  });

  final SectionScope scope;
  final String chatId;

  static const _shown = 3;

  @override
  Widget build(BuildContext context) => _Media(
        key: ValueKey(chatId),
        scope: scope,
        chatId: chatId,
        builder: (context, media) {
          if (media.isEmpty) return const SizedBox.shrink();
          final l10n = L10n.of(context);
          final pictures = media.where(_isPicture).toList();
          final files = media.where((one) => !_isPicture(one)).toList();
          return SakinaGroup(
            title: l10n.t('people.person.media'),
            children: [
              if (pictures.isNotEmpty)
                _Grid(scope: scope, pictures: pictures.take(_shown).toList()),
              for (final file in files.take(_shown)) _fileRow(context, scope, file),
              if (pictures.length > _shown || files.length > _shown)
                SakinaRow(
                  title: l10n.t('app.media_all'),
                  goesOn: true,
                  onTap: () => Navigator.of(context).push<void>(
                    SakinaPageRoute(
                      builder: (_) => MediaPage(scope: scope, chatId: chatId),
                    ),
                  ),
                ),
            ],
          );
        },
      );
}

/// All of them: the photos first, then the files.
class MediaPage extends StatelessWidget {
  const MediaPage({super.key, required this.scope, required this.chatId});

  final SectionScope scope;
  final String chatId;

  @override
  Widget build(BuildContext context) => PeopleView(
        scope: scope,
        builder: (context) => SakinaPage(
          title: SakinaTitle(
            L10n.of(context).t('people.person.media'),
            sub: chatById(scope, chatId)?.title,
          ),
          slivers: [
            SliverToBoxAdapter(
              child: _Media(
                scope: scope,
                chatId: chatId,
                builder: (context, media) {
                  final files = media.where((one) => !_isPicture(one));
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      _Grid(scope: scope, pictures: media.where(_isPicture).toList()),
                      for (final file in files) _fileRow(context, scope, file),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      );
}
