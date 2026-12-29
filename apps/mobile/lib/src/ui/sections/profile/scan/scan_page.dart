import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../../../account_models.dart';
import '../../../../api_exception.dart';
import '../../../../l10n.dart';
import '../../../../l10n_problems.dart';
import '../../../../layout.dart';
import '../../../../links.dart';
import '../../../../phone.dart';
import '../../../../theme.dart';
import '../../../button.dart';
import '../../../empty_state.dart';
import '../../../glass.dart';
import '../../../icons.dart';
import '../../../notice.dart' show SakinaPageSides;
import '../../../page.dart';
import '../../section.dart';
import 'scan_camera.dart';

/// Reads the code on another person's phone and opens their page.
///
/// The camera runs only while this page is the one in front and the app is on
/// the screen. Black in every theme.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key, required this.scope});

  final SectionScope scope;

  /// Whether this phone can read a code at all. A control that opens this page
  /// is not offered where it cannot.
  static ValueListenable<bool> get scans {
    unawaited(ScanCamera.access().then((access) {
      _scans.value = access != CameraAccess.none;
    }));
    return _scans;
  }

  static final _scans = ValueNotifier(false);

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  /// A code that was just asked about is not asked about again for this long.
  static const _again = Duration(seconds: 3);

  /// Null until the phone has said what it allows.
  CameraAccess? _access;

  /// The person is being asked: the answer is not yet there.
  bool _asking = false;

  CameraPicture? _picture;
  bool _running = false;
  Future<void> _settled = Future<void>.value();

  bool _front = true;
  bool _current = true;
  bool _closed = false;

  /// On the way to the page of what was read.
  bool _leaving = false;

  /// A code is being asked about.
  bool _looking = false;

  /// What stands under the window. Null: what to do.
  String? _said;

  String? _recent;
  Timer? _forget;

  Orientation? _orientation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _front = _isFront(WidgetsBinding.instance.lifecycleState);
    ScanCamera.listen(_read);
    unawaited(_allow());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A sheet, a dialog or another page over this one.
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current != _current) {
      _current = current;
      _reconcile();
    }
    final orientation = MediaQuery.orientationOf(context);
    if (_orientation != null && orientation != _orientation) {
      unawaited(_turn());
    }
    _orientation = orientation;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _front = _isFront(state);
    // Back from the settings of the phone, where it may have been allowed.
    if (state == AppLifecycleState.resumed &&
        _access == CameraAccess.notGranted &&
        !_asking) {
      unawaited(_look());
    }
    _reconcile();
  }

  static bool _isFront(AppLifecycleState? state) =>
      state == null ||
      state == AppLifecycleState.resumed ||
      // A question of the phone's own lies over the app.
      state == AppLifecycleState.inactive;

  @override
  void dispose() {
    _closed = true;
    _forget?.cancel();
    ScanCamera.unlisten(_read);
    WidgetsBinding.instance.removeObserver(this);
    _reconcile();
    super.dispose();
  }

  Future<void> _look() async {
    final access = await ScanCamera.access();
    if (!mounted) return;
    setState(() => _access = access);
    _reconcile();
  }

  Future<void> _allow() async {
    await _look();
    if (!mounted || _access != CameraAccess.notGranted) return;
    _asking = true;
    final allowed = await ScanCamera.ask();
    _asking = false;
    if (!mounted) return;
    if (allowed) {
      setState(() => _access = CameraAccess.granted);
      _reconcile();
    }
  }

  bool get _wanted =>
      !_closed &&
      !_leaving &&
      _front &&
      _current &&
      _access == CameraAccess.granted;

  /// Starts and stops one after another, so that neither overtakes the other.
  void _reconcile() {
    _settled = _settled.then((_) async {
      final wanted = _wanted;
      if (wanted == _running) return;
      if (wanted) {
        final picture = await ScanCamera.start();
        _running = picture != null;
        if (!mounted) return;
        setState(() {
          _picture = picture;
          if (picture == null) {
            _said = L10n.of(context).t('app.problem_unknown');
          }
        });
      } else {
        _running = false;
        if (mounted) setState(() => _picture = null);
        await ScanCamera.stop();
      }
    });
  }

  Future<void> _turn() async {
    final turns = await ScanCamera.turns();
    final picture = _picture;
    if (!mounted || turns == null || picture == null) return;
    setState(() => _picture = picture.turned(turns));
  }

  void _say(String text) {
    if (!mounted || text == _said) return;
    setState(() => _said = text);
    unawaited(SemanticsService.sendAnnouncement(
      View.of(context),
      text,
      Directionality.of(context),
    ));
  }

  void _read(String text) {
    if (!_wanted || _looking || text == _recent) return;
    _recent = text;
    _forget?.cancel();
    _forget = Timer(_again, () => _recent = null);
    unawaited(_follow(text));
  }

  Future<void> _follow(String text) async {
    final l10n = L10n.of(context);
    final scope = widget.scope;
    final link = SakinaLinks.read(text);
    if (link == null) return _say(l10n.t('app.scan_other'));
    final username = link.username;
    final mine = scope.repository.account.me?.user.username;
    if (username != null && username == mine) {
      return _say(l10n.t('app.scan_own'));
    }

    _looking = true;
    _say(username == null
        ? l10n.t('kit.loading')
        : l10n.t('people.new.looking', {'handle': username}));
    LinkTarget? target;
    try {
      target = username == null
          ? await scope.repository.people.openLink(link.token!)
          : await scope.repository.people.find(username);
    } on ApiException catch (err) {
      return _say(l10n.problem(err));
    } finally {
      _looking = false;
    }
    // The page was closed or covered while the server was asked.
    if (!mounted || !_wanted) return;
    switch (target) {
      case null:
        _say(l10n.t('app.scan_nobody'));
      case PersonTarget(:final person)
          when person.id == scope.repository.selfId:
        _say(l10n.t('app.scan_own'));
      case PersonTarget(:final person):
        _open(() => scope.pages.person(context, scope, person.id));
      case ChannelTarget(:final channel):
        _open(() => scope.pages.channel(context, scope, channel));
    }
  }

  /// Opens a page in the place of this one: the camera stops, the page comes,
  /// and Back from it goes to where the scanner was opened.
  void _open(Future<void> Function() open) {
    final navigator = Navigator.of(context);
    final mine = ModalRoute.of(context)!;
    final cover = mine.secondaryAnimation!;
    void covered(AnimationStatus status) {
      if (status == AnimationStatus.dismissed) {
        cover.removeStatusListener(covered);
        _leaving = false;
        _reconcile();
      } else if (status == AnimationStatus.completed) {
        cover.removeStatusListener(covered);
        if (mine.isActive) navigator.removeRoute(mine);
      }
    }

    _leaving = true;
    _reconcile();
    cover.addStatusListener(covered);
    unawaited(open());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final scope = widget.scope;
    final access = _access;
    if (access != null && access != CameraAccess.granted && !_asking) {
      return SakinaPage.fixed(
        title: SakinaTitle(l10n.t('people.new.scan')),
        body: EmptyState(
          title: l10n.t('people.scan.denied_title'),
          body: l10n.t('people.scan.denied_body'),
          action: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            spacing: SakinaSpace.x8,
            children: [
              if (access == CameraAccess.notGranted)
                SakinaButton(
                  label: l10n.t('people.scan.settings'),
                  kind: SakinaButtonKind.filled,
                  onPressed: () => unawaited(Phone.openSettings()),
                ),
              SakinaButton(
                label: l10n.t('people.scan.by_name'),
                onPressed: () => unawaited(scope.pages.newChat(context, scope)),
              ),
            ],
          ),
        ),
      );
    }

    return Theme(
      data: SakinaTheme.night(platform: Theme.of(context).platform),
      child: SakinaOnPicture(child: Builder(builder: _camera)),
    );
  }

  Widget _camera(BuildContext context) {
    final l10n = L10n.of(context);
    final palette = SakinaPalette.of(context);
    final apple = isApple(context);
    final size = MediaQuery.sizeOf(context);
    final turned =
        size.width > size.height && size.height <= SakinaLayout.shortHeight;
    final gutter = SakinaLayout.of(context).gutter;
    final side = math.min(turned ? 150.0 : 264.0, size.width - gutter * 2);

    final close = SakinaIconButton(
      icon: SakinaIcons.close,
      label: l10n.t('kit.close'),
      onPressed: () => unawaited(Navigator.of(context).maybePop()),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: Theme.of(context).appBarTheme.systemOverlayStyle ??
          SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: palette.viewer,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              SizedBox(
                height: SakinaLayout.barHeightFor(size, apple: apple),
                child: Padding(
                  // Drawn where an arrow back stands: an iPhone draws it 2
                  // inside what a finger finds.
                  padding: EdgeInsets.only(left: apple ? gutter - 2 : SakinaSpace.x4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: apple
                        ? SakinaPlateScope(
                            plate: SakinaPlate.alone, child: close)
                        : close,
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, room) {
                    // A low phone in large letters: the window gives way, so
                    // that the words under it are seen whole.
                    final line = MediaQuery.textScalerOf(context)
                        .scale(SakinaType.body.fontSize!) *
                        SakinaType.body.height!;
                    final words = line * 5;
                    final gap = turned ? SakinaSpace.x12 : SakinaSpace.x24;
                    final fits = math.max(
                      math.min(150.0, side),
                      math.min(side, room.maxHeight - words - gap - 16),
                    );
                    // The window stands where it would over two lines, and stays
                    // there whatever is said under it.
                    final free = room.maxHeight - fits - gap;
                    final over = math.max(
                      SakinaSpace.x8,
                      math.min((free - line * 2) / 2, free - words - SakinaSpace.x8),
                    );
                    return Align(
                      alignment: Alignment.topCenter,
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                            gutter, over, gutter, SakinaSpace.x8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: gap,
                          children: [
                            _Window(
                              side: fits,
                              corner: turned ? 20 : 32,
                              color: palette.onViewer,
                              picture: _picture,
                            ),
                            Semantics(
                              liveRegion: true,
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 280),
                                child: Text(
                                  _said ?? l10n.t('app.scan_person'),
                                  textAlign: TextAlign.center,
                                  style: SakinaType.body
                                      .copyWith(color: palette.onViewer),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Nothing runs on under it, so it stands over the line of the
              // phone and not beside it.
              SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    SakinaPageSides.of(context),
                    SakinaSpace.x8,
                    SakinaPageSides.of(context),
                    SakinaSpace.x16,
                  ),
                  child: SakinaButton(
                    label: l10n.t('people.scan.mine'),
                    onPressed: () => unawaited(
                        widget.scope.pages.myCode(context, widget.scope)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The square the code is held in, with its four corners.
class _Window extends StatelessWidget {
  const _Window({
    required this.side,
    required this.corner,
    required this.color,
    required this.picture,
  });

  final double side;
  final double corner;
  final Color color;
  final CameraPicture? picture;

  @override
  Widget build(BuildContext context) {
    final picture = this.picture;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: side,
        child: CustomPaint(
          foregroundPainter: _Corners(color: color, side: corner),
          child: picture == null
              ? null
              : ClipRect(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: RotatedBox(
                      quarterTurns: picture.turns,
                      child: SizedBox(
                        width: picture.width,
                        height: picture.height,
                        child: Texture(textureId: picture.texture),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Corners extends CustomPainter {
  const _Corners({required this.color, required this.side});

  final Color color;
  final double side;

  static const double _thick = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final right in [false, true]) {
      for (final bottom in [false, true]) {
        final x = right ? size.width - side : 0.0;
        final y = bottom ? size.height - side : 0.0;
        canvas
          ..drawRect(
            Rect.fromLTWH(x, bottom ? size.height - _thick : 0, side, _thick),
            paint,
          )
          ..drawRect(
            Rect.fromLTWH(right ? size.width - _thick : 0, y, _thick, side),
            paint,
          );
      }
    }
  }

  @override
  bool shouldRepaint(_Corners old) => old.color != color || old.side != side;
}
