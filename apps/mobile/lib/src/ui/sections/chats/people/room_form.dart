// What the pages that make and change a group or a channel have in common: the
// picture beside the name, choosing a photo, and a room whose making got no
// answer.
import 'package:flutter/material.dart';

import '../../../../api_exception.dart';
import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../media_service.dart';
import '../../../../models.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../field.dart';
import '../../../from_phone.dart';
import '../../../icons.dart';
import '../../section.dart';
import 'people_parts.dart';

/// A photo that was chosen, or with null that the one there is goes.
typedef PhotoChange = ({PickedMedia? photo});

/// Asks for a photo in a menu over [pressed], and gives what changes to
/// [onChange]: the photo made smaller, or none.
Future<void> choosePhoto(
  BuildContext pressed,
  SectionScope scope, {
  required BuildContext page,
  required bool has,
  required ValueChanged<PhotoChange> onChange,
}) =>
    offerPhoto(
      pressed,
      page: page,
      media: scope.media,
      title: L10n.of(pressed).t(has ? 'you.edit.another' : 'you.edit.pick'),
      mayRemove: has,
      onChosen: (photo) async {
        try {
          final small = photo == null ? null : await scope.media.smaller(photo);
          if (page.mounted) onChange((photo: small));
        } on Exception catch (err) {
          if (page.mounted) sayProblem(page, err);
        }
      },
    );

/// The picture of a room being made or changed, and its name beside it.
class NameRow extends StatelessWidget {
  const NameRow({
    super.key,
    required this.scope,
    required this.name,
    required this.hint,
    required this.channel,
    required this.onFace,
    required this.onChanged,
    this.chat,
    this.photo,
    this.onSubmitted,
  });

  final SectionScope scope;
  final TextEditingController name;
  final String hint;
  final bool channel;
  final ValueChanged<BuildContext> onFace;
  final ValueChanged<String> onChanged;

  /// The room that is changed, with the photo it has.
  final ChatSummary? chat;

  /// What was chosen on this page.
  final PhotoChange? photo;
  final VoidCallback? onSubmitted;

  /// The most letters of a name.
  static const longest = 128;
  static const double _face = 52;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final key = photo == null ? chat?.avatarKey : null;
    final has = photo?.photo != null || key != null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Builder(
          builder: (face) => SakinaPress(
            onTap: () => onFace(face),
            label: l10n.t(has ? 'you.edit.another' : 'you.edit.pick'),
            corner: SakinaShape.room(_face),
            child: ValueListenableBuilder(
              valueListenable: name,
              builder: (context, value, _) {
                final letters = value.text.trim();
                if (!has && letters.isEmpty) {
                  return _Blank(channel: channel);
                }
                return SakinaFace(
                  photos: scope.photos,
                  id: chat?.id ?? (channel ? 'new-channel' : 'new-group'),
                  name: letters,
                  photoKey: key,
                  file: photo?.photo?.file,
                  size: _face,
                  room: true,
                );
              },
            ),
          ),
        ),
        const SizedBox(width: SakinaSpace.x12),
        Expanded(
          child: SakinaField(
            controller: name,
            label: l10n.t('people.group.name'),
            hint: hint,
            maxLength: longest,
            capitals: TextCapitalization.sentences,
            action: TextInputAction.done,
            onChanged: onChanged,
            onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
          ),
        ),
      ],
    );
  }
}

class _Blank extends StatelessWidget {
  const _Blank({required this.channel});

  final bool channel;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);
    return SizedBox.square(
      dimension: NameRow._face,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.raised,
          borderRadius: BorderRadius.circular(SakinaShape.room(NameRow._face)),
        ),
        child: Icon(
          channel ? SakinaIcons.channel : SakinaIcons.people,
          color: palette.mountain,
        ),
      ),
    );
  }
}

/// The fields of a form, 20 apart, as far from the sides as a row is.
class FormColumn extends StatelessWidget {
  const FormColumn({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final side = SakinaLayout.of(context).gutter;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, SakinaSpace.x8, side, SakinaSpace.x16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: children,
      ),
    );
  }
}

/// A group or a channel whose making was sent and got no answer. Before it is
/// sent again the server is asked whether it is there: sent twice it would be
/// two rooms.
class UnansweredRoom {
  String? _title;
  Set<String> _before = const {};

  /// The room made by the send that got no answer, if it was made.
  Future<ChatSummary?> alreadyMade(
    ChatRepository repository, {
    required String kind,
    required String title,
  }) async {
    if (_title != title) return null;
    final found = (await repository.api.listChats())
        .where(
          (chat) =>
              chat.kind == kind &&
              chat.title == title &&
              chat.role == 'owner' &&
              !_before.contains(chat.id),
        )
        .firstOrNull;
    if (found != null) await repository.adopt(found);
    return found;
  }

  /// Sends it with [send], and remembers one that got no answer.
  Future<T> send<T>(
    ChatRepository repository,
    String title,
    Future<T> Function() send,
  ) async {
    final before = _title == title
        ? _before
        : {for (final chat in repository.chats) chat.id};
    try {
      return await send();
    } on ApiException catch (err) {
      if (err.code == 'network' || err.code == 'timeout') {
        _title = title;
        _before = before;
      }
      rethrow;
    }
  }
}
