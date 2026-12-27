import 'package:flutter/material.dart';

import '../../chat_repository.dart';
import '../../media_service.dart';
import '../../photo_store.dart';

/// Everything a section is allowed to know about the app around it.
///
/// Handed *in* rather than reached for. A section never imports `main.dart`,
/// never imports another section, and never digs a dependency out of an
/// InheritedWidget it did not declare — so a section can be rewritten, or
/// deleted, without any other section noticing.
///
/// ## Adding a capability
///
/// When a section needs something new — a payments client, a mini-app host,
/// a call controller — add a field here and populate it in `main.dart`.
/// Existing sections are unaffected: they simply do not read it. That is the
/// whole reason this is one object rather than a per-section parameter list.
///
/// Nullable fields are the exception worth allowing: a capability that does
/// not exist yet (calls has no signalling, explore has no feed) is honestly
/// null, and the section shows the state that says so rather than pretending.
@immutable
class SectionScope {
  const SectionScope({
    required this.repository,
    required this.media,
    required this.selfName,
    this.selfEmail,
    required this.language,
    required this.onLanguageChanged,
    required this.themeId,
    required this.onThemeChanged,
    required this.onSignOut,
    required this.photos,
    this.textSize,
    required this.onTextSizeChanged,
  });

  /// Chats, messages and the socket. Owned by the app, shared by reference.
  final ChatRepository repository;

  /// Uploads and downloads for attachments.
  final MediaService media;

  /// What the server called this account at sign-in, or null for one that has
  /// never been named.
  final String? selfName;

  /// The address the codes for this account go to, when it is known here.
  final String? selfEmail;

  /// The language the user picked, or null to follow the phone.
  final String? language;
  final Future<void> Function(String? code) onLanguageChanged;

  /// The chosen theme's id, or null to follow the phone. See `ui/themes/`.
  final String? themeId;
  final Future<void> Function(String? id) onThemeChanged;

  /// Tears down the session. Lives on the app, not on a section, because it
  /// disposes things every section is holding.
  final VoidCallback onSignOut;

  /// Pictures of people and chats, kept on the phone in two sizes.
  final PhotoStore photos;

  /// The chosen text size, 1.0 to 1.5, or null to follow the phone.
  final double? textSize;
  final Future<void> Function(double? value) onTextSizeChanged;
}

/// One tab of the app.
///
/// A section is a *declaration*, not a widget: it says what it is called, what
/// it looks like in the bar, and how to build its root. The shell renders it
/// without knowing anything else, which is what lets the shell stay fixed while
/// the sections behind it change shape over and over.
///
/// Everything a section owns lives under `ui/sections/<id>/`. Shared vocabulary
/// — motion primitives, skeletons, indicators, the mark — lives in `ui/` and
/// may be used by any of them. `pnpm test:boundaries` fails the build if one
/// section imports another.
@immutable
abstract class SakinaSection {
  const SakinaSection();

  /// Stable identifier. The shell keeps a section's place on the strip by it.
  String get id;

  /// Key into [L10n]. The label is translated at build time, not stored here,
  /// because the bar rebuilds when the language changes.
  String get labelKey;

  IconData get icon;

  /// Shown when the tab is selected. Material's convention is a filled
  /// counterpart to the outlined resting icon; it carries the selection for
  /// anyone who cannot see the accent colour.
  IconData get selectedIcon;

  /// The section's root screen. It stays alive beside the other sections, and
  /// what it pushes lies over the shell and its bar.
  ///
  /// Its main list takes the [PrimaryScrollController], so that a tap on the
  /// tab one is in goes to the top, and leaves `MediaQuery.padding.bottom` free
  /// at its end, which is what the iPhone's bar covers.
  Widget build(BuildContext context, SectionScope scope);
}
