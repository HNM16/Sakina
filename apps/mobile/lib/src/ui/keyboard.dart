import 'dart:ui' show FlutterView;

import 'package:flutter/widgets.dart';

/// Keeps the keyboard away once somebody has put it away.
///
/// An Android phone puts the keyboard down without taking the field from the
/// person. A menu, a photo or a page that then lies over it gives the field back
/// when it goes, and with the field the keyboard would come up, which nobody
/// asked for. So the field is let go of when something else opens.
///
/// A keyboard that is up when something opens comes back after it, and one that
/// stands beside the phone never was up: there the field stays.
class KeyboardStaysAway extends NavigatorObserver with WidgetsBindingObserver {
  double _before = 0;

  /// The field that the keyboard was put away from.
  FocusNode? _from;

  static FlutterView? get _view =>
      WidgetsBinding.instance.platformDispatcher.implicitView;

  void start() {
    _before = _view?.viewInsets.bottom ?? 0;
    WidgetsBinding.instance.addObserver(this);
  }

  void stop() => WidgetsBinding.instance.removeObserver(this);

  @override
  void didChangeMetrics() {
    final now = _view?.viewInsets.bottom ?? 0;
    if (now > 0) {
      _from = null;
    } else if (_before > 0) {
      final focus = FocusManager.instance.primaryFocus;
      final field = focus?.context?.findAncestorStateOfType<EditableTextState>();
      _from = field == null ? null : focus;
    }
    _before = now;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_from case final field? when field.hasFocus) field.unfocus();
    _from = null;
  }
}
