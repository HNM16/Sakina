import 'package:flutter/material.dart';

import '../../icons.dart';
import '../section.dart';
import 'you/profile_page.dart';

/// The user, and the settings that belong to them.
class ProfileSection extends SakinaSection {
  const ProfileSection();

  @override
  String get id => 'profile';

  @override
  String get labelKey => 'kit.tab.profile';

  @override
  IconData get icon => SakinaIcons.profile;

  @override
  IconData get selectedIcon => SakinaIcons.profileOpen;

  @override
  Widget build(BuildContext context, SectionScope scope) =>
      ProfilePage(scope: scope);
}
