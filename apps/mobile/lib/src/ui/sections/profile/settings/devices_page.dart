// Where this person is signed in, and how to stop it.
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../account_book.dart';
import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../socket_client.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../../when.dart';
import '../../../button.dart';
import '../../../empty_state.dart';
import '../../../motion_primitives.dart';
import '../../../moving.dart';
import '../../../notice.dart';
import '../../../page.dart';
import '../../../row.dart';
import '../../../sheet.dart';
import '../../section.dart';
import 'parts.dart';

/// What a phone is, when it gave itself no name.
String kindWords(L10n l10n, String platform) => switch (platform) {
      'android' => 'Android',
      'ios' => 'iPhone',
      _ => l10n.t('you.device.web'),
    };

/// A phone by its name, or by its kind when it has none.
String deviceName(L10n l10n, DeviceEntry device) =>
    device.name.isEmpty ? kindWords(l10n, device.platform) : device.name;

/// When a phone was last used, as far as the server says.
DateTime _used(DeviceEntry device) =>
    device.lastSeenAt ?? device.signedInAt ?? device.createdAt;

/// Its kind and when it was last used.
String _about(L10n l10n, DeviceEntry device) =>
    '${kindWords(l10n, device.platform)}, ${listTime(l10n, _used(device))}';

/// Where one is signed in.
class DevicesPage extends StatefulWidget {
  const DevicesPage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  SectionScope get scope => widget.scope;
  ChatRepository get repository => scope.repository;
  AccountBook get account => repository.account;

  Object? _failed;
  bool _connected = false;
  StreamSubscription<Object?>? _notices;

  @override
  void initState() {
    super.initState();
    _connected = repository.connection == SocketStatus.connected;
    repository.addListener(_onLine);
    _notices = repository.notices.listen((frame) {
      if (frame['t'] == 'new_sign_in') unawaited(_load());
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    repository.removeListener(_onLine);
    unawaited(_notices?.cancel());
    super.dispose();
  }

  /// The list is asked for again when the line comes back.
  void _onLine() {
    final connected = repository.connection == SocketStatus.connected;
    if (connected && !_connected) unawaited(_load());
    _connected = connected;
  }

  Future<void> _load() async {
    if (_failed != null) setState(() => _failed = null);
    try {
      await account.loadDevices();
    } on ApiException catch (err) {
      takeWhenStill(() => _failed = err);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: account,
        builder: (context, _) {
          final l10n = L10n.of(context);
          final title = SakinaTitle(l10n.t('you.devices'));
          final banner = ConnectionBanner(repository: repository);
          final devices = account.devices;
          if (devices == null) {
            final failed = _failed;
            return SakinaPage.fixed(
              title: title,
              banner: banner,
              body: failed == null
                  ? const Center(child: PouringMark())
                  : EmptyState(
                      title: l10n.t('you.devices'),
                      body: l10n.problem(failed),
                      action: SakinaButton(
                        wide: false,
                        label: l10n.t('kit.retry'),
                        onPressed: _load,
                      ),
                    ),
            );
          }
          return SakinaPage(
            title: title,
            banner: banner,
            slivers: [SliverList.list(children: _page(l10n, devices))],
          );
        },
      );

  List<Widget> _page(L10n l10n, List<DeviceEntry> devices) {
    final mine = devices.where((device) => device.isPhone(scope.deviceId)).firstOrNull;
    final others = [
      for (final device in devices)
        if (!device.isPhone(scope.deviceId)) device,
    ]..sort((a, b) => _used(b).compareTo(_used(a)));
    return [
      if (mine != null)
        SakinaRow(
          title: deviceName(l10n, mine),
          sub: [
            l10n.t('you.devices.this'),
            if (mine.name.isNotEmpty) kindWords(l10n, mine.platform),
          ].join(', '),
          strong: true,
        ),
      if (others.isEmpty)
        Note(l10n.t('you.devices.only'), quiet: false)
      else ...[
        for (final device in others)
          SakinaRow(
            key: ValueKey(device.id),
            title: deviceName(l10n, device),
            sub: device.name.isEmpty
                ? listTime(l10n, _used(device))
                : _about(l10n, device),
            strong: true,
            onTap: () => _signOut([device], all: false),
          ),
        SakinaGroup(
          foot: l10n.t('you.devices.others_foot'),
          children: [
            SakinaRow(
              title: l10n.t('you.devices.others'),
              danger: true,
              onTap: () => _signOut(others, all: true),
            ),
          ],
        ),
      ],
      const PageEnd(),
    ];
  }

  /// The sheet that says what will happen, and does it.
  Future<void> _signOut(List<DeviceEntry> list, {required bool all}) async {
    final l10n = L10n.of(context);
    final job = _Ending(
      account: account,
      device: all ? null : list.single,
    );
    final said = all
        ? list.map((device) => deviceName(l10n, device)).join(', ')
        : list.single.name.isEmpty
            ? listTime(l10n, _used(list.single))
            : _about(l10n, list.single);
    final page = Navigator.of(context, rootNavigator: true);
    final closed = showSakinaSheet<void>(
      context,
      title: all ? l10n.t('you.device.all') : deviceName(l10n, list.single),
      builder: (context) => ListenableBuilder(
        listenable: Listenable.merge([repository, job]),
        builder: (context, _) {
          final offline = repository.line != LineState.fine;
          final problem = job.problem;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Note(said, quiet: false),
              Note(l10n.t(offline
                  ? (all ? 'you.device.offline_all' : 'you.device.offline')
                  : 'you.device.lost')),
              // The server's answer, when it was no.
              if (problem != null)
                Semantics(
                  liveRegion: true,
                  child: Note(l10n.problem(problem), color: SakinaPalette.of(context).lossInk),
                ),
            ],
          );
        },
      ),
      actions: [
        ListenableBuilder(
          listenable: Listenable.merge([repository, job]),
          builder: (context, _) => SakinaButton(
            kind: SakinaButtonKind.danger,
            busy: job.busy,
            label: l10n.t(all ? 'you.device.end_all' : 'you.device.end'),
            onPressed: repository.line != LineState.fine
                ? null
                : () async {
                    final sheet = RouteHere.of(context);
                    final navigator = Navigator.of(context);
                    if (!await job.run()) {
                      // Said on the page when the sheet is gone meanwhile.
                      if (job.problem case final Object problem
                          when !(sheet?.isActive ?? false) && page.mounted) {
                        showSakinaSnack(page.context, l10n.problem(problem));
                      }
                      return;
                    }
                    if (sheet != null && sheet.isCurrent) navigator.pop();
                    if (!all && page.mounted) {
                      showSakinaSnack(
                        page.context,
                        l10n.t('you.device.done', {'name': deviceName(l10n, list.single)}),
                      );
                    }
                  },
          ),
        ),
      ],
    );
    await closed;
  }
}

/// One signing out, of [device] or, when there is none, of all the others.
class _Ending extends ChangeNotifier {
  _Ending({required this.account, required this.device});

  final AccountBook account;
  final DeviceEntry? device;

  bool busy = false;

  /// Why the server would not, the last time.
  Object? problem;

  Future<bool> run() async {
    if (busy) return false;
    busy = true;
    problem = null;
    notifyListeners();
    try {
      final device = this.device;
      if (device == null) {
        await account.signOutOthers();
      } else {
        await account.signOutDevice(device.id);
      }
      return true;
    } on ApiException catch (err) {
      // With 'code_required' the server wants a code first for a day after a
      // sign-in. No page of this app asks for one yet: it is said when it can be
      // done, and nothing is changed.
      problem = err;
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
