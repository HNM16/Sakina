import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

import '../../../../account_book.dart';
import '../../../../alerts.dart';
import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../layout.dart';
import '../../../../models.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../face.dart';
import '../../../icons.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../page_route.dart';
import '../../../row.dart';
import '../../section.dart';
import '../settings/about_page.dart';
import '../settings/alerts_page.dart';
import '../settings/data_page.dart';
import '../settings/devices_page.dart';
import '../settings/privacy_page.dart';
import '../settings/storage_page.dart';
import 'appearance_page.dart';
import 'edit_me_page.dart';
import 'language_page.dart';
import 'sign_out_dialog.dart';
import 'username_page.dart';

/// Who one is, and every setting one tap away.
///
/// Everything it says is what the phone holds. A value that is not known yet is
/// not there; nothing is guessed. A person is never shown by an id.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  static const double _face = 96;
  static const int _megabyte = 1024 * 1024;

  /// What the downloads weigh, once it has been added up.
  int? _onPhone;

  /// Whether the section is the one on the screen and no page lies over it. It
  /// is listened to: that alone is nothing to build the page anew for.
  ValueListenable<TickerModeData>? _awake;
  bool _woken = false;
  bool _shown = false;
  LineState? _line;

  SectionScope get _scope => widget.scope;
  ChatRepository get _repository => _scope.repository;

  @override
  void didUpdateWidget(ProfilePage old) {
    super.didUpdateWidget(old);
    if (old.scope == _scope || !_woken) return;
    _unlisten(old.scope);
    _listen(_scope);
  }

  void _listen(SectionScope scope) {
    _line = scope.repository.line;
    scope.repository.addListener(_lineChanged);
    for (final source in [
      scope.repository.account,
      scope.alerts,
      scope.use,
      scope.settings,
    ]) {
      source.addListener(_changed);
    }
  }

  void _unlisten(SectionScope scope) {
    scope.repository.removeListener(_lineChanged);
    for (final source in [
      scope.repository.account,
      scope.alerts,
      scope.use,
      scope.settings,
    ]) {
      source.removeListener(_changed);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final awake = TickerMode.getValuesNotifier(context);
    if (awake == _awake) return;
    _awake?.removeListener(_wakes);
    _awake = awake..addListener(_wakes);
    _look();
  }

  /// In the frame that the strip sets out in, which has not moved it yet.
  void _wakes() {
    final first = !_woken;
    _look();
    if (first && _woken) setState(() {});
  }

  void _look() {
    final awake = _awake!.value.enabled;
    // Nothing is listened to until the section has been awake once. It may be
    // put together while the app is already on its way to the sign-in pages,
    // with a repository that has been closed.
    if (awake && !_woken) {
      _woken = true;
      _listen(_scope);
    }
    if (awake && !_shown) _read();
    _shown = awake;
  }

  @override
  void dispose() {
    _awake?.removeListener(_wakes);
    if (_woken) _unlisten(_scope);
    super.dispose();
  }

  /// Under another page there is time until that one has gone nowhere.
  void _changed() => Stillness.when(
        () {
          if (mounted) setState(() {});
        },
        once: this,
        deep: !_shown,
      );

  void _lineChanged() {
    final line = _repository.line;
    if (line == _line) return;
    _line = line;
    if (line == LineState.fine && _shown) _read();
  }

  void _read() {
    unawaited(_weigh());
    // The phones are counted and the name is read again; the page shows what
    // was kept until then, and keeps it where there is no answer.
    unawaited(_repository.account.loadMe().then((_) {}, onError: (Object _) {}));
  }

  Future<void> _weigh() async {
    final int total;
    try {
      final sums = await _scope.media.onPhone();
      total = sums.values.fold(0, (sum, bytes) => sum + bytes);
    } catch (_) {
      // Not known, so the row says no size.
      return;
    }
    if (total != _onPhone) takeWhenStill(() => _onPhone = total);
  }

  void _open(Widget Function(SectionScope scope) page) {
    final scope = _scope;
    unawaited(Navigator.of(context).push<void>(
      SakinaPageRoute<void>(builder: (_) => page(scope)),
    ));
  }

  /// The mobile data of this month, against the limit where there is one.
  String _used(L10n l10n) {
    final used = _scope.use.total;
    final limit = _scope.settings.monthLimit;
    if (limit == null) return sizeWords(l10n, used);
    // Two units, so both are named.
    if (limit >= 1024 * _megabyte) {
      return '${sizeWords(l10n, used)} '
          '${l10n.t('you.of', {'limit': sizeWords(l10n, limit)})}';
    }
    return l10n.t('you.used_of', {
      'used': (used / _megabyte).round(),
      'limit': (limit / _megabyte).round(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final account = _repository.account;
    final onPhone = _onPhone;
    final devices = account.devices;
    final alerts = _scope.alerts.state;

    SakinaRow row(
      IconData icon,
      String key,
      VoidCallback onTap, {
      String? value,
      bool danger = false,
    }) =>
        SakinaRow(
          icon: icon,
          title: l10n.t(key),
          value: value,
          danger: danger,
          goesOn: true,
          onTap: onTap,
        );

    return SakinaPage(
      // The face and the name are what this page begins with. That it is the
      // profile is said by the tab, and here to whoever cannot see it.
      title: SakinaTitle('', label: l10n.t('kit.tab.profile')),
      banner: _woken ? ConnectionBanner(repository: _repository) : null,
      actions: [
        SakinaIconButton(
          icon: SakinaIcons.qr,
          label: l10n.t('you.profile.qr'),
          onPressed: () => unawaited(_scope.pages.myCode(context, _scope)),
        ),
        SakinaIconButton(
          icon: SakinaIcons.edit,
          label: l10n.t('you.profile.edit'),
          onPressed: () => _open((scope) => EditMePage(scope: scope)),
        ),
      ],
      slivers: [
        SliverToBoxAdapter(child: _identity(context, account)),
        SliverList.list(
          children: [
            row(
              SakinaIcons.data,
              'you.data',
              () => _open((scope) => DataPage(scope: scope)),
              value: _used(l10n),
            ),
            row(
              SakinaIcons.storage,
              'you.storage',
              () => _open((scope) => StoragePage(scope: scope)),
              value: onPhone == null ? null : sizeWords(l10n, onPhone),
            ),
            SakinaGroup(
              children: [
                if (alerts != AlertsState.unavailable)
                  row(
                    SakinaIcons.alerts,
                    'you.notifications',
                    () => _open((scope) => AlertsPage(scope: scope)),
                    value: l10n.t(
                        alerts == AlertsState.on ? 'you.on' : 'you.off'),
                  ),
                row(
                  SakinaIcons.shield,
                  'you.privacy',
                  () => _open((scope) => PrivacyPage(scope: scope)),
                ),
                row(
                  SakinaIcons.devices,
                  'you.devices',
                  () => _open((scope) => DevicesPage(scope: scope)),
                  value: devices == null ? null : '${devices.length}',
                ),
              ],
            ),
            SakinaGroup(
              children: [
                row(
                  SakinaIcons.look,
                  'you.appearance',
                  () => _open((scope) => AppearancePage(scope: scope)),
                ),
                row(
                  SakinaIcons.language,
                  'you.language',
                  () => _open((scope) => LanguagePage(scope: scope)),
                  value: L10n.languageNames[l10n.language],
                ),
                row(
                  SakinaIcons.info,
                  'you.about',
                  () => _open((scope) => AboutPage(scope: scope)),
                ),
              ],
            ),
            SakinaGroup(
              children: [
                row(
                  SakinaIcons.leave,
                  'you.sign_out',
                  () => unawaited(askToSignOut(context, _scope)),
                  danger: true,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// The face, the name and the @name. A press opens them to be changed.
  Widget _identity(BuildContext context, AccountBook account) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final gutter = SakinaLayout.of(context).gutter;
    final me = account.me;
    final PublicUser? user = me?.user;
    final name = (user?.displayName ?? _scope.selfName ?? '').trim();
    final username = user?.username ?? '';
    final about = me?.about?.trim() ?? '';
    final unnamed = name.isEmpty;
    // Only where it is known that there is none.
    final nameless = user != null && username.isEmpty;

    final quiet = SakinaType.sub.copyWith(color: palette.ink2);

    void edit() => _open((scope) => EditMePage(scope: scope));

    final block = SakinaPress(
      onTap: edit,
      tone: isApple(context) ? palette.raised : palette.pressed,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          gutter,
          SakinaSpace.x8,
          gutter,
          SakinaSpace.x16,
        ),
        child: Row(
          spacing: SakinaSpace.x16,
          children: [
            // The sign of nobody is for who is gone; somebody who has not
            // said a name is a person.
            if (unnamed && user?.avatarKey == null)
              ExcludeSemantics(
                child: Container(
                  width: _face,
                  height: _face,
                  decoration: BoxDecoration(
                    color: palette.raised,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    SakinaIcons.person,
                    size: _face / 2,
                    color: palette.mountain,
                  ),
                ),
              )
            else
              SakinaFace(
                photos: _scope.photos,
                id: _repository.selfId,
                name: name,
                photoKey: user?.avatarKey,
                size: _face,
              ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    unnamed ? l10n.t('you.profile.unnamed') : name,
                    style: SakinaType.title.copyWith(color: palette.ink),
                  ),
                  if (unnamed)
                    Text(l10n.t('you.profile.unnamed_sub'), style: quiet),
                  if (username.isNotEmpty) Text('@$username', style: quiet),
                  // Its own press, which opens the @name and nothing else.
                  if (nameless)
                    SakinaApart(
                      child: SakinaPress(
                        onTap: () =>
                            _open((scope) => UsernamePage(scope: scope)),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: SakinaLayout.tapTarget,
                          ),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: 1,
                            heightFactor: 1,
                            child: Text(
                              l10n.t('you.profile.no_handle'),
                              style: SakinaType.sub.copyWith(
                                color: palette.ink,
                                decoration: TextDecoration.underline,
                                decorationColor: palette.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (about.isNotEmpty) Text(about, style: quiet),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (!unnamed) return block;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        block,
        Padding(
          padding: EdgeInsets.fromLTRB(gutter, 0, gutter, SakinaSpace.x8),
          child: SakinaButton(
            label: l10n.t('you.profile.add_name'),
            kind: SakinaButtonKind.filled,
            onPressed: edit,
          ),
        ),
      ],
    );
  }
}
