import 'package:flutter/material.dart';

import '../../alerts.dart';
import '../../chat_repository.dart';
import '../../data_use.dart';
import '../../media_service.dart';
import '../../network.dart';
import '../../photo_store.dart';
import '../../settings.dart';
import '../../voice/voice_player.dart';
import '../pages.dart';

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
    required this.photos,
    required this.pages,
    required this.tab,
    required this.settings,
    required this.network,
    required this.use,
    required this.alerts,
    required this.voices,
    required this.deviceId,
    required this.selfName,
    this.selfEmail,
    required this.language,
    required this.onLanguageChanged,
    required this.themeId,
    required this.onThemeChanged,
    this.textSize,
    required this.onTextSizeChanged,
    required this.onSignOut,
  });

  /// Chats, messages and the socket. Owned by the app, shared by reference.
  final ChatRepository repository;

  /// Attachments: chosen, taken to storage, and kept on the phone.
  final MediaService media;

  /// Pictures of people and chats, kept on the phone in two sizes.
  final PhotoStore photos;

  /// How a page of another section, or of another job, is opened.
  final SakinaPages pages;

  /// The id of the section that is shown: 'chats' or 'profile'. The shell
  /// follows it, and sets it when somebody moves the strip.
  final ValueNotifier<String> tab;

  /// What this person chose for this phone, and the app keeps for them.
  final SakinaSettings settings;

  /// Wi-Fi, a mobile network, or none.
  final PhoneNetwork network;

  /// What the app has used of the mobile network, and what it may load by
  /// itself.
  final DataUse use;

  /// The alerts of this phone.
  final SakinaAlerts alerts;

  /// The one player of voice messages in the whole app.
  final VoicePlayer voices;

  /// This phone's own id, by which it finds itself in the list of devices.
  final String deviceId;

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

  /// The chosen text size, 1.0 to 1.5, or null to follow the phone.
  final double? textSize;
  final Future<void> Function(double? value) onTextSizeChanged;

  /// Signs this phone out. Completes when it is; what the server still has to
  /// hear is said later. Lives on the app, not on a section, because it puts
  /// away things every section is holding.
  final Future<void> Function() onSignOut;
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
