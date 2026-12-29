import 'package:flutter/widgets.dart';

/// The icons of the app, drawn as in the approved design.
///
/// They are Material Symbols Rounded by Google (Apache License 2.0), in a font of
/// only these. Made by assets/icons/build.py: add a line there, not here.
abstract final class SakinaIcons {
  static const _font = 'Sakina Icons';
  static const IconData archive = IconData(0xE000, fontFamily: _font);
  static const IconData unarchive = IconData(0xE001, fontFamily: _font);
  static const IconData search = IconData(0xE002, fontFamily: _font);
  static const IconData newChat = IconData(0xE003, fontFamily: _font);
  static const IconData attach = IconData(0xE004, fontFamily: _font);
  static const IconData mic = IconData(0xE005, fontFamily: _font);
  static const IconData stop = IconData(0xE006, fontFamily: _font);
  static const IconData play = IconData(0xE007, fontFamily: _font);
  static const IconData pause = IconData(0xE008, fontFamily: _font);
  static const IconData send = IconData(0xE009, fontFamily: _font);
  static const IconData reply = IconData(0xE00A, fontFamily: _font);
  static const IconData copy = IconData(0xE00B, fontFamily: _font);
  static const IconData forward = IconData(0xE00C, fontFamily: _font);
  static const IconData edit = IconData(0xE00D, fontFamily: _font);
  static const IconData delete = IconData(0xE00E, fontFamily: _font);

  /// A report.
  static const IconData flag = IconData(0xE00F, fontFamily: _font);
  static const IconData pin = IconData(0xE010, fontFamily: _font);
  static const IconData unpin = IconData(0xE011, fontFamily: _font);
  static const IconData mute = IconData(0xE012, fontFamily: _font);
  static const IconData unmute = IconData(0xE013, fontFamily: _font);

  /// Mark as read.
  static const IconData read = IconData(0xE014, fontFamily: _font);

  /// Choose several.
  static const IconData pick = IconData(0xE015, fontFamily: _font);

  /// Leave a group, sign out.
  static const IconData leave = IconData(0xE016, fontFamily: _font);
  static const IconData camera = IconData(0xE017, fontFamily: _font);

  /// The photos of the phone.
  static const IconData photos = IconData(0xE018, fontFamily: _font);
  static const IconData file = IconData(0xE019, fontFamily: _font);
  static const IconData video = IconData(0xE01A, fontFamily: _font);
  static const IconData qr = IconData(0xE01B, fontFamily: _font);
  static const IconData scan = IconData(0xE01C, fontFamily: _font);
  static const IconData more = IconData(0xE01D, fontFamily: _font);
  static const IconData close = IconData(0xE01E, fontFamily: _font);

  /// Back on Android. See [backApple].
  static const IconData back = IconData(0xE01F, fontFamily: _font);
  static const IconData down = IconData(0xE020, fontFamily: _font);
  static const IconData person = IconData(0xE021, fontFamily: _font);
  static const IconData people = IconData(0xE022, fontFamily: _font);
  static const IconData channel = IconData(0xE023, fontFamily: _font);
  static const IconData add = IconData(0xE024, fontFamily: _font);
  static const IconData data = IconData(0xE025, fontFamily: _font);
  static const IconData storage = IconData(0xE026, fontFamily: _font);
  static const IconData alerts = IconData(0xE013, fontFamily: _font);

  /// Privacy. The design draws it as a lock.
  static const IconData shield = IconData(0xE027, fontFamily: _font);
  static const IconData devices = IconData(0xE028, fontFamily: _font);

  /// The size of words, day and night.
  static const IconData look = IconData(0xE029, fontFamily: _font);
  static const IconData language = IconData(0xE02A, fontFamily: _font);
  static const IconData info = IconData(0xE02B, fontFamily: _font);
  static const IconData offline = IconData(0xE02C, fontFamily: _font);
  static const IconData waiting = IconData(0xE02D, fontFamily: _font);
  static const IconData sent = IconData(0xE02E, fontFamily: _font);
  static const IconData readTicks = IconData(0xE02F, fontFamily: _font);
  static const IconData failed = IconData(0xE030, fontFamily: _font);
  static const IconData download = IconData(0xE031, fontFamily: _font);
  static const IconData block = IconData(0xE032, fontFamily: _font);
  static const IconData minus = IconData(0xE033, fontFamily: _font);
  static const IconData plus = IconData(0xE024, fontFamily: _font);

  /// Back on an iPhone.
  static const IconData backApple = IconData(0xE034, fontFamily: _font);

  /// A row that opens a page, on an iPhone.
  static const IconData onward = IconData(0xE035, fontFamily: _font);

  /// The tab, and the same one when it is open.
  static const IconData chats = IconData(0xE036, fontFamily: _font);
  static const IconData chatsOpen = IconData(0xE037, fontFamily: _font);

  /// The tab, and the same one when it is open.
  static const IconData profile = IconData(0xE038, fontFamily: _font);
  static const IconData profileOpen = IconData(0xE039, fontFamily: _font);

  /// The face of somebody whose account is gone.
  static const IconData nobody = IconData(0xE03A, fontFamily: _font);

  /// One photo, before a line of the list.
  static const IconData photo = IconData(0xE03B, fontFamily: _font);

  /// The mark of a chat that is kept at the top.
  static const IconData pinned = IconData(0xE03C, fontFamily: _font);

  /// While it records.
  static const IconData recording = IconData(0xE03D, fontFamily: _font);
  static const IconData newGroup = IconData(0xE03E, fontFamily: _font);
  static const IconData newPerson = IconData(0xE03F, fontFamily: _font);
  static const IconData share = IconData(0xE040, fontFamily: _font);
  static const IconData show = IconData(0xE041, fontFamily: _font);
  static const IconData link = IconData(0xE042, fontFamily: _font);

  /// [more] on an iPhone.
  static const IconData moreApple = IconData(0xE043, fontFamily: _font);

  /// Try once more.
  static const IconData again = IconData(0xE044, fontFamily: _font);

  /// Enlarge a photo, and back to all of it.
  static const IconData larger = IconData(0xE045, fontFamily: _font);
  static const IconData whole = IconData(0xE046, fontFamily: _font);

  /// A photo or a file that is not on the phone yet.
  static const IconData bring = IconData(0xE047, fontFamily: _font);
}
