import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/account_book.dart';
import 'package:sakina/src/account_models.dart';
import 'package:sakina/src/chat_repository.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/models.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/socket_client.dart';
import 'package:sakina/src/text_size.dart';
import 'package:sakina/src/theme.dart';
import 'package:sakina/src/ui/sections/section.dart';

import '../fakes.dart' as repairs;

export '../fonts.dart';

Duration ms(num value) => Duration(microseconds: (value * 1000).round());

/// The widths everything has to hold at.
const widths = [320.0, 360.0, 393.0, 834.0];

const android = TargetPlatform.android;
const iPhone = TargetPlatform.iOS;

/// A phone of this size, with what its edges cover.
void screen(
  WidgetTester tester,
  double width, {
  double height = 780,
  double bottom = 0,
  double left = 0,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  final edge = FakeViewPadding(bottom: bottom, left: left);
  tester.view.padding = edge;
  tester.view.viewPadding = edge;
  addTearDown(tester.view.reset);
}

/// The keyboard, so high.
void keyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
}

enum Asked { androidWay, iPhoneWay }

/// The phone asks for less movement, in one of its two ways.
void lessMovement(WidgetTester tester, [Asked how = Asked.androidWay]) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(
    disableAnimations: how == Asked.androidWay,
    reduceMotion: how == Asked.iPhoneWay,
  );
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// The app round [home], as `main.dart` has it.
Widget app(
  Widget home, {
  TargetPlatform platform = android,
  bool day = false,
  Locale locale = const Locale('ru'),
  double? textSize,
  TextDirection direction = TextDirection.ltr,
}) =>
    MaterialApp(
      theme: day
          ? SakinaTheme.day(platform: platform)
          : SakinaTheme.night(platform: platform),
      locale: locale,
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: localizationDelegates,
      builder: (context, child) => Directionality(
        textDirection: direction,
        child: SakinaReduceMotion(
          child: SakinaTextSize(choice: textSize, child: child!),
        ),
      ),
      home: home,
    );

/// How often a widget was built and laid out.
class Counted extends StatelessWidget {
  const Counted(this.count, {super.key, required this.child});

  final Count count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    count.built += 1;
    return _Measured(count: count, child: child);
  }
}

class Count {
  int built = 0;
  int laidOut = 0;
  int painted = 0;

  void reset() => built = laidOut = painted = 0;

  @override
  String toString() => 'built $built, laid out $laidOut, painted $painted';
}

class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.count, super.child});

  final Count count;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCounted(count);
}

class _RenderCounted extends RenderProxyBox {
  _RenderCounted(this.count);

  final Count count;

  @override
  void performLayout() {
    count.laidOut += 1;
    super.performLayout();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    count.painted += 1;
    super.paint(context, offset);
  }
}

/// The chats and nothing else.
class FakeRepository extends ChangeNotifier implements ChatRepository {
  FakeRepository(this._chats, {this.loading = false});

  List<ChatSummary> _chats;

  @override
  bool loading;

  @override
  List<ChatSummary> get chats => _chats;

  set chats(List<ChatSummary> value) {
    _chats = value;
    notifyListeners();
  }

  @override
  String get selfId => 'me';

  @override
  Stream<Map<String, dynamic>> get notices => const Stream.empty();

  @override
  bool get mustUpdate => false;

  @override
  LineState get line => LineState.fine;

  @override
  Arrival? get arrival => null;

  @override
  late final AccountBook account = AccountBook(this);

  @override
  String? nameOf(String userId) => null;

  @override
  List<String> typingIn(String chatId) => const [];

  @override
  Future<void> changeSettings(String chatId,
      {bool? muted, bool? pinned, bool? archived}) async {}

  @override
  Draft? draftOf(String chatId) => null;

  @override
  bool get firstLoadFailed => false;

  @override
  SocketStatus get connection => SocketStatus.connected;

  @override
  Future<void> resync() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ChatSummary chat(
  int n, {
  int unread = 0,
  bool muted = false,
  bool archived = false,
}) =>
    ChatSummary(
      id: 'chat-$n',
      kind: 'group',
      title: 'Чат $n',
      lastSeq: 10,
      readUpToSeq: 10,
      unread: unread,
      muted: muted,
      archived: archived,
      members: const [],
    );

SectionScope scope(ChatRepository repository) => repairs.scopeWith(
      repository: repository,
      selfName: 'Нигора',
    );

/// The layers round [what] that draw it aside first and then fade, filter or
/// clip it.
List<String> layersOver(WidgetTester tester, Finder what) {
  final names = <String>[];
  RenderObject? at = tester.renderObject(what);
  while (at != null && !at.isRepaintBoundary) {
    at = at.parent;
  }
  // ignore: invalid_use_of_protected_member
  Layer? layer = at?.debugLayer;
  while (layer != null) {
    if (layer is OpacityLayer ||
        layer is ImageFilterLayer ||
        layer is ColorFilterLayer ||
        layer is BackdropFilterLayer ||
        layer is ShaderMaskLayer ||
        layer is ClipPathLayer ||
        layer is ClipRRectLayer) {
      names.add('${layer.runtimeType}');
    }
    layer = layer.parent;
  }
  return names;
}
