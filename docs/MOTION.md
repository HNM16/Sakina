# Motion

> Everyone else moves things. We light them.

Live specimens, with a reduce-motion toggle:
[`docs/brand/motion.html`](brand/motion.html).

The tokens are in `apps/mobile/lib/src/motion.dart`, the widgets in
`apps/mobile/lib/src/ui/motion_primitives.dart`, and `pnpm test:motion` fails
the build if either is bypassed.

---

## Where this comes from

Every other messenger expresses change by *moving* something: Telegram springs,
iMessage inflates, Material slides a container. Our way of saying something
happened is to **light it**.

That is both the more distinctive choice and the quieter one, which is the first
time on this project those two have pointed the same way. A bubble that lights up
does not move; nothing reflows; the conversation stays still. An app named for
stillness should probably not bounce.

The idea came from the first mark, a skylight. The mark is another one since
[28 December 2026](decisions/2026-12-28-logo-and-opening.md), and the light stayed.
Only the mark itself moves, and only while something works.

## The three primitives

### ТОБ — the light pass

A single band of firuza crosses a surface at 45°, once, in 320ms, and is gone.

It fires when something becomes **true**: a message acked, a receipt read, an
upload finished, a channel joined. It replaces the tick popping in — the tick
still lands, because that is the part a screen reader and a stopped animation
can both carry, but the *arrival* is the light.

**Why this is not a shimmer, and why that matters.** A loading shimmer loops
while you wait, and the design-tells catalogue is right to call it a cliché used
as decoration. This is its semantic opposite: **it runs once, on success, and
never while waiting.** If it ever loops, it stops meaning "arrived" and we have
built the exact tell we were avoiding. That is the single rule most likely to be
broken by someone adding a flourish to a button, and it is the one worth
defending.

### НАФАС — the breath

The thing being waited on breathes: opacity 0.55 → 1.0 over 900ms, alternating.

A spinner is an object that is *not* the thing you care about, placed next to
the thing you care about, moving. Breathing lets the object in doubt say so
itself — one fewer element on screen, and nothing competing with the
conversation.

Alternating rather than looping, because a sawtooth snaps back to dim at the top
of every cycle and that snap is exactly the flashing this avoids.

Applies to a pending message, an upload in flight, and the skeleton blocks that
were already doing this before the language had a name for it.

### ЧАРХ — black and white change places

The black half of the mark runs down, the white one comes after it, and once they
have changed places the mark stands. **950 ms of pouring and 550 of standing**, and
then the same way back: 3 seconds for a round. While it pours the S gives a little:
it leans to the left and is 12% taller half way.

It is the mark at every stop, never a shape on the way to one. That is what makes
it read as deliberate rather than anxious.

Used only where there is no object to breathe: app-level loading, and a refresh
already in flight. Where there is one, use НАФАС. Under 32 pixels a plain ring
turns instead, an eighth at a time.

Pulling a list down fills the mark with ink under the finger. Full, it can be let
go, and pours for as long as the list is read.

### The opening

`apps/mobile/lib/src/ui/opening.dart`. The mark is on the screen from the first
frame, where the phone's own launch picture has it, and what is on the phone is
read behind it.

| When | What is seen |
| --- | --- |
| until the app is ready, **3 s** at the most | the mark, pouring |
| ready | the mark comes to rest in 110 ms, its halves go apart in 290, and the page is between them |
| not ready after 3 s | the same, and the page is the chat list with rows still to come and the word for loading |
| not ready after 10 s, or it failed | the mark at rest, a sentence, and a button that tries again |
| the first time on a phone | the halves fly to the mark's place beside the name, 560 ms, one 110 after the other |

A tap goes through to the page as soon as it is there. With reduced motion the
mark stands still and the pages change at once.

## Where each one goes

| Moment | Primitive |
| --- | --- |
| Message acked by the server | ТОБ |
| Read receipt arrives | ТОБ |
| Upload finished | ТОБ |
| Message pending | НАФАС |
| Upload in flight | НАФАС |
| Skeleton loading | НАФАС |
| Refresh working | ЧАРХ |
| Opening the app | ЧАРХ, and then its halves open the page |
| Navigating, sending, arriving | none of them — hero, lift and settle already cover it |

That last row is the important one. **Light is only ever for truth.** The moment
ТОБ is used for decoration — a flourish on a button, a sweep across a card
because the screen felt flat — it stops meaning "delivered" and the whole
vocabulary is worth nothing. Same discipline the palette already has: one
accent, and saffron only for rare warmth.

## Navigation is the fourth thing, and it is not ours

The three primitives are about *state*. Moving between screens is about
*place*, and it takes a different answer: not light, but Telegram's slide.
Live specimen, draggable: [`docs/brand/navigation.html`](brand/navigation.html).

![The chat transition sampled at five points](brand/nav-frames.png)

Opening a chat brings it the full width of the screen from the trailing edge
in **320ms** (`SakinaMotion.long`), while the list it covers moves a third as
far — that ratio is the whole reason being covered reads as depth rather than
as sideways. Going back reverses it, and a drag from the leading 20px takes the
route over from the controller and hands it back on release.

`SakinaPageTransitions` delegates the lot to Flutter's
`CupertinoPageTransitionsBuilder`, on **every** platform. The slide is
arithmetic; the gesture is not, and the gesture is the part people feel — it
runs linearly under the finger, settles by velocity or by position, and flies
the hero either way. That gesture was never iOS-only. Only the habit of
registering the builder on iOS was.

What stays ours is the gate, and it matters more than it sounds: Cupertino's
builder has no reduce-motion path, so registering it raw — which iOS and macOS
did until this was written — meant the platform whose users most often have the
setting on was the one platform ignoring it.

### Between sections the whole strip moves

*Designed, not built: this is in the prototype (`docs/design/app/kit/runtime.js`)
and waits for the port to Flutter.*

Chats, Calls, Explore and Profile lie side by side in the order of the tab bar.
Going from Chats to Profile moves the strip three screens, so Calls and Explore
pass by on the way: **280 ms** for one step, **340** for two, **400** for three,
on `cubic-bezier(.32, .08, .12, 1)`. The tab bar stands still. Another tap on the
way turns the strip from where it is, never from the start. Each section is found
where it was left, scroll included. Tapping the section you are in goes to the
top of its list. With reduced motion there is no strip, only the new section.

### Back follows the finger

*Designed, not built: this is in the prototype (`docs/design/app/kit/runtime.js`
and `kit.js`) and waits for the port to Flutter.* It is R1 of
[the first R&D round](decisions/2026-12-26-rnd-round-1.md).

Pull a page to the right and it goes with your thumb, with the page beneath
already in sight. After **10 px**, mostly sideways, it follows exactly. The page
beneath starts a third of the width to the left and arrives as the other leaves.

- **Letting go.** Past a third of the width it leaves, or when the finger was
  faster than one width a second. The other way as fast, it stays, wherever it
  is. It leaves in **200 ms** for a whole width and at least 80; it returns in
  **320 ms** for a whole width and at least 120. All on
  `cubic-bezier(.2, .75, .2, 1)`, which has no overshoot.
- **One picture for everything.** Opening a page, Back by a button and Back
  under a finger are the same picture at different speeds. So Back, or a new
  drag, takes a page that is still opening from where it is.
- **The tab bar belongs to its page.** It goes left with the list when a chat
  opens and comes back with it. It never lies over the chat and leaves no hole.
  Between two pages that both have it, it stands still.
- **The page beneath is dark until the last moment.** Black on black has no
  other edge, so it stays on slow phones too: 70% of black at night, 20% by day.
  It keeps most of its strength until the upper page is two thirds away. Fading
  evenly, it would pass by day through the very tone of the chat above it, and
  the edge would be gone half way.
- **A page with something of its own to close is asked first.** If it says no it
  slides back. Choosing chats is such a page: there is nothing beneath it, so it
  gives a third as much as the finger moves, and letting go ends the choice.
- **What keeps its own drag:** text fields, the composer and a recording,
  sliders, an open row, and a photo that has been made larger.
- **A new page takes no taps for 330 ms**, or the second tap of a double tap
  would press something on it. The same holds while a finger has the page.

On iPhone and Android it is the same movement. Android's own Back, by the button
or from the edge, closes the page and, where the phone has already slid it, we do
not slide it again. In the app the edge of the screen comes first. Starting
anywhere on the page waits for two days on a real phone, because in a chat it
lies next to the pull that answers a message.

### A sheet leaves the way it came

*Designed, not built: this is in the prototype (`docs/design/app/kit/runtime.js`,
`kit.js`, `kit.css`) and waits for the port to Flutter.* It is R7 of the same round.

A sheet rises in **260 ms** and goes back down in **200**, both on
`cubic-bezier(.215, .61, .355, 1)`, and the dark behind it comes and goes with
it. Only these two move.

- **Under a finger the dark follows.** The lower the sheet is pulled, the lighter
  the page. Let go early it returns; let go past 80 px, or flicked, it goes on
  from where the finger left it.
- **The page behind is up to date at once.** What slides away is a lifeless copy
  of the sheet, so what you chose is already done and already on the page. A page
  that would look the same is not touched at all. Then a sheet that a finger let
  go of slides away itself, and is closed when it is gone: making the copy would
  hold it still in the hand for a moment.
- **No tap reaches the page until the sheet is gone.** Without this a double tap
  on the cross pressed what lay behind it: a chat, a call button.
- **A sheet after a sheet keeps the dark.** Only the new one rises.
- **A button that opens another page leaves no copy.** Two movements at once
  would say two things.
- **Menus, questions and the undo bar stay as they are.** A question goes in one
  step, but its taps are held the same.

On iPhone and Android it is the same movement. In the app this is one sheet route
with two times and one gate, not a copy; the copy exists because the prototype
takes the sheet away at once. How the sheet looks, and its handle, belong to each platform.

### How pages are made ready and moved

*In the prototype (`docs/design/app/kit/runtime.js`).*

At 120 pictures a second there are 8.3 ms for each, and no page can be built in that. So no
page is built while another one moves.

- **Where Back leads is already there.** The page you left stays out of sight under the new
  one. If what it shows has changed, it is drawn again before you see it.
- **A page is built under the finger that opens it**, in pieces of about 4 ms. When the
  finger lifts, the rest is built at once. When it scrolls away, no more is made, and the
  list has waited for one piece at the most.
- **A long chat begins with its end.** Older messages are added while nothing moves.
- **What comes by itself waits:** a tick is drawn when no finger is down and nothing runs.
- **A clear layer takes the taps** while a page moves. The focus stays, and pages behind are
  hidden from screen readers and from Tab.

For whoever adds a screen: `keep: true` lets a page with a `mount` wait out of sight. A long
page gives `parts` beside `render`. Call `S.whenStill()` after changing what a page shows.
Work that can wait goes through `S.whenStill(job)`, and what came by itself through
`S.whenCalm(job)`. The limits are in [PERFORMANCE.md](PERFORMANCE.md#120-frames-a-second).

**For all of these:** the times, the distance and the dark are variables with names
(`--page-…`, `--sheet-…` in `kit.css`), so a platform tunes them and does not
build the movement a second time. None of it has been tried on a phone.

## Your message rises out of the field

*Designed, not built: this is in the prototype
(`docs/design/app/screens/conversations/b-chat.js`) and waits for the port to
Flutter.* It is R3 of [the first R&D round](decisions/2026-12-26-rnd-round-1.md).

What you send comes up from behind the field, and everything above it goes up
with it as one block, by the height of what is new. Once, in **200 ms**, on
`cubic-bezier(.215, .61, .355, 1)`, the prototype's settle curve. Nothing fades
or grows; this is the one exception to "the conversation stays still".

- **The same for everything you send from a chat:** words, voice, a photo, a
  file, an answer, ten lines. A photo or a file is sent from its own page, so
  the chat comes back first. After the night question the sheet goes first.
- **Nothing else moves.** What arrives appears; during the 200 ms it ends the
  rise at once and appears under it. Sending again, editing and forwarding move
  nothing, and the microphone and Send have no change-over.
- **Nothing waits for it.** The field empties at once and the keyboard stays. A
  second Send takes everything on from where it has got to.
- **No jump at the start.** Where the field or the quoted line shrinks in the
  same moment, the block starts where it was last seen, so it travels less than
  the new message is tall. The «new messages» line stays above the message it
  was first put above until you go back to the list, so everything above goes up
  by one distance.
- **«Уйдёт, когда появится связь» stands still.** It comes up with the first
  message that waits for the network or for morning. After that it is already at
  the field and stays there, and the next message comes up from behind it.
- **Not at the newest, nothing moves.** The chat goes to the newest in one step
  and your message is there. Running the screens in between past you would be a
  longer form of the jump this removes, and staying would hide your own message.
  "At the newest" allows 24 px, for a thumb that has barely moved the list.
- **It says nothing about delivery.** It happens with no network and for a
  message held until morning. ТОБ still passes once, when the server has it.

On iPhone and Android it is the same movement. The app today does something
else: in `chat_screen.dart` the new bubble fades and grows in (`EntranceFade`,
260 ms) and the list scrolls to it separately, after the send call has returned.
With the rebuild that becomes the above, still declared `ENTRANCE`, the
conversation is built from the bottom up, and a message that fails gives the
phone's own error touch, only while that chat is open. None of it has been tried
on a phone.

## What only one platform has

Designed, not built. The numbers live beside the design: `docs/design/app/kit/ios/` and
`docs/design/app/kit/android/`.

**iPhone.** Four things move that Android keeps still. All of them settle, none bounces.

- *The lens* under the active tab travels with the strip of sections, on the strip's own curve.
- *The bar makes room.* Reading on, the tab bar gets small; turning back, or reaching the top, it returns.
- *The big title* shrinks into the header as the list passes under it. It follows the scroll, not a clock.
- *A menu comes out of what was pressed*, and goes back into it.

**Android.** A held control tightens its corners, a switched-on one turns round. Pages and corners use
Google's standard spring with its end cut off, so nothing passes its place: brand rule 3 holds. Sheets
keep the times above. On a slow phone the corners change at once and only finished pictures move.

## Reduce motion

Every primitive has a path that removes it, not one that shortens it.
`pnpm test:motion` fails the build if an animation is added without one, and
checks that the gate returns exactly `Duration.zero`.

| | Fallback |
| --- | --- |
| ТОБ | Does not run. The tick simply appears — the information was never in the motion |
| НАФАС | A single dimmed opacity, so "waiting" stays legible with nothing moving |
| ЧАРХ | The mark stands still and a text label carries the state |
| Page transition | The route swaps with nothing moving. The edge still returns you — as a discrete fling, since a drag that follows your finger *is* the motion that was switched off |
| Back under a finger | Nothing follows. Letting go past a third, or a flick, changes the page at once |
| A sheet | It is there, and it is gone. Taps are still held for 330 ms, because a double tap is not a movement |
| Your message rising | It is there, the field is empty and the chat is at the newest |
| The iPhone tab bar making room | It is small or wide at once; nothing slides, and what is new in it fades in |

**Reduced motion is not reduced information.** Each fallback still says the same
thing; it just stops saying it with movement. A fallback that drops the meaning
along with the animation is a worse bug than the animation was.

## What this deliberately is not

- **Telegram's springs.** Elastic overshoot and bouncing bubbles. Ruled out by
  brand rule 3 before this document existed, and it is the most recognisable
  thing about their motion — borrowing it reads as imitation, not influence.
- **Particles and confetti.** Expensive on the target phone, loud by definition,
  and the opposite of an app named for stillness.
- **A sparkle on anything.** Tell A11: the universal shorthand for "AI feature",
  now pure noise. Our light is a straight band at a fixed angle — no star, no
  twinkle, no glow.
- **Looping shimmer as decoration.** The tell ТОБ is most likely to be mistaken
  for, which is why the once-on-success rule is stated twice in this document.
- **Randomised jitter.** Guardrail G17. Nothing here is randomised: the stepping
  angles are fixed, the stagger derives from row position, and the skeleton's
  varied widths come from a fixed pattern.
- **Smooth spinners.** Not wrong, just nobody's — and on a four-fold symmetric
  mark, not even legible.

## The honest part

None of this has been seen on a handset. The Dart analyzes clean now that the
environment has a Flutter SDK — `pnpm test:flutter` — but analysing is not
running: every value here was chosen by eye in a browser specimen, and no human
has watched a single one of them on a phone.

The numbers most likely to want adjusting on real hardware, in order: ТОБ's
320ms (probably wants to be slightly slower on a cheap screen), НАФАС's 0.55
floor (may be too dim on a bright day), and ЧАРХ's 120ms hold (the step may feel
mechanical rather than deliberate). All three are single constants in
`motion.dart`.
