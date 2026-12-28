// What a person or a chat is called and the circle that stands for them, wherever
// they appear: in a list, in a header, on their own page.
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';

/// What to call a person.
///
/// A name never known is "someone". An empty one is the @name, and without
/// that the words for a person who has not said their name.
String personName(L10n l10n, {String? known, PublicUser? user}) {
  final name = known ?? user?.displayName;
  if (name == null) return l10n.t('someone');
  final trimmed = name.trim();
  if (trimmed.isNotEmpty) return trimmed;
  final username = user?.username;
  if (username != null && username.isNotEmpty) return '@$username';
  return l10n.t('profile_unnamed');
}

/// The last name known for a person, or null when there never was one.
typedef NameOf = String? Function(String userId);

/// What a chat is called: its title, or the other person in a direct chat.
String chatTitle(
  L10n l10n,
  ChatSummary chat, {
  required String selfId,
  required NameOf nameOf,
}) {
  final title = chat.title;
  if (title != null && title.trim().isNotEmpty) return title;
  final others = chat.members.where((m) => m.id != selfId).toList();
  if (others.isEmpty) return personName(l10n);
  return others
      .map((m) => personName(l10n, known: nameOf(m.id), user: m))
      .join(', ');
}

/// The letter in a picture circle: the first whole character of [name], never a
/// half of one, and not the @ of an @name.
String initialOf(String name) {
  var rest = name.trim();
  if (rest.length > 1 && rest.startsWith('@')) rest = rest.substring(1);
  return rest.isEmpty ? '?' : rest.characters.first.toUpperCase();
}
