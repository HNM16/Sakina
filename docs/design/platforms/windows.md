# Sakina on Windows: the brief

27 December 2026. For the Windows team. Written by research and development as part of S21 in the
[proposals of round two](../../rnd/proposals/2026-12-27.md); what the directors decided is in [`docs/decisions/`](../../decisions/README.md).

**Not now.** The first version is for phones. These ten lines wait until the phones are in people's hands, and then this
comes back to a vote. There is no Windows program: `apps/mobile` has no `windows/` folder, and nothing here was built or
run on Windows.

## Ten lines

1. The same app with the Mac drawing's two panes: not a web page in a wrapper, not a stretched phone. Chats and Profile
   only, black and white, solid surfaces.
2. Start from [`docs/design/mac`](../mac/) once S21 has put it right: no Calls, «ту же почту, что и на телефоне», both
   offline lines, paste and drag.
3. A window for a 1366 by 768 laptop at 125 per cent, about 1093 by 566 left above the taskbar: it opens no larger than
   that, works down to about 360 wide, snaps, comes back where it was, and is called Sakina.
4. Enter sends, Shift+Enter makes a new line. The right button, the menu key and Shift+F10 open the menu at the pointer.
   Ctrl shortcuts go by the key's place, so they work on Russian and Tajik layouts.
5. Closing keeps it by the clock, said once, with a plain Quit there. «Запускать с Windows» is a switch that starts off.
6. Our push does not reach Windows (`firebase_messaging` has no side for it): Sakina keeps its own connection and shows its
   own alerts with a field to answer (`flutter_local_notifications` 19 or later; the app is on 18). One switch shows the
   name without the words.
7. It obeys Windows: animations switched off (the engine does not pass this on, so our runner must), contrast themes, text
   size, and a title bar in Sakina's own light or dark.
8. Replace what has no Windows side: `sqflite`, `video_player`, `firebase_messaging`. The server learns `windows` and the
   computer's name, so the list of devices can tell it apart.
9. «Light» is said only after measuring on an old office computer with 4 GB and no graphics card: memory, start, frames,
   with Impeller on and off.
10. Microsoft Store first, but Microsoft's own pages are opened before anybody chooses an account, and that choice is the
    owner's. Ask office workers first about a switch for a shared computer and about Tajik letters on AltGr.

## What the directors added

- The Mac team corrects its drawing now and draws pasting a picture. Dropping a file on a name and the small laptop
  windows come when the computers get their turn. So line 2 is not finished until then.
- The server learns the new kinds of device when the first program for a computer is started, not before.
- The database, alerts and video each need another part on Windows. That is a project of its own and takes nobody away
  from the phones.

## How sure we are

Sources and links are in the [Windows desk's notes](../../rnd/research/2026-12-27-windows.md).

- **Read** in our code, in Flutter 3.47.2 or on pub.dev: lines 6 and 8, the animations in line 7, Impeller in line 9.
- **Counted, not tried:** the window in line 3, from 1366 by 768 at 125 per cent.
- **From search summaries only:** Windows' own habits and everything about the Store. `learn.microsoft.com` was closed to
  us. Somebody opens those pages before a number from them decides anything.
- **Guesses:** that office workers would use Sakina on a computer, and that they share one. Ask them.
