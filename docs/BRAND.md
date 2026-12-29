# Visual identity

**A quiet app so the conversation can be loud.**

Every messenger in this market shouts. Ours is named for tranquility —
سكينة / сукунат — and the whole system follows from taking that literally. Being
calm is not a mood board here; it is the one thing none of the competition is.

The rendered version of this document, with live swatches and both themes side
by side, is [`docs/brand/identity.html`](brand/identity.html).

![Sakina visual identity](brand/identity.png)

---

## The mark

Two letters С that hold each other, **one black and one white**. The edge between
them draws an S, so it is the first letter of the name for somebody who reads
Сакина and for somebody who reads Sakina. The owner chose it on
[28 December 2026](decisions/2026-12-28-logo-and-opening.md), for the icon and the
logo both. It took the place of the chorkhona, the stepped skylight, which could
not be read at the size of an icon.

- **Black is above and white below, always.** On a light page the white half is
  the page itself, on a dark one the black half is. A thin edge, 5 of 100, holds
  it together there.
- **The icon has no edge.** The phone cuts it in a shape of its own, and an edge
  would fit only one of them.
- **It is one colour and complete in it.** The status bar and the themed icons of
  Android keep only the shape.
- **From 32 pixels up** where it moves; under that a plain ring turns.
- **The name is never split**, by a line break, by the mark or by a movement. A
  part of it on its own reads badly in Russian. The mark stands before the name.

Implemented as `SakinaMark` in `apps/mobile/lib/src/theme.dart`, drawn on a
canvas rather than shipped as an asset. `node tools/android/make-icons.mjs` draws
every icon and launch picture of both phones from the same numbers.

Nobody has searched the registers for marks that are like it yet. That has to
happen before the app is in a shop.

## Colour

Dark first, and not for fashion. It is what a budget Android spends least
battery on, what stays readable in mountain sun, and what a word meaning
*stillness* actually looks like. Light is a complete, equally-designed swap, not
an inversion.

> **Black and white, for now.** The owner found turquoise too close to WhatsApp and
> chose black and white on 26 December 2026. The new values are in
> [`docs/design/app/kit/tokens.css`](design/app/kit/tokens.css) and in `theme.dart`.
> People's pictures, saffron and pomegranate keep their colour; everything else is
> ink on ground, and so is the mark.
>
> | | Dark | Light |
> | --- | --- | --- |
> | the ground | `#0C0C0C` | `#FBFBFB` |
> | bars | `#141414` | `#F0F0F0` |
> | the main colour | `#F2F2F3` | `#151517` |
> | your own message | `#DCDCDF` | `#1B1B1E` |
> | secondary text | `#959595` | `#4D4D4D` |
>
> Turquoise, pomegranate, apricot and lapis can still be tried in the prototype
> (`kit/palettes.css`). What follows describes the turquoise palette.

| | Role | Dark | Light |
| --- | --- | --- | --- |
| **Шаб** — night | the ground | `#0A1220` | `#F4F7FB` |
| **Сурфа** — surface | cards, bubbles | `#18243A` | `#FFFFFF` |
| **Фирӯза** — turquoise | the one accent | `#32BBC8` | `#127D87` |
| **Заъфарон** — saffron | rare warmth | `#E3AC55` | `#B07A1E` |
| **Анор** — pomegranate | only for loss | `#D25A54` | `#B23B36` |
| **Кӯҳ** — mountain | secondary text | `#8496B3` | `#5A6C88` |

Firuza is the glaze on Samanid tilework — the dynasty Tajik national identity is
built on. It is ours in a way a flag colour is not.

It sat at hue 174 until it was moved to 185, which is bluer and reads as
turquoise rather than as a green-leaning teal. That is closer to the source, not
further from it: the glaze on the Samanid and Timurid domes runs blue, and 174
was the compromise. Saturation and lightness went up a little with it. What it
is *not* is a claim that nobody else uses this colour — see
[`DESIGN-AUDIT.md`](DESIGN-AUDIT.md), where the absence of a clearance search is
an open finding.

### What was ruled out, and why

- **Telegram blue.** The incumbent's colour. Adopting it reads as imitation, and
  we are asking people to switch, not to squint.
- **WhatsApp green** — which is also the instinctive "Islamic green". WhatsApp is
  the most-used messenger in Tajikistan; it is the one colour guaranteed to be
  misread as a clone.
- **The flag palette.** A state messenger already launched here in 2025. Wearing
  the flag invites exactly the comparison we need to avoid — see
  [`COMPETITIVE-ANALYSIS.md`](COMPETITIVE-ANALYSIS.md).
- **Atlas/adras stripes as chrome.** The rainbow ikat silk is the most
  recognisable Tajik pattern there is, and completely unreadable behind text. It
  belongs in stickers, not the interface.

## Type

**Noto Sans**, because coverage is its entire reason for existing.

Tajik Cyrillic adds six characters that plain Russian fonts do not carry:

> **Ғ ғ · Ӣ ӣ · Қ қ · Ӯ ӯ · Ҳ ҳ · Ҷ ҷ**

Pick a face without them and the app falls back mid-word — the fastest possible
way to look foreign in the only language that matters. Every font candidate gets
tested on these first. Noto ships with Android, so there is nothing to download
on a metered connection.

Numbers are tabular: timestamps, unread counts and eventually payment amounts sit
in columns, and lining figures stop them shifting as they tick.

Sentence case everywhere. Tajik and Russian both read badly in ALL CAPS, and
shouting is off-brief.

## Five rules

1. **One accent.** It was firuza; for now it is ink itself. Saffron is for rare warmth — a Navruz
   greeting, a pinned chat. Pomegranate appears only when something is lost or
   destroyed. A screen with three accent colours has none.
2. **The chrome is quiet so the content can be loud.** Stickers, photos and voice
   notes carry the colour and the humour; the frame around them stays still.
   This is also why stickers are high on the roadmap — see
   [`GROWTH.md`](GROWTH.md).
3. **Motion settles, never bounces**, and the language it settles in is
   [`MOTION.md`](MOTION.md) — three primitives: our way of saying something
   happened is to light it rather than move it. The vocabulary is
   `apps/mobile/lib/src/motion.dart`: durations named for what they are for
   (`quick`, `base`, `travel`, `long`), decelerating curves, and no springs or
   overshoot anywhere. Calm and cheap happen to be the same setting here, which
   is not usually how it goes.

   Two rules that are enforced rather than hoped for, by `pnpm test:motion`:
   every animating file must reach the reduce-motion gate, and every duration
   must come from the vocabulary rather than being written at the call site.
   The gate returns exactly `Duration.zero` — shortening an animation is not
   the same as disabling it.

   Haptics are part of the same vocabulary and follow one rule: **they confirm,
   they never decorate.** Nothing vibrates for anything the user did not
   personally cause. A buzz for an incoming message is what notifications are
   for, and doubling it is how an app becomes the one that will not stop
   vibrating.
4. **Space instead of lines.** Separate groups with room, not dividers. Fewer
   strokes means less to render and less to look at.
5. **Tajik decides the layout, not English.** Tajik strings run roughly a third
   longer than their English equivalents. Every button is sized against the Tajik
   word first, or the UI breaks in the language it exists for.

## Where it lives

| | |
| --- | --- |
| `apps/mobile/lib/src/theme.dart` | The whole system: colours, `SakinaPalette`, both `ThemeData`s, and the mark |
| `tools/dev-client/index.html` | The same palette, so the browser client matches |
| `docs/brand/identity.html` | The rendered identity, both themes |
| `docs/brand/mark-check.png` | Whether the mark holds up — silhouette, size ramp, squint test |
| `docs/brand/marks.html` | Six candidate marks, live, with the motion each one implies |

Both images are generated: `pnpm brand:render` re-renders them, so the pages and
the pictures of the pages cannot drift apart.

Bubble colours are a named `ThemeExtension` rather than Material's
`primaryContainer`, deliberately: reading them off the generated scheme means
changing a seed colour would quietly restyle the conversation.

## Not yet decided

- **The app icon, and possibly the mark itself.** The audit found the current
  mark unreadable under 32 px, which is exactly launcher size. Six simpler
  candidates are drawn and animated in
  [`docs/brand/marks.html`](brand/marks.html) — open it, watch them, pick one or
  reject all six. Adaptive-icon masking is still separate work after that.
- **Sticker art direction.** This is where atlas stripes, pomegranates and Navruz
  belong, and it needs a Tajik illustrator rather than a spec.
- **A wordmark in Perso-Arabic script** (سكينة). Worth having for the diaspora and
  for anywhere the name appears alongside Persian or Arabic.
- **Whether light should be the default** for users outside the Pamirs. Dark is
  the design's home, but the choice is testable and should be tested.
