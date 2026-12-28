import 'package:flutter/material.dart';

import '../../l10n.dart';
import '../../phone.dart';
import '../../text_size.dart';
import '../../theme.dart';
import '../button.dart';
import '../notice.dart';
import '../page.dart';

/// Shown over the whole app when the server no longer speaks this version's
/// language.
///
/// The mark, what is wrong, and one button to the app's page in the shop. A
/// build that does not know that page has no button.
class UpdateScreen extends StatefulWidget {
  const UpdateScreen({super.key, this.shopUrl});

  /// See `AppConfig.shopUrl`.
  final Uri? shopUrl;

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen> {
  static const double _mark = 84;

  /// The phone had nothing to open the address with.
  bool _notOpened = false;

  Future<void> _open(Uri address) async {
    setState(() => _notOpened = false);
    final opened = await Phone.openWeb(address);
    if (mounted && !opened) setState(() => _notOpened = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final side = SakinaPageSides.of(context);
    final address = widget.shopUrl;
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      child: SakinaPage.fixed(
        title: const SakinaTitle(''),
        // Nothing, where the arrow would offer a way that is not there.
        leading: const SizedBox.shrink(),
        ground: SakinaGround.plain,
        body: Builder(
          builder: (context) {
            final covered = MediaQuery.paddingOf(context);
            return LayoutBuilder(
              // In the middle, and scrolled where large letters need more.
              builder: (context, room) => SingleChildScrollView(
                padding: covered + EdgeInsets.symmetric(horizontal: side),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: double.infinity,
                    minHeight: (room.maxHeight - covered.vertical)
                        .clamp(0, double.infinity),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const ExcludeSemantics(child: SakinaMark(size: _mark)),
                      const SizedBox(height: SakinaSpace.x24),
                      Semantics(
                        header: true,
                        namesRoute: true,
                        child: Text(
                          l10n.t('arrival.update.title'),
                          textAlign: TextAlign.center,
                          textScaler: SakinaTextSize.capped(
                            context,
                            SakinaTextSize.largeTitleCap,
                          ),
                          style: SakinaType.title.copyWith(color: palette.ink),
                        ),
                      ),
                      const SizedBox(height: SakinaSpace.x8),
                      Text(
                        l10n.t('arrival.update.body'),
                        textAlign: TextAlign.center,
                        style: SakinaType.body.copyWith(color: palette.ink2),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        foot: address == null
            ? null
            : SakinaFoot(
                children: [
                  if (_notOpened)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        l10n.t('app.link_not_opened'),
                        textAlign: TextAlign.center,
                        style: SakinaType.sub.copyWith(color: palette.ink2),
                      ),
                    ),
                  SakinaButton(
                    label: l10n.t('arrival.update.do'),
                    kind: SakinaButtonKind.filled,
                    onPressed: () => _open(address),
                  ),
                ],
              ),
      ),
    );
  }
}
