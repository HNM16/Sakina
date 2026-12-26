# Review: access and hard conditions

Prefix A. Written 26 December 2026. The question of every screen: can a person use it
with large text, a small or turned phone, a screen reader, no steady hand, or the sun
on the glass?

## Would I put this in front of the owner?

Not until A1 is repaired. With the largest text on a small phone the dialogs that
delete a chat or sign you out show a red button and no way out, or no button at all.
The rest is far better than usual: no control and no title is cut at 320 wide with
text at 1.5 in Tajik, every control has a name in the language on the screen, and
nothing is told by colour alone.

## What was tested, and what was not

Used in Chromium at real sizes, driven by script and looked at in pictures. Fixes marked
"tried" were run on a private copy; nothing under `docs/design/app` was changed.

| Check | How | Result |
| --- | --- | --- |
| Text at 1.5, 320x568 | Every screen and state: Tajik day Android; Russian night iOS | A1, A3, A10, A14 |
| Text at 1.5, 360x780 | Every screen and state, Tajik | Passes |
| Browser at 200% | 640x400 CSS pixels, which is 1280x800 at 200%; six screens | A1, A3; nothing scrolls sideways |
| Contrast | Every colour pair in use, both themes, from the screen's own colours | A17; the rest passes |
| Sunlight | Contrast again with strong glare added; pictures washed the same way | A21, owner question 1 |
| Colour alone | Sent, read, failed, muted, online, selected, missed | Passes |
| Names and roles | Chromium's accessibility tree, every screen, Tajik and Russian | A6, A8, A12 |
| Without the gesture | Swipe, long press, voice recorder | Recorder passes; A9 |
| Focus | 775 controls pressed by keyboard, one by one | A5, A6 |
| Focus ring | Every control, both platforms | Always there; clipped twice, A20 |
| Escape and back | Close only the top layer | Passes; A11 |
| Announcements | Watching live regions while sending, failing, recording, calling | A4, A7; forms pass |
| Reduced motion | Every state with the setting on, and while recording | Passes: nothing runs |
| Tap targets | Every control at 320 and 360, both platforms | None under 44; A19 |
| Turned phone | 568x320, 780x360, 844x390 | A1, A2, A3, A15 |
| Tablet | 834x1112, 1112x834 | Works; A16 |
| Notch, gesture bar | Top 44, bottom 34, then left and right 47 | Upright passes; A2 |

**Not tested:** a real phone, a real screen reader (VoiceOver, TalkBack), real sun, the
on-screen keyboard, a switch or a braille display. The glare figure is a model: it says
which greys go first, not what the eye will see.

**What carries over.** A5, A6 and the ring are faults of this HTML prototype. Flutter keeps
focus and closes off the page behind a sheet by itself; repair them if anyone will review
with a keyboard. A4, A7, A8, A9 and A12 are design decisions and must be made again in
the app's own semantics.

## Must not be shown like this

**A1. A dialog hides its way out.** Systems, `kit/kit.css:398`, `:400`.
At 320x568, text 1.5, Tajik: `you/sign-out` ends in the middle of a sentence and has no
button in sight. `conversations/delete-chat` and `people/leave` (channel, owner, delete)
show the top of the red button and no «Бекор». Nothing says it scrolls. Turned to
780x360 at ordinary text size, `you/sign-out` and `people/leave?owner` show only the red
button. A sheet keeps its buttons in view (`.sheet-actions`), a dialog does not.
Change (tried, all five hold): `.dialog-actions { position: sticky; bottom: -16px;
margin: 16px 0 -16px; padding: 8px 0 16px; background: var(--paper); }`.

## Repair before showing

**A2. Turned iPhone: the notch covers the back button.** Systems, `kit/tokens.css:62`.
The page asks for the whole screen (`viewport-fit=cover`), but only the top and bottom
insets exist. With 47 at each side, Back (at 4 to 48), attach, the microphone, the first
letters of every heading and the time at the end of every row lie under the notch.
Change (tried): `#phone > .page, #phone > .overlay.kind-sheet, #phone > .tabbar
{ padding-left: env(safe-area-inset-left, 0px); padding-right:
env(safe-area-inset-right, 0px); }`. In a chat the bare strips then show the page
colour; give that page the bar colour.

**A3. A call hides who it is and how long it lasts.** People, `people/b.css:27`.
On 320x568 at 1.5, "weak" in Russian on iOS: the clock and the megabytes are off the
screen; in Tajik the megabytes are cut in half. Turned to 780x360: half a face, no name,
no clock; "no answer" does not show the words «Ҷавоб нест». Change (tried): under
`max-height: 639px`, `--av-d: max(0px, calc(112px - (var(--ts) - 1) * 224px))` and 8 px
over the name when there is a banner; and for `(orientation: landscape) and
(max-height: 480px)` two columns, person left, keys right.

**A4. The screen reader talks into the recording.** Conversations, `b-chat.js:265`,
`:440`; systems, `kit/kit.js:530`. The recorder's clock sits in a `role="status"` and is
rewritten five times a second (18 changes in 3 s). A blind person's phone reads the
seconds aloud into their own message. Change: `role="timer" aria-live="off"` in both
places, and write only when the text differs.

**A5. The place is lost after closing anything.** Director, `kit/runtime.js:147`.
Close a sheet or a dialog, and focus is on nothing; the next Tab starts from the top of
the page. The same after most buttons that redraw the page: about 60 of the screens and
states. The line that should return focus never can, because `paint('none')` has just
replaced the button. Change (tried, from about 60 to 11; the code is at the end of this
report): remember what the control is, not the element. The 11 left are buttons that
vanish when pressed (Retry, Unblock, Save): there `redrawComposer` and the busy button
must move focus to the field or the heading.

**A6. The page behind a sheet is still open to a screen reader.** Director,
`kit/runtime.js:135`. Every sheet and dialog is read as "dialog" with no name; Tab walks
out of it into the list behind, Shift+Tab into the tab bar. Change (tried):
`aria-modal="true"`, `aria-labelledby` its `h2`, and `inert` on the page and the tab bar
while it is open.

**A7. Sending is silent.** Conversations, `b-chat.js:652`. "Sent", "not sent" and a new
message change nothing a screen reader hears. An answered call is silent too
(`people/b-call.js:74`: the role goes away at the moment of answering). Change: one
hidden `<p class="sr" role="status">` per chat that says «Отправлено», «Не отправлено»
or «Оча: …»; in the call, one that says «Разговор начался».

**A8. A message does not say who wrote it.** Conversations, `b-chat.js:200`. Each bubble
takes focus and opens a menu, but has no role and no name. In a chat with one person
nothing says whose words these are, and nothing says there is a menu. Change in `tag()`:
`aria-label` "Оча, 12:41: text" or "Вы, 13:06: text, не отправлено",
`aria-haspopup="dialog"`, and `role="button"`, or `role="group"` when the bubble holds
buttons of its own.

**A9. Seven things exist only behind a steady finger.** Conversations, `a-list.js:151`;
people, `a-person.js:89`, `a-room.js:63` and `:76`. Pin, mark read, archive, take out of
the archive, delete a chat and choose several need a hold of 0.4 s in which the finger
moves less than 8 px, or a swipe. `conversations-brief.md` leaves out a "more" button
because "what it would hold is on the person's page"; only Mute is there. Change: under
"Без звука" on those pages add «Закрепить вверху», «В архив» and, for a person,
«Удалить чат», with the words the menu already has.

**A10. The local time is what gets cut.** Systems, `kit/kit.js:299`. At 1.5 on 320 the
rows of `people/new-chat` and `people/room` read «дар шабака, он ҷо 15:…». The hour is
the reason the line is there. Change (tried): `[data-screen="people/new-chat"]
.row-sub.one, [data-screen="people/room"] .row-sub.one { white-space: normal; }`, or
`oneLine` only for rows that have a time at the end.

**A11. Back does not leave "Выбрано: 1".** Director, `kit/runtime.js:150` and `:166`;
conversations, `a-list.js:151`. While choosing chats, Escape and `Sakina.back()` do
nothing; the cross is the only way out. On Android everyone presses Back there. Change
(tried): before leaving, send a cancelable `leaving` event to the page; the list answers
it by ending the choice.

**A12. The unread number is a bare "2".** Systems, `kit/kit.js:345`. A row is read as
"Оча, 12:41, text, 2". And a voice row says «Паёми овозӣ Паёми овозӣ, 0:07». Change: a
hidden word before the number, «Непрочитанных: 2» / «Нахонда: 2» / "Unread: 2"; no
label on the icon when the text already begins with it (`kit.js:303`).

**A13. Six seconds to undo.** Systems, `kit/kit.js:645`. "Убрали из группы. Вернуть"
goes after 6 s, whoever is reading, with a finger on it or focus in it. With large text
or a screen reader that is not enough, and for removing a person there is no question
first. Change: 10 s when there is an action, and stop the clock while the snack is
touched or focused.

**A14. «Заблокированн-ые».** Systems, `kit/kit.css:30`. iOS, Russian, 1.5 on 320: the
title of `you/blocked` breaks inside the word with no hyphen. A title between two sides
has less room than on Android. Change (tried): `.hd.centred .t-title { font-size:
calc(20px * min(var(--ts), 1.1)); }`.

**A15. Turned phone: three pages show the wrong half.** `arrival/language`: English is
below the edge (`arrival/a.css:34`). `people/scan`: what to do and the button are below
the edge (`people/b.css:10`). `you/qr`: the code is cut, so it cannot be scanned
(`you/a.css:15`). Change (tried), all under `(orientation: landscape) and
(max-height: 480px)`: `.arrival-langs > .row { min-height: 56px }` and the mark at 56;
the scan window 150 square; the code as high as `calc(100dvh - 150px)`.

## Better, not needed

**A16. A tablet stretches everything.** Systems, `kit/tokens.css:59`. At 834 and 1112
a button is 800 wide and the time is a hand away from the name. Change (tried): from
640 wide and 600 high, `--gutter: max(16px, calc((100vw - 600px) / 2))` on `#phone`,
16 inside overlays, sheets 600 wide in the middle.

**A17. The unplayed part of my voice message.** Systems, `kit/tokens.css:11`, `:35`.
2.3 to 1 against the bubble in both themes; hers is 3.2 and 4.2. How much is left cannot
be seen. Change: night `#6A9DB1` (3.1), day `#3C7684` (3.2).

**A18. "Разговор окончен" leaves by itself after 2.5 s.** People, `people/b-call.js:126`.
The length and the cost are shown there once. Change: 5 s, and stay while touched.

**A19. Delete touches the row above it.** Systems, `kit/kit.css:156`. In the chat menu, the
message menu and `people/person?in-room` the red row has no gap; the kit's own menu has
8 px (`kit.css:413`). Change (tried): `.row + .row.danger { margin-top: 8px; }`.

**A20. A focus ring cut off.** You, `you/a.css:8`, `:20`. On the profile card the ring
loses three sides; on the two А buttons, the top. Change: `.you-me:focus-visible,
.you-size .ib:focus-visible { outline-offset: -2px; }`.

**A21. "Loading" looks like "empty" outdoors.** Systems, `kit/kit.css:212`. The grey
shapes differ from the page by 1.17 by day and 1.21 by night; under glare the list page
is blank. Change (tried): `.sk { background: var(--pressed); }`, 1.39 and 1.44.

## Seen, and not sent as findings

- The phone's Back leaves the prototype, and a recording is lost without a word when
  you go back. I saw both; they are W1 and W6 in `review-walk.md`.
- Empty fields and plain buttons differ from the page by 1.17 to 1 only. Indoors the
  words carry them. It is the direction's own rule, and T8 in `review-taste.md` is about it.
- The tab bar has no name in the accessibility tree. There is only one.
- `people/create-channel` at 1.5 shows the end of a long link cut inside the field; it scrolls.
- `arrival/name` and `arrival/invite` offline at 1.5: the heading slides under the banner
  because the field takes focus. One flick brings it back.
- `people/add?refused` at 1.5: the foot is 254 of 568 high. All of it can be read.
- Previews with file names in the chat list, search and archive are still cut at the end;
  Systems lists this as not done.

## Numbers

Contrast, night then day. Text needs 4.5, icons and switches 3.

| Pair | Night | Day |
| --- | --- | --- |
| Second words on the page | 6.2 | 7.9 |
| Grey icons on the page | 6.2 | 5.0 |
| Accent on the page | 8.1 | 4.5 |
| Red on the page | 4.8 | 5.5 |
| Saffron on the page | 9.2 | 3.5 |
| Switch, off | 3.8 | 3.9 |
| Second words in my bubble | 5.8 | 6.5 |
| Disabled words on a button | 4.0 | 3.6 |

With glare added: second words 1.36 at night, 1.98 by day; first words 2.04 and 2.14. So
in the sun the night theme keeps its names and loses its times, previews and hints.
`docs/BRAND.md:40` says the opposite; `systems-brief.md:712` agrees with this.

## The code tried for A5, A6 and A11

In `kit/runtime.js`:

```diff
@@ -100,6 +100,7 @@
     const base = overlayDef ? parse(overlayDef.over ?? TAB_ROOTS.chats) : entry;
     const baseDef = screens.get(base.id);
     const old = host.querySelector(':scope > .page:not(.leaving)');
+    const held = motion === 'none' && returnTo === null ? keyOf(document.activeElement) : null;
     const next = page(base);
     host.dataset.tabbar = baseDef?.tab ? 'on' : 'off';
     host.querySelectorAll(':scope > .scrim, :scope > .overlay').forEach((n) => n.remove());
@@ -117,11 +118,27 @@
     if (bar) bar.outerHTML = S.kit.tabbar ? S.kit.tabbar(context(entry), baseDef?.tab) : '';
     if (overlayDef) openOverlay(entry);
     else if (state.overlay) openOverlay(state.overlay);
-    if (motion !== 'none') focusIn(next);
+    if (motion !== 'none') { returnTo = null; focusIn(next); } else if (held) refocus(held);
     host.dispatchEvent(new CustomEvent('painted', { bubbles: true, detail: entry }));
   }
 
   let returnTo = null;
+  // A repaint makes new elements, so the place is kept by what the control is, not by the element.
+  const mark = (n) => JSON.stringify([n.tagName, { ...n.dataset }, n.name ?? '', n.type === 'radio' ? n.value : '', n.getAttribute('aria-label') ?? '', n.closest('[data-msg]')?.dataset.msg ?? '']);
+  const keyOf = (n) => {
+    const host = root();
+    if (!n || n === document.body || !host.contains(n)) return null;
+    const like = [...host.querySelectorAll('*')].filter((x) => x.tagName === n.tagName && mark(x) === mark(n));
+    return { mark: mark(n), tag: n.tagName, at: like.indexOf(n) };
+  };
+  const refocus = (key) => {
+    const host = root();
+    const layer = host.querySelector(':scope > .overlay') ?? host;
+    const like = [...layer.querySelectorAll(key.tag)].filter((x) => mark(x) === key.mark);
+    const to = like[Math.min(key.at, like.length - 1)] ?? layer.querySelector(':scope > .page') ?? layer;
+    if (to.tabIndex < 0) to.tabIndex = -1;
+    to.focus({ preventScroll: true });
+  };
   const focusIn = (el) => { const f = el.querySelector('[autofocus]') ?? el; if (f === el) el.tabIndex = -1; f.focus({ preventScroll: true }); };
 
   /** `entering` only when a person opened it, so a repaint does not slide it up again. */
@@ -132,8 +149,10 @@
     const scrim = document.createElement('div');
     scrim.className = 'scrim'; scrim.dataset.close = '';
     const el = page(entry, 'overlay'); el.classList.remove('page');
-    el.setAttribute('role', 'dialog');
-    if (entering) { scrim.classList.add('enter'); el.classList.add('enter'); returnTo = document.activeElement; }
+    el.setAttribute('role', 'dialog'); el.setAttribute('aria-modal', 'true');
+    const name = el.querySelector('h2'); if (name) { name.id = 'layer-name'; el.setAttribute('aria-labelledby', name.id); }
+    host.querySelectorAll(':scope > .page, :scope > .tabbar').forEach((n) => { n.inert = true; });
+    if (entering) { scrim.classList.add('enter'); el.classList.add('enter'); returnTo ??= keyOf(document.activeElement); }
     host.append(scrim, el);
     if (entering) host.dispatchEvent(new CustomEvent('covered', { bubbles: true })); // the kit's snack steps aside
     if (entering && def) focusIn(el);
@@ -144,12 +163,12 @@
     state.overlay = null;
     if (['sheet', 'dialog'].includes(screens.get(top().id)?.kind)) stack().pop();
     paint('none');
-    if (returnTo?.isConnected) returnTo.focus({ preventScroll: true });
+    if (returnTo) refocus(returnTo);
     returnTo = null;
   }
   document.addEventListener('keydown', (e) => {
     if (e.key !== 'Escape' || e.defaultPrevented) return;
-    if (state.overlay) closeOverlay(); else if (stack().length > 1) back();
+    if (state.overlay) closeOverlay(); else if (stack().length > 1) back(); else mayLeave();
   });
 
   function go(ref) {
@@ -163,9 +182,11 @@
     stack().push(entry);
     paint('push');
   }
+  const mayLeave = () => root().querySelector(':scope > .page:not(.leaving)').dispatchEvent(new CustomEvent('leaving', { cancelable: true }));
   function back() {
     state.solo = null;
     if (state.overlay) { closeOverlay(); return; }
+    if (!mayLeave()) return;
     if (stack().length > 1) { stack().pop(); paint('pop'); }
     else if (!['chats', 'arrival'].includes(state.tab)) selectTab('chats');
   }
```

And in `conversations/a-list.js`, first line inside `if (picked) {`:

```js
el.addEventListener('leaving', (e) => { e.preventDefault(); endPicking(c); redraw(); });
```
