import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where pictures go, or null: then none are taken.
final picturesFolder = Platform.environment['SAKINA_PICTURES'];

/// Writes what is on the screen to `<name>.png` in the folder SAKINA_PICTURES
/// names. Without the variable it does nothing.
Future<void> takePicture(WidgetTester tester, String name) async {
  if (picturesFolder == null) return;
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image =
        await layer.toImage(Offset.zero & view.flutterView.physicalSize);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$picturesFolder/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
