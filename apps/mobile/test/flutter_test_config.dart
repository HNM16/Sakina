import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

/// Holds for every test: a finger that lands beside what it was meant for is
/// an error, not a line of warning nobody reads.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  WidgetController.hitTestWarningShouldBeFatal = true;
  await testMain();
}
