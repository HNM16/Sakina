import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/src/theme.dart';

/// The app's own typeface, and the icon font, in a test: without them every
/// letter is a square of one width and nothing about fitting means anything.
Future<void> loadFonts() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());

  final plex = FontLoader(SakinaTheme.fontFamily);
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    plex.addFont(read('assets/fonts/IBMPlexSans-$weight.ttf'));
  }
  await plex.load();
  await (FontLoader('Sakina Icons')..addFont(read('assets/icons/SakinaIcons.ttf'))).load();

  final flutter = Platform.environment['FLUTTER_ROOT'];
  final icons = File(
    '$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (flutter != null && icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(read(icons.path))).load();
  }
}
