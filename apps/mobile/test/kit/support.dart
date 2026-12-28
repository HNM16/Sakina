import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/l10n.dart';
import 'package:sakina/src/motion.dart';
import 'package:sakina/src/text_size.dart';
import 'package:sakina/src/theme.dart';

export '../fonts.dart';
export '../pictures.dart';

const android = TargetPlatform.android;
const iPhone = TargetPlatform.iOS;

L10n words(String language) => L10n(Locale(language));

/// The app round [home].
Widget app(
  Widget home, {
  TargetPlatform platform = android,
  bool day = false,
  String language = 'ru',
  double text = 1,
}) =>
    MaterialApp(
      // Another phone is another app: a theme would only cross over to it.
      key: ValueKey(platform),
      debugShowCheckedModeBanner: false,
      theme: day
          ? SakinaTheme.day(platform: platform)
          : SakinaTheme.night(platform: platform),
      locale: Locale(language),
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: localizationDelegates,
      builder: (context, child) => SakinaReduceMotion(
        child: SakinaTextSize(choice: text, child: child!),
      ),
      home: home,
    );

/// A phone of this size, with what its edges cover.
void phone(
  WidgetTester tester,
  double width, {
  double height = 780,
  double top = 0,
  double bottom = 0,
  double ratio = 1,
}) {
  tester.view.devicePixelRatio = ratio;
  tester.view.physicalSize = Size(width, height) * ratio;
  final edge = FakeViewPadding(top: top * ratio, bottom: bottom * ratio);
  tester.view.padding = edge;
  tester.view.viewPadding = edge;
  addTearDown(tester.view.reset);
}

void keyboard(WidgetTester tester, double height) {
  tester.view.viewInsets =
      FakeViewPadding(bottom: height * tester.view.devicePixelRatio);
}

void lessMovement(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

/// Everything of kind [T] that is drawn under [root].
Iterable<T> renders<T extends RenderObject>(WidgetTester tester) sync* {
  final found = <T>[];
  void look(RenderObject object) {
    if (object is T) found.add(object);
    object.visitChildren(look);
  }

  look(tester.binding.renderViews.first);
  yield* found;
}

/// Lets what is read from the disk come.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// What a person can press or change, as a screen reader is told it.
Iterable<SemanticsNode> controls(WidgetTester tester) sync* {
  final all = <SemanticsNode>[];
  bool look(SemanticsNode node) {
    if (node.isInvisible) return true;
    all.add(node);
    node.visitChildren(look);
    return true;
  }

  look(tester
      .binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  for (final node in all) {
    final data = node.getSemanticsData();
    if (data.flagsCollection.isHidden) continue;
    if (data.hasAction(SemanticsAction.tap) ||
        data.hasAction(SemanticsAction.longPress)) {
      yield node;
    }
  }
}

Rect onScreen(SemanticsNode node) {
  var box = node.rect;
  SemanticsNode? at = node;
  while (at != null) {
    if (at.transform != null) {
      box = MatrixUtils.transformRect(at.transform!, box);
    }
    at = at.parent;
  }
  return box;
}
