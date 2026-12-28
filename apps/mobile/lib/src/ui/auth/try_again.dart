import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Makes [attempt] again while there is no way to the server: after 2 seconds,
/// after 4, then every 8, and as soon as the app is in front again.
///
/// Whoever uses it arms it after an attempt that did not reach the server, and
/// stops it on any other end of one, or when what was to be sent has changed.
class TryAgain {
  TryAgain(this.attempt);

  final VoidCallback attempt;

  Timer? _timer;
  AppLifecycleListener? _front;
  int _tries = 0;

  static const _longest = 8;

  void arm() {
    _timer?.cancel();
    _front ??= AppLifecycleListener(onResume: _now);
    final seconds = math.min(_longest, 2 << math.min(_tries, 3));
    _tries += 1;
    _timer = Timer(Duration(seconds: seconds), _now);
  }

  void _now() {
    if (_timer == null) return;
    _timer!.cancel();
    _timer = null;
    attempt();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _front?.dispose();
    _front = null;
    _tries = 0;
  }
}
