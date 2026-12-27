// What a person is called and the circle that stands for them, wherever they
// appear: in a list, in a header, on their own page.
import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../theme.dart';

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

/// The letter in a picture circle: the first whole character of [name], never a
/// half of one, and not the @ of an @name.
String initialOf(String name) {
  var rest = name.trim();
  if (rest.length > 1 && rest.startsWith('@')) rest = rest.substring(1);
  return rest.isEmpty ? '?' : rest.characters.first.toUpperCase();
}

/// The circle of a person: the first letter of what they are called.
///
/// It is decoration beside the name, which is read out, so a screen reader
/// passes over it, and it keeps its size when words grow. [glyph] takes the
/// place of the letter for what is not one person.
class PersonCircle extends StatelessWidget {
  const PersonCircle({
    super.key,
    required this.name,
    required this.size,
    this.glyph,
  });

  final String name;
  final double size;
  final IconData? glyph;

  @override
  Widget build(BuildContext context) {
    final palette = SakinaPalette.of(context);

    return SizedBox(
      width: size,
      height: size,
      child: ExcludeSemantics(
        child: CircleAvatar(
          backgroundColor: palette.raised,
          foregroundColor: palette.ink,
          child: glyph == null
              ? Text(
                  initialOf(name),
                  textScaler: TextScaler.noScaling,
                  style: SakinaType.row.copyWith(
                    fontSize: size * .42,
                    fontWeight: FontWeight.w500,
                    height: 1,
                  ),
                )
              : Icon(glyph, size: size / 2, color: palette.ink2),
        ),
      ),
    );
  }
}
