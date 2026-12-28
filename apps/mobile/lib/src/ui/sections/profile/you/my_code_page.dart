import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../api_exception.dart';
import '../../../../chat_repository.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../links.dart';
import '../../../../still.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../icons.dart';
import '../../../page.dart';
import '../../../person.dart';
import '../../../qr.dart';
import '../../section.dart';
import '../scan/scan_camera.dart';

/// One's own code, to be held in front of another phone.
///
/// The screen is at full brightness while this page is in front.
class MyCodePage extends StatefulWidget {
  const MyCodePage({super.key, required this.scope});

  final SectionScope scope;

  @override
  State<MyCodePage> createState() => _MyCodePageState();
}

class _MyCodePageState extends State<MyCodePage> with WidgetsBindingObserver {
  static const double _largest = 288;
  static const double _smallest = 200;

  /// The person's link, for who has no @name.
  String? _token;
  Object? _problem;
  bool _asking = false;

  late final _scans = widget.scope.pages.scans;

  bool _front = true;
  bool _current = true;
  bool _bright = false;

  ChatRepository get _repository => widget.scope.repository;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repository.account.addListener(_changed);
    _repository.addListener(_changed);
    unawaited(_prepare());
    _scans.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _current = ModalRoute.of(context)?.isCurrent ?? true;
    _light();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _front = state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    _light();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _repository.account.removeListener(_changed);
    _repository.removeListener(_changed);
    _scans.removeListener(_changed);
    if (_bright) unawaited(ScanCamera.bright(false));
    super.dispose();
  }

  void _light() {
    final wanted = _front && _current;
    if (wanted == _bright) return;
    _bright = wanted;
    unawaited(ScanCamera.bright(wanted));
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    // What could not be fetched is asked for again once there is a line.
    final waiting = _problem != null || _repository.account.me == null;
    if (waiting && _repository.line == LineState.fine) unawaited(_prepare());
  }

  String? get _username {
    final name = _repository.account.me?.user.username;
    return name == null || name.isEmpty ? null : name;
  }

  void _again() {
    unawaited(_prepare());
    setState(() {});
  }

  Future<void> _prepare() async {
    if (_asking) return;
    final account = _repository.account;
    _asking = true;
    try {
      if (account.me == null) await account.loadMe();
      if (_username == null && _token == null) {
        final token = await account.linkToken();
        takeWhenStill(() => _token = token);
      }
      takeWhenStill(() => _problem = null);
    } on ApiException catch (err) {
      takeWhenStill(() => _problem = err);
    } finally {
      takeWhenStill(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final gutter = SakinaLayout.of(context).gutter;

    final me = _repository.account.me;
    final username = _username;
    final known = me?.user.displayName ?? widget.scope.selfName ?? '';
    final name = known.trim().isEmpty
        ? l10n.t('you.profile.unnamed')
        : personName(l10n, known: known);
    final code = username != null
        ? SakinaLinks.codeFor(username: username)
        : me != null && _token != null
            ? SakinaLinks.codeFor(token: _token)
            : null;
    final problem = code == null ? _problem : null;

    // Smaller where the phone is low, and never too small to be read.
    final side = math.max(
      _smallest,
      math.min(_largest, MediaQuery.sizeOf(context).height - 150),
    );

    return SakinaPage(
      title: SakinaTitle(l10n.t('you.qr')),
      actions: [
        if (_scans.value)
          SakinaIconButton(
            icon: SakinaIcons.scan,
            label: l10n.t('people.new.scan'),
            onPressed: () =>
                unawaited(widget.scope.pages.scan(context, widget.scope)),
          ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: gutter,
              vertical: SakinaSpace.x8,
            ),
            child: Column(
              children: [
                if (code != null)
                  SakinaQr(
                    text: code,
                    label: '${l10n.t('you.qr')}: $name',
                    size: side,
                  )
                else
                  ConstrainedBox(
                    constraints: BoxConstraints.loose(Size.square(side)),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ColoredBox(color: palette.raised),
                    ),
                  ),
                const SizedBox(height: SakinaSpace.x16),
                Semantics(
                  header: true,
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: SakinaType.title.copyWith(color: palette.ink),
                  ),
                ),
                if (username != null)
                  Text(
                    '@$username',
                    textAlign: TextAlign.center,
                    style: SakinaType.sub.copyWith(color: palette.ink2),
                  ),
                const SizedBox(height: SakinaSpace.x16),
                Semantics(
                  liveRegion: problem != null,
                  child: Text(
                    problem != null
                        ? l10n.problem(problem)
                        : l10n.t('you.qr.how'),
                    textAlign: TextAlign.center,
                    style: SakinaType.body.copyWith(color: palette.ink),
                  ),
                ),
                if (problem != null) ...[
                  const SizedBox(height: SakinaSpace.x16),
                  SakinaButton(
                    label: l10n.t('kit.retry'),
                    wide: false,
                    busy: _asking,
                    onPressed: _again,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
