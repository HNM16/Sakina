import 'section.dart';
import 'calls/calls_section.dart';
import 'chats/chats_section.dart';
import 'explore/explore_section.dart';
import 'profile/profile_section.dart';

/// The tabs, in the order they appear.
///
/// This list is the only place the app knows how many sections there are.
/// Adding one is a file under `ui/sections/` and a line here; reordering is
/// reordering this list. Neither the shell nor the bar counts or names them.
///
/// Chats is first because it is what the app is for, and because Back from
/// anywhere else in the strip goes to it (see `shell.dart`).
const sakinaSections = <SakinaSection>[ChatsSection(), ProfileSection()];

/// In the code, on no bar, opened by nothing. A section opens by moving from
/// here to [sakinaSections].
const closedSections = <SakinaSection>[CallsSection(), ExploreSection()];
