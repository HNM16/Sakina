import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../chat_repository.dart';
import '../../../l10n.dart';
import '../../../layout.dart';
import '../../../socket_client.dart';
import '../../../theme.dart';

/// The band under a header that says there is no connection, on the list of
/// chats and in a chat.
///
/// Connection state belongs in the chrome, not in a blocking dialog: the app
/// stays fully usable offline, so a dropped socket is status, not an error.
class ConnectionBand extends StatelessWidget implements PreferredSizeWidget {
  const ConnectionBand._({required this.connecting, required this.height});

  /// Null while there is a connection, and when the app has to be updated, which
  /// [UpdateNotice] says.
  static ConnectionBand? of(BuildContext context, ChatRepository repository) =>
      switch (repository.connection) {
        SocketStatus.connected || SocketStatus.mustUpdate => null,
        final status => ConnectionBand._(
            connecting: status == SocketStatus.connecting,
            // As tall as its one line at the reader's text size.
            height: math.max(24.0, MediaQuery.textScalerOf(context).scale(12) * 1.5 + 8),
          ),
      };

  final bool connecting;
  final double height;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        height: height,
        alignment: Alignment.center,
        // A quiet band, not a coloured alarm. A dropped socket on a Tajik mobile
        // network is not a loss, it is Tuesday. The text keeps full contrast
        // because it is the part worth reading.
        color: SakinaPalette.of(context).raised,
        child: Text(
          L10n.of(context).t(connecting ? 'connecting' : 'offline'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
}

/// The app has to be updated before it can speak to the server again.
class UpdateNotice extends StatelessWidget {
  const UpdateNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final layout = SakinaLayout.of(context);
    final palette = SakinaPalette.of(context);
    final text = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      color: palette.raised,
      padding: EdgeInsets.symmetric(
        horizontal: layout.gutter,
        vertical: layout.gap,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.t('arrival.update.title'), style: text.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.t('arrival.update.body'), style: text.bodyMedium),
        ],
      ),
    );
  }
}
