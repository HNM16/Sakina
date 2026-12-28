import 'package:flutter/foundation.dart';

/// For what ends with a sign-in. It is let go of at once, while the pages that
/// show it are still on their way out of sight, and some of them listen anew on
/// that way. They hear nothing more.
mixin QuietOnceOver on ChangeNotifier {
  bool _over = false;

  @override
  void addListener(VoidCallback listener) {
    if (!_over) super.addListener(listener);
  }

  @override
  void dispose() {
    _over = true;
    super.dispose();
  }
}
