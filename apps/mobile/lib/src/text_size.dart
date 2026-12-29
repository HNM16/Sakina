import 'package:flutter/material.dart';

import 'layout.dart';
import 'session.dart';
import 'theme.dart';

/// The size of words, and what else the whole app draws according to the screen
/// it is on. Wraps the app once, under its theme.
///
/// - With no choice the phone's text size is followed, from 1.0 up to
///   [SakinaLayout.maxTextScale]. A choice of 1.0 to 1.5 takes its place.
/// - On a phone 343 wide or less, rows have margins of 12, and the Android
///   header is 56 high there and on a turned phone.
/// - A keyboard's place is ringed, see [SakinaFocusRing].
class SakinaTextSize extends StatelessWidget {
  const SakinaTextSize({super.key, required this.choice, required this.child});

  /// [Session.smallestText] to [Session.largestText]; null follows the phone.
  final double? choice;
  final Widget child;

  /// From here the approved layout for large text holds.
  static const double largeFrom = 1.3;

  /// How far words in a header and a tab bar grow. Past these a title would
  /// push out what stands beside it.
  static const double headerCap = 1.25;
  static const double largeTitleCap = 1.2;
  static const double tabCap = 1.2;
  static const double centredTitleCap = 1.1;

  /// The text scaler held to [cap], for a `Text` that stops growing there:
  /// `Text(title, textScaler: SakinaTextSize.capped(context, SakinaTextSize.headerCap))`.
  static TextScaler capped(BuildContext context, double cap) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: cap);

  static bool isLarge(BuildContext context) =>
      // A phone's own scaling need not be linear, so it is asked what it does
      // to running text.
      MediaQuery.textScalerOf(context).scale(16) >= 16 * largeFrom - .01;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final chosen = choice;
    final scaler = chosen == null
        ? media.textScaler.clamp(
            minScaleFactor: 1,
            maxScaleFactor: SakinaLayout.maxTextScale,
          )
        : TextScaler.linear(chosen.clamp(Session.smallestText, Session.largestText));

    final theme = Theme.of(context);
    final tight = media.size.width <= SakinaLayout.tightWidth;
    final barHeight = SakinaLayout.barHeightFor(
      media.size,
      apple: isApple(context),
    );

    return MediaQuery(
      data: media.copyWith(textScaler: scaler),
      // Always the same three widgets, so that turning the phone does not
      // rebuild the app from nothing.
      child: Theme(
        data: theme.copyWith(
          appBarTheme: theme.appBarTheme.copyWith(toolbarHeight: barHeight),
          listTileTheme: tight
              ? theme.listTileTheme.copyWith(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: SakinaSpace.x12,
                  ),
                )
              : theme.listTileTheme,
        ),
        child: SakinaFocusRing(child: child),
      ),
    );
  }
}
