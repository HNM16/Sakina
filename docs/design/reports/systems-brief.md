# Design systems brief

For the kit builder. Written by the Design Systems manager, 26 December 2026.
You own `docs/design/app/kit/tokens.css`, `kit/kit.css`, `kit/kit.js` and
`screens/systems/`. You do not edit `runtime.js`, `stage.*`, `icons.js`,
`index.html` or `data/world.js`; section 10 lists what I have asked the director
to change there.

`systems-reference.png`, beside this file, is a rough mock of most of what
follows in both themes, made to check the numbers. Match its colour, weight and
spacing. Where the picture and the text disagree, the text wins.

Every ratio below was computed with the WCAG formula, none estimated.

## 0. Four things that decide the rest

1. **Night and day do different jobs.** Night is for the bed and the bus. Day is
   for a building site at noon. The "in shade" columns model that: a 450-nit
   phone, 10,000 lux on the glass (standing in shade beside direct sun), 4.5%
   reflected. Even black on white falls to about 4:1 there. Under that model the
   old day time-stamps came to 2.7 and night ones come to 1.9. So in day: white
   where people read, words two steps darker than `mountain`, dark words on a
   light "mine" bubble, and no meaning carried by a pale tint alone.
2. **Firuza has three meanings** (main action, unread, on). So read ticks are not
   firuza, the active tab is not firuza, links are not firuza, author names are
   not firuza. If you reach for it a fourth time, use `--ink`.
3. **Shape says what a thing is, tone says where it is, type says what matters.**
   Nothing is outlined except a focused field.
4. **Nothing pretends.** No drag handle on a sheet that cannot be dragged, no
   waveform we did not measure, no grey "delivered" tick we cannot know.

## 1. Tokens

*Changed after review: night `--mine` `#0E4E64`, `--mine-in` `#1A5A72`, `--mine-track` `#528499`. The reasons are in `systems-notes.md`. `kit/tokens.css` is the live copy; this block is the first draft.*

Paste this as `kit/tokens.css`. It is the only file with colour in it: `kit.css`
and `kit.js` use the variables, and drawn pictures use `--pic-*`.

```css
#phone[data-theme=night] {
  color-scheme: dark;
  --ground: #0A1220; --bar: #111B2C; --raised: #18243A;
  --pressed: #22314B; --chat: #0A1220; --paper: #111B2C;
  --menu: #22314B; --menu-pressed: #2E405F; --ink: #E7EDF7;
  --ink-2: #8496B3; --ink-off: #6F82A1; --mountain: #8496B3;
  --accent: #32BBC8; --on-accent: #0A1220; --accent-pressed: #68CFD9;
  --accent-ink: #32BBC8; --saffron: #E3AC55; --loss: #D25A54;
  --loss-ink: #EC8A83; --mine: #0D5061; --mine-ink-2: #B3D3DC;
  --mine-in: #185C6D; --mine-track: #4E8494; --theirs: #18243A;
  --theirs-ink-2: #8FA0BC; --theirs-in: #22314B; --theirs-track: #5E7192;
  --field: #18243A; --field-bar: #18243A; --badge-quiet: #2B3C59;
  --on-badge-quiet: #C6D1E2; --switch-off: #5E7192; --snack: #22314B;
  --on-snack: #E7EDF7; --snack-action: #5CCBD6;
  --glaze-cobalt: #2151A1; --glaze-cobalt-ink: #EDF6FF;
  --glaze-firuza: #1B687C; --glaze-firuza-ink: #E7F9FF;
  --glaze-ochre: #DBA84A; --glaze-ochre-ink: #251800;
  --glaze-pomegranate: #942F41; --glaze-pomegranate-ink: #FFF0F1;
  --glaze-pistachio: #C4D29B; --glaze-pistachio-ink: #181D04;
  --glaze-clay: #BF7A5F; --glaze-clay-ink: #2C1309;
  --scrim: rgba(3, 7, 14, .66);
  --shadow-menu: 0 6px 20px rgba(0, 0, 0, .55);
  --shadow-sheet: 0 -4px 24px rgba(0, 0, 0, .45);
}
#phone[data-theme=day] {
  color-scheme: light;
  --ground: #F4F7FB; --bar: #E7EDF5; --raised: #DEE6F0;
  --pressed: #C9D5E3; --chat: #D8E2ED; --paper: #FFFFFF;
  --menu: #FFFFFF; --menu-pressed: #E7EDF5; --ink: #0C1524;
  --ink-2: #3E4E67; --ink-off: #66778F; --mountain: #5A6C88;
  --accent: #127D87; --on-accent: #FFFFFF; --accent-pressed: #0B626B;
  --accent-ink: #0B626B; --saffron: #B07A1E; --loss: #B23B36;
  --loss-ink: #A02F2B; --mine: #9DD6E0; --mine-ink-2: #23454E;
  --mine-in: #86C7D3; --mine-track: #4F8D9B; --theirs: #FFFFFF;
  --theirs-ink-2: #3E4E67; --theirs-in: #E7EDF5; --theirs-track: #6B7D99;
  --field: #DEE6F0; --field-bar: #FFFFFF; --badge-quiet: #C3D0DF;
  --on-badge-quiet: #2F3E56; --switch-off: #6B7D99; --snack: #18243A;
  --on-snack: #E7EDF7; --snack-action: #5CCBD6;
  --glaze-cobalt: #2151A1; --glaze-cobalt-ink: #EDF6FF;
  --glaze-firuza: #8ACED9; --glaze-firuza-ink: #002025;
  --glaze-ochre: #DEA63D; --glaze-ochre-ink: #251800;
  --glaze-pomegranate: #942F41; --glaze-pomegranate-ink: #FFF0F1;
  --glaze-pistachio: #CADE9C; --glaze-pistachio-ink: #171E04;
  --glaze-clay: #BF7A5F; --glaze-clay-ink: #2C1309;
  --scrim: rgba(12, 21, 36, .46);
  --shadow-menu: 0 6px 20px rgba(12, 21, 36, .22);
  --shadow-sheet: 0 -4px 24px rgba(12, 21, 36, .16);
}
#phone {
  /* same in both themes */
  --viewer: #000000; --on-viewer: #FFFFFF;
  --chip: #0A1220; --on-chip: #E7EDF7;
  --pic-1: #2B3F63; --pic-2: #E4DCCB; --pic-3: #D79A45; --pic-4: #E9BE74;
  --pic-5: #BF8234; --pic-6: #D9A85C; --pic-7: #9A6224;
  --pic-land: #D9DED6; --pic-water: #9CCFDA; --pic-road: #FFFFFF; --pic-mark: #B23B36;

  --s1: 4px; --s2: 8px; --s3: 12px; --s4: 16px; --s5: 24px; --s6: 40px;
  --gutter: 16px;
  --r-bubble: 18px; --r-tail: 6px; --r-control: 14px; --r-sheet: 22px; --r-room: 30%;
  --bar-h: 56px; --tabbar-h: 60px;
  --inset-top: env(safe-area-inset-top, 0px); --inset-bottom: env(safe-area-inset-bottom, 0px);
  --ts: 1;
  --quick: .12s; --base: .18s; --travel: .26s; --light: .32s; --breath: .9s; --turn: 1.84s;
  --settle: cubic-bezier(.215, .61, .355, 1);
}
#phone[data-platform=ios] { --inset-bottom: max(34px, env(safe-area-inset-bottom, 0px)); }
@media (max-width: 343px) { #phone { --gutter: 12px; } }
```

What each is for, where the name does not say it:

| Token | Use |
| --- | --- |
| `ground` | behind lists, forms, settings |
| `bar` | chat header, composer, tab bar |
| `raised` | fields, tonal buttons, pressed rows |
| `pressed` | a raised thing while a finger is on it |
| `chat` | behind messages. In day it is a full step darker than the list, so a white bubble shows without a border |
| `paper` / `menu` | sheets and dialogs / menus |
| `mountain` | icons that are not active. In day, never words |
| `ink-2` | second-rank words: previews, times, hints, placeholders |
| `accent-ink` | firuza when it is words. In day it is one step deeper than `accent`, which is 4.54 on the ground: a pass in a lab, not at a bus stop |
| `loss` / `loss-ink` | pomegranate as an icon / as words |

**What changed from the shipping theme, and why.**

- *Mine, night:* `#14504A` to **`#0D5061`**. The old value measured a colour
  difference of 6 from WhatsApp's `#005C4B` (CIEDE2000, where about 2 is just
  visible). The new one is 17 from WhatsApp and 12 from Telegram's `#2B5278`.
- *Mine, day:* `#D2EEE9` to **`#9DD6E0`**. The old one was mint and 1.14:1 on the
  ground. The new one is turquoise, sits darker than the ground while theirs sits
  lighter, and carries dark words at 11.4:1.
- *Theirs, day:* still white. The ground under it changed: 1.07 to 1.31:1. No
  border needed, so do not add one.
- *Text button and FAB:* Material generated their colours. Now: a plain button is
  `ink` on `raised`; the FAB is `accent` with `on-accent`.
- Brand `firuza`, `night`, `saffron`, `pomegranate` and `mountain` are unchanged.
  `ink-2` day, `accent-ink` day and `loss-ink` are deeper or lighter steps of
  them, added for words. **PROPOSAL** for the owner.

### Contrast

Words need 4.5. Everything passes in both themes.

| Words | Night | in shade | Day | in shade |
| --- | --- | --- | --- | --- |
| `ink` on `ground` | 15.94 | 3.58 | 17.02 | 3.82 |
| `ink` on `bar` | 14.67 | 3.53 | 15.53 | 3.56 |
| `ink` on `raised` | 13.20 | 3.46 | 14.53 | 3.38 |
| `ink` on `pressed` | 11.10 | 3.33 | 12.29 | 2.99 |
| `ink` on `paper` | 14.67 | 3.53 | 18.29 | 4.05 |
| `ink` on `menu` | 11.10 | 3.33 | 18.29 | 4.05 |
| `loss-ink` on `menu` | 5.30 | 1.99 | 7.15 | 3.18 |
| `ink` on `mine` | 7.64 | 3.01 | 11.43 | 2.84 |
| `ink` on `mine-in` | 6.40 | 2.85 | 9.69 | 2.53 |
| `ink` on `theirs` | 13.20 | 3.46 | 18.29 | 4.05 |
| `ink` on `theirs-in` | 11.10 | 3.33 | 15.53 | 3.56 |
| `ink-2` on `ground` | 6.24 | 1.91 | 7.85 | 3.17 |
| `ink-2` on `bar` | 5.75 | 1.88 | 7.16 | 2.95 |
| `ink-2` on `raised` | 5.17 | 1.84 | 6.70 | 2.81 |
| `ink-2` on `paper` | 5.75 | 1.88 | 8.43 | 3.36 |
| `ink-2` on `chat` | 6.24 | 1.91 | 6.43 | 2.72 |
| `mine-ink-2` on `mine` | 5.68 | 2.42 | 6.46 | 2.50 |
| `mine-ink-2` on `mine-in` | 4.75 | 2.28 | 5.47 | 2.23 |
| `theirs-ink-2` on `theirs` | 5.86 | 1.98 | 8.43 | 3.36 |
| `theirs-ink-2` on `theirs-in` | 4.92 | 1.91 | 7.16 | 2.95 |
| `accent-ink` on `ground` | 8.10 | 2.23 | 6.57 | 2.99 |
| `accent-ink` on `bar` | 7.46 | 2.19 | 6.00 | 2.78 |
| `accent-ink` on `raised` | 6.71 | 2.15 | 5.61 | 2.64 |
| `accent-ink` on `paper` | 7.46 | 2.19 | 7.06 | 3.16 |
| `accent-ink` on `chat` | 8.10 | 2.23 | 5.39 | 2.56 |
| `on-accent` on `accent` | 8.10 | 2.23 | 4.87 | 2.73 |
| `on-accent` on `accent-pressed` | 10.28 | 2.60 | 7.06 | 3.16 |
| `loss-ink` on `ground` | 7.61 | 2.14 | 6.66 | 3.00 |
| `loss-ink` on `raised` | 6.31 | 2.07 | 5.68 | 2.66 |
| `loss-ink` on `paper` | 7.01 | 2.11 | 7.15 | 3.18 |
| `loss-ink` on `chat` | 7.61 | 2.14 | 5.46 | 2.58 |
| `on-badge-quiet` on `badge-quiet` | 7.19 | 2.62 | 6.90 | 2.57 |
| `on-snack` on `snack` | 11.10 | 3.33 | 13.20 | 3.46 |
| `snack-action` on `snack` | 6.82 | 2.34 | 8.11 | 2.43 |

Not words: 3 needed for icons and controls. Disabled is exempt but stays readable,
and the unplayed part of my own voice track is exempt because the length is written under it.

| Icons, tracks, disabled | Night | in shade | Day | in shade |
| --- | --- | --- | --- | --- |
| `mountain` on `ground` | 6.24 | 1.91 | 4.97 | 2.68 |
| `mountain` on `bar` | 5.75 | 1.88 | 4.53 | 2.49 |
| `accent` on `ground` | 8.10 | 2.23 | 4.54 | 2.57 |
| `accent` on `bar` | 7.46 | 2.19 | 4.14 | 2.40 |
| `accent` on `field` | 6.71 | 2.15 | 3.87 | 2.28 |
| `loss` on `ground` | 4.76 | 1.65 | 5.47 | 2.79 |
| `loss` on `chat` | 4.76 | 1.65 | 4.49 | 2.39 |
| `saffron` on `ground` | 9.19 | 2.41 | 3.46 | 2.26 |
| `switch-off` on `ground` | 3.80 | 1.48 | 3.89 | 2.40 |
| `switch-off` on `paper` | 3.49 | 1.46 | 4.18 | 2.54 |
| `switch-off` on `theirs` | 3.15 | 1.43 | 4.18 | 2.54 |
| `mine-track` on `mine` | 2.16 | 1.35 | 2.34 | 1.68 |
| `ink-off` on `raised` | 3.98 | 1.60 | 3.63 | 2.21 |
| `ink-off` on `ground` | 4.81 | 1.66 | 4.25 | 2.50 |

`loss` on a day chat is an icon only; words there use `loss-ink`. `saffron` in
day is an icon only, always. Surfaces next to each other have no minimum, because
position and shape also separate them, but these are the values to hold:

| Surfaces | Night | in shade | Day | in shade |
| --- | --- | --- | --- | --- |
| `bar` on `ground` | 1.09 | 1.01 | 1.10 | 1.07 |
| `raised` on `ground` | 1.21 | 1.04 | 1.17 | 1.13 |
| `raised` on `paper` | 1.11 | 1.02 | 1.26 | 1.20 |
| `pressed` on `raised` | 1.19 | 1.04 | 1.18 | 1.13 |
| `theirs` on `chat` | 1.21 | 1.04 | 1.31 | 1.23 |
| `mine` on `chat` | 2.09 | 1.19 | 1.22 | 1.16 |
| `mine` on `theirs` | 1.73 | 1.15 | 1.60 | 1.43 |
| `field-bar` on `bar` | 1.11 | 1.02 | 1.18 | 1.14 |
| `theirs-in` on `theirs` | 1.19 | 1.04 | 1.18 | 1.14 |
| `mine-in` on `mine` | 1.19 | 1.06 | 1.18 | 1.12 |

## 2. The six glazes

| Glaze | Night ground / initial | Ratio | On night ground | Day ground / initial | Ratio | On day ground |
| --- | --- | --- | --- | --- | --- | --- |
| cobalt | `#2151A1` / `#EDF6FF` | 6.98 | 2.46 | `#2151A1` / `#EDF6FF` | 6.98 | 7.09 |
| firuza | `#1B687C` / `#E7F9FF` | 5.84 | 2.96 | `#8ACED9` / `#002025` | 9.66 | 1.64 |
| ochre | `#DBA84A` / `#251800` | 8.03 | 8.67 | `#DEA63D` / `#251800` | 7.96 | 2.03 |
| pomegranate | `#942F41` / `#FFF0F1` | 6.92 | 2.45 | `#942F41` / `#FFF0F1` | 6.92 | 7.13 |
| pistachio | `#C4D29B` / `#181D04` | 10.72 | 11.64 | `#CADE9C` / `#171E04` | 11.80 | 1.35 |
| clay | `#BF7A5F` / `#2C1309` | 5.12 | 5.50 | `#BF7A5F` / `#2C1309` | 5.12 | 3.17 |

They are a potter's six, not a rainbow: two deep (cobalt, pomegranate), two pale
(ochre, pistachio), clay between, and firuza, which flips. Firuza is deep at
night and pale by day so it is always far from that theme's accent (colour
difference 27 at night, over 25 in day), and it never carries a white number the way
a badge does. Pomegranate is wine, hue 14, not the warning red.

Colour blindness: with protanopia and deuteranopia simulated (Machado 2009, full
severity) the closest pair is firuza and cobalt at night, 11.3, then ochre and
pistachio, 12.1; both stay visibly different because their lightness differs. For
these readers clay and the pomegranate *icon* colour look alike at night. That is
acceptable: one is a 48px disc with a letter, the other a 16px icon with words
beside it. The letter and the name always say who it is. Colour is only faster.

**From id to glaze.** Stable for ever, same on every device, no server field:

```js
const GLAZES = ['cobalt', 'firuza', 'ochre', 'pomegranate', 'pistachio', 'clay'];
const glaze = (id) => {
  let h = 0x811c9dc5;                                   // FNV-1a, 32 bit
  for (const b of new TextEncoder().encode('427:' + id)) { h ^= b; h = Math.imul(h, 0x01000193) >>> 0; }
  return GLAZES[(h >>> 8) % 6];
};
```

Even over 60,000 random UUIDs (16.4 to 16.9% each). The salt `427:` is picked so
the six relatives in «Оила» get six different colours and no neighbours in the
chat list match. It must never change after launch. Do not use Dart's
`hashCode` for this later: it is not guaranteed stable.

Expected: ocha clay, zarina ochre, bobo pistachio, farrukh pomegranate, madina
cobalt, jamshed firuza, umed firuza, oila cobalt, brigada clay, mahalla firuza.

## 3. Type

IBM Plex Sans. Measured on the bundled files, per 1000 units: Й reaches 938 up,
Ӣ Ӯ 891, the tails on қ ҳ ҷ 156 down (capitals), р у ф 203 down. So lines need at
least 1.14 before ф over Й touches; every class below leaves 3px or more (2 at the
smallest, which is always a single line).

| Class | Size / line | Weight | For |
| --- | --- | --- | --- |
| `.t-large` | 28 / 36 | 600 | title of a tab root, sign-in title |
| `.t-code` | 28 / 36 | 500, tabular, spacing .08em | one-time code, a call's running time |
| `.t-title` | 20 / 26 | 600 | page title, sheet and dialog title, empty title, name on a profile |
| `.t-row` | 16 / 22 | 600 | row title, chat header name, every button |
| `.t-body` | 16 / 22 | 400 | messages, field text, settings row title, explanations |
| `.t-label` | 14 / 20 | 600 | section title, field label, author in a group, reply author |
| `.t-sub` | 14 / 20 | 400 | preview, subtitle, hint, system line |
| `.t-num` | 12 / 16 | 500, tabular | time, count, size, duration |
| `.t-tab` | 12 / 16 | 500, 600 when active | tab labels, the sample chip |

Five sizes, three weights. Nothing else exists. Names in lists are 600 and
settings titles are 400: in a list you search for a name, in settings you read.
Sizes are `calc(28px * var(--ts))` and so on, line heights unitless, so the
appearance screen can really change text size (`--ts` 1, 1.15, 1.3).

Helpers: `.one` one line with ellipsis, `.two` two lines clamped, `.ink-2`,
`.loss-ink`, `.accent-ink`. On `#phone`: `overflow-wrap: anywhere`,
`-webkit-tap-highlight-color: transparent`, `text-size-adjust: 100%`. `hyphens:
auto` on `.t-body` outside bubbles. Titles and buttons wrap to two lines; they are
never cut. No letter-spacing except `.t-code`, no italics, no capitals.

## 4. Shape, space, touch

- **Corners.** Bubble 18 with the one bottom corner on the sender's side at 6.
  Fields, buttons, FAB, menu, snackbar, dialog 14. Sheet 22 at the top. Room picture 30%.
  Badge and switch fully round. Inside a bubble, 18 minus the inset: photo
  inset 4, corner 14; reply inset 6, corner 12. Rows, headers, bars: none.
- **Space.** 4, 8, 12, 16, 24, 40. Gutter 16, or 12 below 344 wide. 2 between bubbles
  from one person, 10 between people. 24 above a section, never a line.
- **Row minimums.** Chat 72, person 64, one line with a picture or icon 56,
  settings 52. They are `min-height`; with large text or a long Tajik title a row grows.
- **Pictures.** 48 in lists, 40 in headers and member lists, 32 beside a group message, 96 on a profile.
- **Touch.** Every control's own box is 48 by 48 (44 allowed inside bubbles and
  the composer). The visible icon is 24. The checker measures the element's box,
  so make the box big and the drawing small; do not use an overflowing `::before`.
- **Elevation.** `--shadow-menu` and `--shadow-sheet`. Nothing else has a shadow,
  the FAB and snackbar included.

### Pressed, focused, disabled: one rule for the whole kit

| State | What happens |
| --- | --- |
| Pressed | Tone changes on the frame the finger lands, and fades back over `--quick`. Rows on `ground` or `paper` go `raised`; raised things go `pressed`; filled goes `accent-pressed`; bubbles go `*-in`; menu items go `menu-pressed`; bare icon buttons get a 40px round of `raised`. No ripple, no shrinking, no opacity. Nothing moves |
| Focused by keyboard | `outline: 2px solid var(--ink); outline-offset: 2px` on `:focus-visible` (rows and tabs: offset -2px). Ink, because it shows on every ground including firuza |
| Focused field | `box-shadow: inset 0 0 0 2px var(--accent)`, caret `accent`. Inset so nothing shifts by a pixel |
| Disabled | `raised` ground, `ink-off` words, `disabled` or `aria-disabled=true`, no `data-*` action. Never by opacity: in sun a faded button is a missing button. The reason is written next to it, or the control is not shown |
| Hover | none; this is a phone |

`:active` needs `document.addEventListener('touchstart', () => {}, { passive: true })` on iOS Safari. Add it.

## 5. How the kit works

- Every function is `Sakina.kit.name({...}) => string`, has defaults for
  everything, reads language, theme and platform from `Sakina.state`, and works
  when called with `{}` (the checker calls `render` without parameters).
- **Text arguments are escaped by the component** (`title`, `sub`, `label`,
  `text`, `name`). Arguments called `lead`, `trail`, `children`, `foot`, `header`
  are HTML from other kit calls and are not escaped.
- **Rows that go somewhere are `<a class="row" href="#id" data-go="id">`, not
  `<button>`.** The checker rightly fails a button whose label is cut, and a chat
  preview has to be cut. Rows that *do* something are `<button data-act>` and their text wraps.
- **Never put a control inside a `data-go`.** If a row has its own trailing
  button, the row is a `div` holding an `<a class="row-main">` and the button side by side.
- **Actions.** `kit.on(el, { retry(event, target) {} })` binds clicks on
  `[data-act=retry]` inside `el` and stops the event there, so the runtime does
  not also navigate. The kit itself handles `toggle`, `play`, `download`,
  `clear` and `undo` everywhere. A `data-act` nobody handles must
  `console.error`, so a dead button is noticed.
- **Switches keep their value** in `Sakina.prefs[name]` across repaints, and fire
  `sakina:pref` on `document` with `{ name, value }`.
- `.page` gets `background: var(--ground)`, a column layout, and, when
  `#phone[data-tabbar=on]`, `bottom: calc(var(--tabbar-h) + var(--inset-bottom))`.
- **`tabbar()` must always return a `<nav class="tabbar">`**, with `hidden` when
  there is no active tab. The runtime replaces the element it finds; return an
  empty string once and the bar never comes back.

## 6. Components

For each: signature, look, states, then what the ordinary machine-made version
looks like and how ours differs. If yours drifts towards the first, stop.

### Frame

**`icon(name, { fill = false, size = 24, label })`**
`<svg viewBox="0 -960 960 960" fill="currentColor">` from `Sakina.icons`. With
`label`: `role="img"` and `aria-label`; without: `aria-hidden="true"`. Unknown
name: `Sakina.missing.add('icon:'+name)`. Outline by default; filled only means
selected, or media play, pause, send, pin, failed.
*Ordinary:* an icon in a tinted circle beside everything. *Ours:* bare, in ink or
mountain, and only where it is faster to read than the word.

**`iconButton({ icon, label, go, act, back, close, fill, tone = 'ink' })`**
48 by 48, no ground at rest. `label` is required and becomes `aria-label`.

**`page({ header, children, foot, ground = 'list', fab })`**
Header, then `<main class="body">` which is the only thing that scrolls, then
`foot`. `ground: 'chat'` paints the body `chat`, the header and foot `bar`. With
`fab`, the body gets 88 of space at the end so the last row is never under it.

**`header({ title, subtitle, back, actions = [], large, lead, go })`**
56 high plus `--inset-top`. `actions`: `[{ icon, label, go, act, only: 'ios' }]`,
two at most, the rest go in a menu. Title is an `<h1>`.
Android: back `arrow_back`, title from the start. iOS: `arrow_back_ios_new`,
title centred with `grid-template-columns: 1fr auto 1fr` and 48 minimum each side.
With `lead` (a picture) both platforms align to the start, because a picture
belongs beside its name; name `.t-row`, subtitle `.t-sub ink-2`; the whole middle
is one link if `go`. `large` is for the four tab roots: `.t-large` on the same
line as the actions, 64 high, no centring. Never a line under it; on a list it is
the ground itself.
A long title wraps to two lines and the header grows. A person's name in `lead`
form takes one line with an ellipsis (it is their text, not ours).
*Ordinary:* a 120px hero title, a blurred bar with a hairline, three icons in
circles. *Ours:* one line, so the first chat starts 64px from the top, which on a
568px phone is most of an extra conversation.

**`tabbar(c, active)`** called by the runtime.
60 high plus `--inset-bottom`, ground `bar`, four equal `<button data-tab>`:
`chat_bubble`, `call`, `explore`, `account_circle`. Active: filled icon, label
600, both `ink`, `aria-current="page"`. Others: outline, 500, `ink-2`. Badge at the icon's upper right with a
2px ring of `bar`. The number is **conversations waiting, not messages**, and
leaves out muted ones: with the sample data it says 2 (Оча, Бригада), not 17. Two
is something you can finish. No badge when it is 0 or `c.state === 'empty'`.
*Ordinary:* a floating pill, or a tinted capsule behind the active icon. *Ours:*
the only colour in the bar is the thing you have not read.

**`fab({ icon = 'edit', label, go, act })`**
Android only; returns `''` on iOS, where the same action goes in `header` with
`only: 'ios'`. 56 by 56, corner 14, `accent`, 16 from the edges, no shadow.
*Ordinary:* a round button with a glow. *Ours:* it has the corner of a button because it is one; round is for people.

### People

**`avatar(entity, { size = 48 })`**
Reads `kind`: `person` round, `group` and `channel` 30% corner, `saved` round with
`bookmark` filled in `ink` on `raised` (not a glaze, not firuza). One initial, the
first letter of the name, weight 500, `font-size` 42% of the size. Name starts
with a mark or digit: first letter found, else the first character. Deleted
account: `person_off` in `mountain` on `raised`. `aria-hidden`; the name is
always beside it. No ring, no online dot: "в сети" is written under the name.
*Ordinary:* two initials on a purple gradient, or one grey circle for everybody,
with a green dot. *Ours:* six glazes, and round or square already tells you
whether one person or thirty will read it.

**`seen(person)`** and **`clock(person)`** return text, so every department says
it the same way. `seen`: "в сети", "в сети 5 мин назад". Never "был(а)": we do
not know. `clock`: `''` when the offset is 0, else "там 15:07" (`world.now` plus
`offset`). Not "у неё", for the same reason. Subtitle: `[seen, clock].filter(Boolean).join(', ')`.

**`when(v)`** turns `yesterday`, `mon`, `sun` and the rest into words and passes
`13:06` and `12.12` through. **`size('240 КБ')`** gives `240 KB` in English, with a
no-break space in all three.

### Lists

**`row({ lead, title, sub, who, pre, meta, trail, go, act, unread, muted, strong = !!lead, disabled, danger })`**
`[lead] 12 [title … meta / sub … trail]`. Title one line in links, wrapping in
buttons and settings. `who` prints "Фаррух: " in `ink` before the preview.
`pre: { icon, tone }` is a 16px icon before the preview (`error` filled in
`loss`, `mic`, `photo`, `description`, ticks in `ink-2`). `meta` is `.t-num`,
right, on the title's baseline. `trail` is a badge, a pin or a switch.
Unread: the preview goes from `ink-2` to `ink`, as well as the badge, because in
sun the badge's colour is the first thing to go. Pinned: `keep` filled, 16px,
`saffron`. Muted: `notifications_off` 16px `mountain` after the title. `danger`:
title `loss-ink`. iOS only: `chevron_right` 20px `mountain` on a settings row with `go`.
*Ordinary:* each row a rounded card with a border, an icon in a circle and a
chevron. *Ours:* nothing but picture, name, last words and time, with 24px of air instead of dividers.

**`section({ title, foot, children })`**
24 above. Title `.t-label ink-2`, sentence case, gutter-aligned, 8 below it. Foot
`.t-sub ink-2`, 8 above. No container.
*Ordinary:* `NOTIFICATIONS` in tiny grey capitals over a white rounded card.
*Ours:* a quiet word and space.

**`switchRow({ name, title, sub, on, set, disabled })`**, **`radioRow({ name, value, title, sub, on, set })`**, **`checkRow({ name, value, lead, title, sub, on })`**
All are `<label class="row">` around a real `<input>`, so the whole row toggles,
the keyboard works and a screen reader needs no help. Put
`role="switch" data-act="toggle"` on the switch input (the checker looks for it).
Give the input `appearance: none`; never `display: none`.
- *Switch:* 52 by 32. Off: track `switch-off`, knob `ground`. On: track `accent`,
  knob `on-accent`. Android: knob 16 when off, 24 when on. iOS: knob 28 always.
  Knob travels over `--quick`. So on and off differ in place, size and tone, not only colour.
- *Radio:* a `check` in `accent-ink` at the end of the chosen row, nothing on the
  others, title 600 when chosen. `set: 'theme=day'` becomes `data-set` on the input.
- *Check:* a 24px box, corner 6, at the end. Off: 2px inset `switch-off`. On: `accent` with `check` in `on-accent`.
*Ordinary:* a tiny switch in a card, an outlined radio in every row. *Ours:* the row is the control.

**`badge(count, { muted })`** 20 high, `min-width` 20, padding 0 6, `.t-num` at 600.
`accent` and `on-accent`; muted `badge-quiet`. Over 999: `999+`. 0: `''`.
*Ordinary:* red. *Ours:* unread is not an emergency, and pomegranate is only for loss.

**`skeleton({ rows = 7, kind = 'chat' | 'person' | 'bubbles' })`**
Flat `raised` shapes where the real ones will be: 48 circle, two bars 12 and 10
high, corner 4. Widths from a fixed list, title 52 38 61 44 57 35 48%, second line
78 64 84 71 58 80 66%. The group breathes together: opacity .55 to 1,
`--breath`, `ease-in-out`, alternate. Reduced motion: still, at .7. `aria-busy`, one hidden label.
*Ordinary:* a grey gradient sliding across. *Ours:* НАФАС. Light crossing a
surface already means "delivered" here.

### Forms

**`field({ kind = 'text', name, label, value, placeholder, hint, error, prefix, inputmode, autocomplete, maxlength, disabled })`**
Label `.t-label ink-2` above, always visible, never floating. Box 52, corner 14,
`field`, padding 0 14, text `.t-body`. `prefix` ("@", "+992") in `ink-2`. Hint under it, `.t-sub ink-2`.
Error: inset 2px `loss`, and the hint is *replaced* by what happened and what to
do, `loss-ink`, with `aria-invalid` and `aria-describedby`. Disabled: `ink-off`.
- `code`: **one** input, not six boxes. `.t-code`, six digits, `maxlength="6"`,
  `inputmode="numeric"`, `autocomplete="one-time-code"`, `pattern="\d{6}"`.
- `search`: 48, no label (placeholder plus `aria-label`), `search` icon in front,
  `close` button (`data-act="clear"`) only when there is text.
- `area`: grows from 3 to 6 lines.
*Ordinary:* an outlined box with a floating label, and six little squares that
break pasting. *Ours:* a tone, a label that stays, and a code you can paste.

**`button({ label, kind = 'plain', go, act, set, back, close, disabled, busy, fit })`**
Min 48, padding 12 20, corner 14, `.t-row`, full width unless `fit`. Wraps to two lines, never cut.
- `filled`: `accent` / `on-accent`. One per screen, or none.
- `plain`: `ink` on `raised`. Clearly a button, clearly second.
- `danger`: `loss-ink` on `raised`. Never a filled red button; the word does it.
- `busy`: same colours, label changes to what is happening ("Отправляем код") and
  breathes, `aria-busy`, ignores taps. No spinner.
- No icons in buttons, no arrows.
*Ordinary:* gradient pill, arrow on the right, an outlined twin beside it. *Ours:* full-width verbs, stacked, sized on the Tajik.

### Messages

**`bubble({ id, mine, chain = 'only', author, picture, reply, photo, voice, file, text, time, state, edited })`**
Assembles the pieces below. `chain`: `only | first | mid | last`; author on `first`
and `only`, picture (32, bottom-aligned, in a 40 column) on `last` and `only`,
both only in groups and only for others. Author is `.t-label ink`, not coloured.
Padding 7 12; max width 78% (86% below 375); width from content. `data-msg="id"`.
Failed: the bubble keeps its colour; under it, right-aligned, a 44-high button
"Не отправлено. **Повторить**" (`loss-ink`, then `ink` 600), `data-act="retry"`.
Pending: only the clock and time breathe, and only while online. Offline nothing
is being tried, so nothing moves.
*Ordinary:* a gradient bubble with a cartoon tail and coloured names. *Ours:* two
flat tones and one tight corner. Yours is darker than the ground in day, theirs is lighter.

**The time sits in the last line.** `stamp({ time, state, edited })` is absolutely
placed at right 12, bottom 6, and an invisible copy of it at the end of the text
reserves the room, so it drops to its own line only when it must:

```html
<div class="text t-body">Пулро бегоҳ мефиристам<span class="stamp ghost" aria-hidden="true">13:05 …</span></div>
<span class="stamp t-num">13:05 <svg…></span>
```

`.ghost` is `visibility: hidden; display: inline-flex; padding-left: 8px`.
**Ticks**, 16px, `mine-ink-2`: `sending` → `schedule`, `sent` → `check`, `read` →
`done_all`, `failed` → `error` filled. `delivered` draws as `sent`: the protocol
has no such state. One tick or two is the difference, not colour. Each has a
spoken label. When a message is accepted, call `kit.light(el)` once.

**`quote({ author, text, icon, go })`** Inset block, corner 12, `mine-in` or
`theirs-in`, padding 6 10. Author `.t-label`, one line of `.t-sub ink`.
*Ordinary:* a coloured bar down the left edge. *Ours:* a step of tone. The bar is banned.

**`photo({ size, w, h, alt, state = 'away', art, time })`** 260 wide, shape from
`w:h` held between 3:4 and 16:9, inset 4, corner 14; `alt` always.
- `away`: flat `*-in` tile the exact shape of the photo, in the middle
  `arrow_downward` 22 and the size in `.t-row` 500, `ink`. The whole tile is the
  button: "Скачать, 240 КБ".
- `loading`: tile breathes, text becomes "120 / 240 КБ", icon `close`.
- `here`: the picture. No caption: time on a `chip` tag, corner 6, solid.
- `failed`: `error`, "Не скачано", tap to try again.
Tapping `away` really runs loading, then here, then `light` once.
*Ordinary:* a blurred thumbnail under a frosted circle. *Ours:* the price first, in the largest type in the bubble.

**`voice({ seconds, size, state, played, progress })`** 256 wide. A 44 control,
corner 14, `*-in`: `play_arrow` or `pause`, filled. A 4px track: rest `*-track`, played `ink`.
Under it `.t-num`: length, then the size only while it is not on the phone
("0:42, 86 КБ"); time at the end. Not heard yet: an 8px `accent` dot after the
length (unread). Play moves the track in real time; one plays at once.
*Ordinary:* fifty random bars pretending to be sound. *Ours:* a line, until the
sender's phone measures a real one.

**`file({ name, size, state })`** Same frame: `arrow_downward` until it is here,
then `description` or `audio_file`. Name `.t-body` 500, two lines, cut in the
middle so the ending stays. Size only before.
*Ordinary:* a red PDF badge. *Ours:* what it is called and what it costs.

**`dayLine(text)`** `.t-num ink-2`, centred, 16 above, 8 below. **`unreadLine()`**
`.t-label accent-ink`, centred, 20 above, 8 below. **`systemLine(text)`** `.t-sub ink-2`, centred, max 280.
*Ordinary:* grey capsules and a full-width stripe. *Ours:* words on the ground.

**`composer({ value, reply, state = 'idle' | 'recording' | 'closed', seconds, note })`**
Ground `bar`, padding 8, `--inset-bottom` below. `attach_file` 44, field (`field-bar`,
corner 14, min 44, grows to 5 lines, real `<textarea>`), then `mic` 44 in `ink-2`.
With text the mic becomes a 44 `send` button, corner 14, `accent`: that is this
screen's one filled button. The swap is instant. `reply`: a `quote` above the
field with a `close`. `recording`: `mic` filled and breathing, time in `.t-row`
tabular, "Отмена", send. No red dot. `closed`: only `note`, `.t-sub`, centred.
*Ordinary:* a floating glass capsule with five icons. *Ours:* three things, and one of them is where you type.

### Over the page

**`sheet({ title, children, actions, close = true })`** Bottom, full width, `paper`,
22 top corners, `--shadow-sheet`, max height 88%. Title row 56: `.t-title` and a
`close` icon button at the end, on both platforms. `actions` stay put under the scroll. No grab handle: you cannot drag it.
**`dialog({ title, body, actions })`** Centred, 312 wide or the screen less 24 a
side, corner 14, `paper`, padding 24 20 16. Start-aligned. Title names the thing
("Удалить чат с Мадиной?"), body says what is lost. Buttons stacked full width,
the action first, "Отмена" last. Only for loss that cannot be undone; otherwise act and offer undo.
Style by the runtime's classes: `.overlay.kind-sheet`, `.overlay.kind-dialog`, `.scrim`.
Animate in only on `.overlay.enter` (sheet up over `--travel`, dialog fade over `--quick`).
*Ordinary:* a glass panel with a warning icon in a pink circle and two buttons squeezed side by side. *Ours:* a question and two verbs that fit in Tajik.

**`menu({ items })`** and **`openMenu(anchor, items, onPick)`** `items`: `{ icon, label, act, go, danger }`.
220 to 280 wide, corner 14, `menu`, `--shadow-menu`, items 48, icon 24 `ink`,
label `.t-body`. `danger` last, 8 of space above it, `loss-ink`. Opens beside the
anchor, kept inside the phone; closes on outside tap, Escape, scroll and `painted`. Focus goes in and comes back.
*Ordinary:* 13px text with dividers and a scale-up bounce. *Ours:* appears, finger-sized.

**`snackbar({ text, action })`** and **`snack({ text, undo })`** `snack` ground,
corner 14, 12 from the sides and above whatever is at the bottom. Text `.t-body`,
action `.t-row snack-action`, 48 high. Stays 6 seconds, `role="status"`; a new one replaces the old. `undo` runs the callback.
*Ordinary:* a green tick toast with a progress bar. *Ours:* what happened, and the way back.

### Waiting, nothing, offline

**`empty({ title, body, action })`** Starts at the gutter, 40 below the header,
aligned left like the rows it stands in for. `.t-title`, 8, `.t-body ink-2` (max
300 wide), 24, one `fit` button. No picture, no mark, no icon.
*Ordinary:* a grey illustration, centred, "Nothing here yet". *Ours:* says what will be here and who to call first.

**`banner({ icon = 'cloud_off', text, act, label })`** Under the header, `raised`,
min 40, icon 20, `.t-sub ink`. "Нет связи. Обновлено в 12:58". `role="status"`. Not red: being offline is Tuesday.
*Ordinary:* a red strip saying "No internet connection". *Ours:* tells you how old what you are reading is.

**`mark({ size = 56 })`** SVG 100 by 100, geometry from `theme.dart`: squares of
half-width 38, 26 (turned 45°), 17, stroke 5, round joins, corner 3, `accent`; core
16 wide turned 45°, corner 2, `saffron`. Refuse anything under 40: clamp and
`console.warn`. Sign-in, About, `working`. Nowhere else.
**`working({ label, size = 56 })`** ЧАРХ. The mark steps 45°, 110ms turn with
`--settle`, 120ms hold, eight steps, `--turn` in all, label under it, always
visible. Keyframes: at `n × 12.5%` the angle is `n × 45°`, at `n × 12.5% + 5.98%`
it is `(n+1) × 45°`. Reduced motion: still; the label says it.
*Ordinary:* a thin arc spinning. *Ours:* a skylight turning like a clock.

**`light(el)`** ТОБ. One flat `accent` band at 45°, 40% opacity, crosses `el` once
in `--light` and is removed. A solid skewed strip, not a gradient. Only when
something became true. Nothing under reduced motion.

## 7. Drawn photos

I drew two and they hold up, so they are in: `art: 'non'` (4:3, two rounds of
bread on a cloth) and `art: 'map'` (16:9, streets, the closed ones marked). Flat
shapes, no people, no landscape, no fake photography. Each carries a solid chip,
bottom left, 8 in: «Образец», «Намуна», "Sample". The default is still `away`.
Media grids use small `away` tiles, never repeats of these two.

```js
const dots = (cx, cy, r, n, s, off = 0) => Array.from({ length: n }, (_, i) =>
  `<circle cx="${(cx + r * Math.cos(2 * Math.PI * i / n + off)).toFixed(1)}" cy="${(cy + r * Math.sin(2 * Math.PI * i / n + off)).toFixed(1)}" r="${s.toFixed(1)}"/>`).join('');
const bread = (cx, cy, R, rim, face) =>
  `<circle cx="${cx}" cy="${cy}" r="${R}" fill="var(${rim})"/><circle cx="${cx}" cy="${cy}" r="${(R * .72).toFixed(1)}" fill="var(${face})"/>` +
  `<g fill="var(--pic-7)">${dots(cx, cy, 0, 1, R * .035)}${dots(cx, cy, R * .17, 6, R * .03)}${dots(cx, cy, R * .34, 12, R * .03, .13)}${dots(cx, cy, R * .56, 24, R * .024)}</g>`;
// both: preserveAspectRatio="xMidYMid slice"
non = `<svg viewBox="0 0 240 180"><rect width="240" height="180" fill="var(--pic-1)"/><path d="M0 132 240 96V182H0Z" fill="var(--pic-2)"/>${bread(200, 48, 58, '--pic-5', '--pic-6')}${bread(94, 98, 72, '--pic-3', '--pic-4')}</svg>`;
map = `<svg viewBox="0 0 320 180"><rect width="320" height="180" fill="var(--pic-land)"/>
<path d="M-10 150C60 118 110 176 190 140S290 96 340 112V190H-10Z" fill="var(--pic-water)"/>
<g fill="none" stroke="var(--pic-road)" stroke-linecap="round"><path d="M-10 62 330 30" stroke-width="13"/><path d="M52-10 74 132M128-10 146 140M206-10 220 128M274-10 286 96M-10 104 330 72" stroke-width="7"/></g>
<path d="M135 44 146 140M212 38 220 128M141 90 217 83" fill="none" stroke="var(--pic-mark)" stroke-width="7" stroke-linecap="round"/></svg>`;
```

## 8. Words in the kit

All through `Sakina.strings`, keys `kit.*`. The copy desk will read these.

| Key | ru | tg | en |
| --- | --- | --- | --- |
| tab.chats | Чаты | Сӯҳбатҳо | Chats |
| tab.calls | Звонки | Зангҳо | Calls |
| tab.explore | Обзор | Кашф | Explore |
| tab.profile | Профиль | Профил | Profile |
| unread_chats | Непрочитанных чатов: {n} | Сӯҳбатҳои нахонда: {n} | Unread chats: {n} |
| back / close / clear | Назад / Закрыть / Очистить | Бозгашт / Пӯшидан / Тоза кардан | Back / Close / Clear |
| cancel / undo / retry | Отмена / Отменить / Повторить | Бекор / Бекор кардан / Такрор | Cancel / Undo / Try again |
| search | Поиск | Ҷустуҷӯ | Search |
| saved | Избранное | Захирашуда | Saved messages |
| new_messages | Новые сообщения | Паёмҳои нав | New messages |
| message | Сообщение | Паём | Message |
| send / attach / record | Отправить / Прикрепить / Записать голосовое | Фиристодан / Замима кардан / Сабти овоз | Send / Attach / Record voice |
| play / pause | Слушать / Пауза | Гӯш кардан / Таваққуф | Play / Pause |
| download | Скачать, {size} | Боргирӣ, {size} | Download, {size} |
| not_downloaded | Не скачано | Боргирӣ нашуд | Not downloaded |
| not_sent | Не отправлено | Фиристода нашуд | Not sent |
| tick.sending / sent / read | Отправляется / Отправлено / Прочитано | Фиристода мешавад / Фиристода шуд / Хонда шуд | Sending / Sent / Read |
| offline_since | Нет связи. Обновлено в {time} | Алоқа нест. Навсозии охирин: {time} | No connection. Updated at {time} |
| loading | Загрузка | Боркунӣ | Loading |
| sample | Образец | Намуна | Sample |
| there | там {time} | он ҷо {time} | {time} there |
| seen.online | в сети | дар шабака | online |
| seen.min / hour | в сети {n} мин назад / {n} ч назад | {n} дақиқа пеш / {n} соат пеш | online {n} min ago / {n} h ago |
| seen.yesterday / week | в сети вчера / на этой неделе | дирӯз / ҳамин ҳафта | online yesterday / this week |
| today / yesterday | Сегодня / вчера | Имрӯз / дирӯз | Today / yesterday |
| mon to sun | пн вт ср чт пт сб вс | дш сш чш пш ҷм шб яш | Mon Tue Wed Thu Fri Sat Sun |

Where a cell holds several, make one key each.

## 9. The specimen

`screens/systems/specimen.js` (and `.css`), `dept: 'systems'`. The checker
photographs one 360 by 780 window per state and tiles them into
`sheet-night.png` and `sheet-day.png`: those two pictures are how the kit gets
judged. So **each state is one panel that fits 780 without scrolling**; split a
panel rather than let it run over. Sample people and messages from `world` only.

`systems/specimen`, states:

1. `colour`: every token as a swatch with its name; the three bubble tones on `chat`.
2. `type`: all nine classes, each set in «Ҷамшед Қодиров: ҳоҷатҳои рӯзғор, ғӯзапоя, Ӣ» on two lines, so tails and macrons meet.
3. `pictures`: six glazes at 48 round and square, sizes 32 40 48 96, saved, deleted.
4. `rows`: read, unread, muted unread, pinned and failed, voice, person with `clock`; one held pressed, one keyboard-focused (`.is-pressed`, `.is-focus` in the specimen only).
5. `settings`: two sections with switch on and off, radio, check, a value row, a danger row, a disabled row with its reason, a two-line Tajik title.
6. `controls`: every button in rest, pressed, focused, busy, disabled; badges 2, 14, 999+, muted.
7. `fields`: text empty, filled, focused, error; code half full; search with text; area.
8. `bubbles`: a group run (author, chain, picture), mine with each tick, failed with retry, reply, a one-word message, a long one, one whose time drops a line.
9. `media`: photo away, loading, here without caption; `map` with caption; voice unheard, playing, mine; file away and here.
10. `lines`: day, unread, system; composer idle, with text, with reply, recording, closed.
11. `waiting`: skeleton, banner, snackbar, `working`, `mark`.
12. `empty`: header, `empty` and nothing else.

Then real frames, so the runtime is tested too: `systems/list` (tab `chats`,
large header, the nine sample chats, FAB), `systems/chat` (ground `chat`, header
with picture, `ocha` messages, composer), `systems/sheet`, `systems/dialog`,
`systems/menu` (a full page with the menu open).

**Done means:** `node tools/design-lab/check.mjs systems --full` reports nothing
from the kit; every function above exists and runs with `{}`; both sheets have
been looked at next to `systems-reference.png`, at full size, not only as
thumbnails; reduced motion tried once; the switch, code field, menu, undo, photo
download and voice really work with a mouse and with a keyboard. Build in this
order, so other departments can start early: tokens and type, `page` `header`
`tabbar` `row` `avatar` `button`, then the specimen's first six panels, then the rest.

## 10. For the director

- `runtime.js`, `openOverlay`: add class `enter` when opened by `go()`, not on a
  repaint, or a sheet slides up again each time a radio inside it changes the
  theme. Also move focus into the overlay and back, and close on Escape.
- `world.js`: add `art: 'non'` and `art: 'map'` to the two sample photos; drop
  `delivered` from the state comment, the protocol has none.
- `BRAND.md` says dark "stays readable in mountain sun". The model above says the
  opposite for second-rank words (1.9 against 3.2). Theme should follow the phone
  by default, and the owner should see both outdoors.
- `layout.dart` drops pictures to 40 below 375 wide, which is every 360 phone,
  the most common kind here. 48 fits at 320. Worth changing when this becomes Flutter.
- Not verified: nobody has seen these colours on a real cheap phone, in sun or
  otherwise. The shade figures are a model with stated assumptions.
