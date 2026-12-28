import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../account_models.dart';
import '../media_service.dart';
import 'sections/section.dart';

/// How one screen opens another.
///
/// A page never imports a page of another section, or of another job inside
/// its own: it asks for one here, through its scope. The only implementation is
/// `SakinaSectionPages` in `ui/sections/sections.dart`, the one file that may
/// know every section, so a screen can be rewritten or thrown away and nothing
/// that opens it has to change.
///
/// Every page goes in with the page movement of the phone; the Future is done
/// when the page has been closed again.
abstract class SakinaPages {
  const SakinaPages();

  /// Opens a chat. [seq]: at this message, with the found tone. [searching]:
  /// with the search field of this chat open. [fresh]: first shows the chats
  /// section and closes everything over the list, so that Back leads to the
  /// list (an alert, a new group, a chat opened from the sign-out question).
  /// [arrived]: a camera photo that Android gave back late.
  Future<void> chat(
    BuildContext context,
    SectionScope scope,
    String chatId, {
    int? seq,
    bool searching = false,
    bool fresh = false,
    PickedMedia? arrived,
  });

  /// A person. [roomId]: opened from this group or channel.
  Future<void> person(
    BuildContext context,
    SectionScope scope,
    String personId, {
    String? roomId,
  });

  /// A group or channel one is in.
  Future<void> room(BuildContext context, SectionScope scope, String chatId);

  /// A channel one is not in.
  Future<void> channel(
    BuildContext context,
    SectionScope scope,
    ChannelCard card,
  );

  /// Whom to write to. [find]: with the keyboard up, to type a name. [words]:
  /// what was typed already; it stands in the field and is looked for.
  Future<void> newChat(
    BuildContext context,
    SectionScope scope, {
    bool find = false,
    String words = '',
  });
  Future<void> invite(BuildContext context, SectionScope scope);
  Future<void> scan(BuildContext context, SectionScope scope);

  /// Whether this phone can read a code: there is no way to [scan] where it
  /// cannot. The phone is asked anew each time this is read.
  ValueListenable<bool> get scans;

  Future<void> myCode(BuildContext context, SectionScope scope);

  /// Where this person is signed in.
  Future<void> devices(BuildContext context, SectionScope scope);

  /// Search. [chatId]: only in this chat.
  Future<void> search(
    BuildContext context,
    SectionScope scope, {
    String? chatId,
  });
}
