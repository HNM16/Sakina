// Bottom sheets and dialogs owned by the Chats section.
//
// Split out of the old shared `ui/sheets.dart` when the app grew sections: the
// language picker in that file belonged to Profile, and one file that two
// sections both had to edit is exactly the coupling the section boundary
// exists to prevent.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../api_client.dart';
import '../../../l10n.dart';
import '../../../l10n_problems.dart';
import '../../../layout.dart';
import '../../../models.dart';
import '../../dialog.dart';
import '../../page_route.dart';
import '../../sheet.dart';
import 'create_chat_screen.dart';

/// What "new chat" offers.
///
/// A list, not a row of cards. The test in the design-tells catalogue is
/// whether a fifth option would get a fifth slot — it would, because contact
/// discovery, saved messages and nearby people are all on the roadmap, and a
/// three-across grid would then have to be redesigned to hold four things.
/// Content decided the shape.
Future<ChatSummary?> showNewChatSheet(
  BuildContext context, {
  required ApiClient api,
  required String selfId,
  required List<ChatSummary> Function() known,
  required Future<ChatSummary?> Function() onDirectChat,
}) {
  return showSakinaSheet<ChatSummary>(
    context,
    builder: (sheetContext) {
      final l10n = L10n.of(sheetContext);
      final layout = SakinaLayout.of(sheetContext);

      Future<void> push(Widget screen) async {
        final result = await Navigator.of(sheetContext).push<ChatSummary>(
          SakinaPageRoute<ChatSummary>(builder: (_) => screen),
        );
        if (sheetContext.mounted) Navigator.of(sheetContext).pop(result);
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            // Icons here carry the distinction between the options, which is
            // the whole information content of this sheet. They are not
            // decoration.
            leading: const Icon(Icons.person_outline),
            title: Text(l10n.t('conversations.new_chat')),
            minTileHeight: SakinaLayout.tapTarget,
            onTap: () async {
              final chat = await onDirectChat();
              if (sheetContext.mounted) Navigator.of(sheetContext).pop(chat);
            },
          ),
          ListTile(
            leading: const Icon(Icons.group_outlined),
            title: Text(l10n.t('people.new.group')),
            minTileHeight: SakinaLayout.tapTarget,
            onTap: () => push(
              CreateChatScreen(api: api, kind: 'group', selfId: selfId, known: known),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.campaign_outlined),
            title: Text(l10n.t('people.new.channel')),
            minTileHeight: SakinaLayout.tapTarget,
            onTap: () => push(
              CreateChatScreen(api: api, kind: 'channel', selfId: selfId, known: known),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.alternate_email),
            title: Text(l10n.t('join_channel')),
            minTileHeight: SakinaLayout.tapTarget,
            onTap: () async {
              final chat = await showJoinChannelDialog(sheetContext, api: api);
              if (sheetContext.mounted) Navigator.of(sheetContext).pop(chat);
            },
          ),
          SizedBox(height: layout.gap),
        ],
      );
    },
  );
}

/// Subscribing to a public channel by its handle.
Future<ChatSummary?> showJoinChannelDialog(
  BuildContext context, {
  required ApiClient api,
}) {
  return showSakinaDialog<ChatSummary>(
    context,
    builder: (dialogContext) => _JoinChannelDialog(api: api),
  );
}

class _JoinChannelDialog extends StatefulWidget {
  const _JoinChannelDialog({required this.api});
  final ApiClient api;

  @override
  State<_JoinChannelDialog> createState() => _JoinChannelDialogState();
}

class _JoinChannelDialogState extends State<_JoinChannelDialog> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final chat = await widget.api.joinChannel(_controller.text.trim());
      if (!mounted) return;
      Navigator.of(context).pop(chat);
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = L10n.of(context).problem(err));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return SakinaDialog(
      title: l10n.t('join_channel'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        autocorrect: false,
        keyboardType: TextInputType.url,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9_@]')),
          LengthLimitingTextInputFormatter(33),
        ],
        onSubmitted: (_) => _join(),
        decoration: InputDecoration(
          prefixText: '@',
          hintText: 'dushanbe_news',
          error: SakinaReason.of(_error),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: _busy ? null : _join,
          child: Text(l10n.t(_busy ? 'kit.loading' : 'join_channel')),
        ),
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.t('kit.cancel')),
        ),
      ],
    );
  }
}

Future<AttachChoice?> showAttachSheet(BuildContext context) {
  return showSakinaSheet<AttachChoice>(
    context,
    builder: (sheetContext) {
      final l10n = L10n.of(sheetContext);
      final layout = SakinaLayout.of(sheetContext);

      Widget option(IconData icon, String label, AttachChoice choice) =>
          ListTile(
            leading: Icon(icon),
            title: Text(label),
            minTileHeight: SakinaLayout.tapTarget,
            onTap: () => Navigator.of(sheetContext).pop(choice),
          );

      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          option(Icons.photo_camera_outlined, l10n.t('from_camera'),
              AttachChoice.camera),
          option(Icons.photo_outlined, l10n.t('from_gallery'),
              AttachChoice.photo),
          option(Icons.videocam_outlined, l10n.t('kit.video'), AttachChoice.video),
          option(Icons.attach_file, l10n.t('kit.file'), AttachChoice.file),
          SizedBox(height: layout.gap),
        ],
      );
    },
  );
}

enum AttachChoice { camera, photo, video, file }

/// The question before a large file is sent.
///
/// Shown only above [MediaService.confirmAboveBytes]. Data costs real money in
/// this market, and a silent 30MB upload is a bill somebody did not agree to —
/// but asking about every 200KB photo would train the dialog away within a
/// week, which is the failure mode confirmation dialogs always have.
Future<bool> confirmLargeUpload(
  BuildContext context, {
  required int bytes,
}) async {
  final l10n = L10n.of(context);

  final proceed = await showSakinaDialog<bool>(
    context,
    builder: (dialogContext) => SakinaDialog(
      content: Text(l10n.t('app.big_file', {'size': l10n.size(bytes)})),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.t('kit.send')),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.t('kit.cancel')),
        ),
      ],
    ),
  );
  return proceed ?? false;
}
