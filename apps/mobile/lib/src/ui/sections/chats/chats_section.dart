import 'package:flutter/material.dart';

import '../../icons.dart';
import '../section.dart';
import 'list/chats_page.dart';

/// Conversations. The section the app is for.
class ChatsSection extends SakinaSection {
  const ChatsSection();

  @override
  String get id => 'chats';

  @override
  String get labelKey => 'kit.tab.chats';

  @override
  IconData get icon => SakinaIcons.chats;

  @override
  IconData get selectedIcon => SakinaIcons.chatsOpen;

  @override
  Widget build(BuildContext context, SectionScope scope) =>
      ChatsPage(scope: scope);
}
