import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n.dart';
import '../../../layout.dart';
import '../../../models.dart';
import '../../../motion.dart';
import '../../../theme.dart';
import '../../dialog.dart';
import '../../person.dart';
import 'language_sheet.dart';
import 'theme_sheet.dart';

/// Who you are, and the handful of settings that are genuinely yours.
///
/// The language picker and sign-out used to be two icons in the chat list's app
/// bar, which is where settings go in an app that has nowhere else to put them.
/// They live here now.
///
/// ## Where the work goes
///
/// Everything below is additive — a row, or a section of rows. The calls are
/// there, the screens are not:
///
///  - **Name, photo and @name** — `changeMe`, `uploadPhoto` and `setMyPhoto` in
///    `api_account.dart`.
///  - **The phones signed in, invitations and one's own link** — the same file.
///  - **Blocked people and reports** — `api_people.dart`.
///  - **Notification settings**, once there is more than one thing to notify.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.selfId,
    required this.selfName,
    this.selfEmail,
    required this.language,
    required this.onLanguageChanged,
    required this.themeId,
    required this.onThemeChanged,
    required this.onSignOut,
    this.unsentCount,
    this.chatsWithUnsent,
    this.nameOf,
  });

  final String selfId;

  /// What the server called this account at sign-in. Null on an account that
  /// has never been given a name, which is most of them right now.
  final String? selfName;

  /// The address a code for this account goes to, when it is known here.
  final String? selfEmail;

  final String? language;
  final Future<void> Function(String? code) onLanguageChanged;

  /// The chosen theme's id, or null to follow the phone.
  final String? themeId;
  final Future<void> Function(String? id) onThemeChanged;
  final VoidCallback onSignOut;

  /// How many messages written here have not left the phone.
  final Future<int> Function()? unsentCount;

  /// The chats they were written in, and what the people in them are called.
  final Future<List<ChatSummary>> Function()? chatsWithUnsent;
  final NameOf? nameOf;

  /// Sign-out asks first, and says what is needed to come back. With messages
  /// still waiting it says how many, to whom, and what becomes of them.
  Future<void> _askToSignOut(BuildContext context) async {
    var unsent = 0;
    var chats = const <ChatSummary>[];
    try {
      unsent = await unsentCount?.call() ?? 0;
      if (unsent > 0) chats = await chatsWithUnsent?.call() ?? const [];
    } catch (err) {
      debugPrint('could not count the unsent messages (${err.runtimeType})');
    }
    if (!context.mounted) return;

    final l10n = L10n.of(context);
    final to = [
      for (final chat in chats)
        chatTitle(l10n, chat, selfId: selfId, nameOf: nameOf ?? (_) => null),
    ];
    final email = selfEmail;
    final out = await showSakinaDialog<bool>(
      context,
      builder: (dialogContext) => SakinaDialog(
        title: unsent > 0
            ? l10n.t('you.out.unsent_title', {'n': unsent})
            : l10n.t('you.out.title'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: SakinaSpace.x8,
          children: [
            Text(unsent > 0
                ? l10n.t('you.out.unsent_body', {'chat': to.join(', ')})
                : l10n.t('you.out.body_none')),
            if (email != null) Text(l10n.t('you.out.back', {'email': email})),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: SakinaDialog.loss(dialogContext),
            child: Text(
                l10n.t(unsent > 0 ? 'you.out.anyway' : 'you.out.do')),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.t('kit.cancel')),
          ),
        ],
      ),
    );
    if (out ?? false) onSignOut();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final text = Theme.of(context).textTheme;

    final name = personName(l10n, known: selfName ?? '');

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('kit.tab.profile'))),
      body: ListView(
        // The primary one, so that a tap on the status bar brings an iPhone to
        // the top. It ends with free room for whatever the bar below covers.
        primary: true,
        padding: EdgeInsets.only(
          top: layout.gap,
          bottom: layout.gap + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: layout.gutter,
              vertical: layout.gap,
            ),
            child: Row(
              children: [
                PersonCircle(name: name, size: 64),
                SizedBox(width: layout.gutter),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: text.titleLarge, maxLines: 2),
                      SizedBox(height: layout.gap * 0.3),
                      // The id is the only handle that exists today, so it is
                      // shown rather than hidden — someone has to be able to
                      // read it out to be added to a chat.
                      Text(
                        selfId,
                        style: text.bodySmall?.copyWith(color: palette.ink2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_outlined),
                  tooltip: l10n.t('profile_copy_id'),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: selfId));
                    SakinaHaptics.threshold(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.t('profile_id_copied'))),
                    );
                  },
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(l10n.t('you.language')),
            subtitle: Text(
              language == null
                  ? l10n.t('you.theme.phone')
                  : L10n.languageNames[language] ?? language!,
            ),
            onTap: () => showLanguageSheet(
              context,
              current: language,
              onChanged: onLanguageChanged,
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: Text(l10n.t('you.theme')),
            subtitle: Text(themeSubtitle(context, themeId)),
            onTap: () => showThemeSheet(
              context,
              current: themeId,
              onChanged: onThemeChanged,
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.logout, color: palette.lossInk),
            title: Text(
              l10n.t('you.sign_out'),
              style: TextStyle(color: palette.lossInk),
            ),
            onTap: () => _askToSignOut(context),
          ),
        ],
      ),
    );
  }
}
