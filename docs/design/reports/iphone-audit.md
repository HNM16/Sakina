# iPhone: what is there, and what glass changes

26 December 2026, by the iPhone manager. The `design-tells` skill in AUDIT mode. The phone app's bucket is
*convention*, so integrity and temperature are judged, not the arrangement. What Apple says, with links:
[`platforms/apple-iphone.md`](../platforms/apple-iphone.md). Nothing in the app was changed for this report.

**What I ran.** `check.mjs all --quick --platform ios`: 66 screens, 228 states, no problems. 86 pictures of
today's iPhone look, night and day, all looked at. The skill's scanner: 3 candidates, one of them ours
(`blur(14px)` on a photo's own preview, justified). Then I built the idea in a copy outside the repository,
and took pictures of that, frame by frame where something moves. Nothing was seen on a real iPhone.

## Verdict

Today's iPhone look is the Android look with another Back arrow. The base under it is good and stays: one solid
button, black and white, round people and square rooms, the corner of a message, the strip between sections. What
an iPhone person misses is not a finish. It is four habits: content that runs under the bars, bars that make room,
a menu that comes out of the thing they pressed, and a page that follows the finger home.

## Findings

| # | Finding | Where | Cat. | Verdict | Why | Fix | Blast |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Content stops at the bars | `.hd`, `.tabbar`, `.foot`, every page | A | Default | Rows are cut by a hard line, twice, and 34 px under the tabs hold nothing | The page runs the whole height, the bars float | every page, `kit/ios` |
| 2 | Back does not follow the finger | `kit.js`, page dragged right | D | Integrity | The page stands still through the whole drag and jumps on release. Every iPhone app gives this for nothing, so its absence is felt before it is named | The page goes with the finger, the one behind is already there | `kit/ios` |
| 3 | The tab bar belongs to no page | `runtime.js` `paint` | D | Integrity | Opening a chat it is gone in frame 0. Going back it lies over the chat from frame 0 | It travels with its page | `kit/ios` |
| 4 | A menu far from what it is about | `row-menu`, `message-menu`, `attach` | A | Default | Three rows for a paperclip come as a sheet as wide as the screen, and the message being asked about is not shown | A menu out of the pressed thing, which is lifted | three sheets |
| 5 | A sheet leaves in one frame | `runtime.js` `closeOverlay` | D | Integrity | It rises in 260 ms and goes in none. Where it went is not told | It goes back where it came from | `kit/ios` |
| 6 | The pull on a sheet is a secret | `.sheet-head` | D | Integrity | The head can be pulled down and nothing says so | A grabber | sheets |
| 7 | A held control barely changes | `:active` rules | D | Integrity | One step of tone, under the thumb that covers it | A tone and a small growth that is seen around the finger | controls |
| 8 | The keyboard leaves a hole | `.composer`, `.foot` | D | Integrity | The 34 px for the home line stay under the field while the keyboard is up | 8 px when it is up | feet |
| 9 | The big title never moves | `.hd.large` | A | Default | 28 px of title over a list that has scrolled forty rows | It scrolls away and comes back small, in the middle | four sections |
| 10 | Bar buttons have no shape | `.hd .ib` | A | Default | Over a photo there would be nothing to press | One piece of glass for buttons that belong together | headers |
| 11 | The call is an empty page | `people/call` | A | Default | Two thirds are one flat tone, and it could be anybody's call | The person's own picture, softened, behind it | one screen |
| 12 | A photo in a box | `conversations/viewer` | A | Default | The picture stops at two black zones | It has the whole screen, the bars lie over it | one screen |
| 13 | "Is it on?" by brightness | switch | D | Integrity | A black knob on grey against a black knob on white | Left alone: the knob's place tells it on every iPhone. It widens while held | controls |
| 14 | A floating bar with a pill | tab bar, as planned | A | Justified | It is on the list of clichés. Here it is the system's own bar, asked for by the owner, on iPhone only | none, keep | |
| 15 | Glass and heavy blur | as planned | A | Justified | Tell A12 allows it where a surface floats over changing content. That is the only place it goes, and it is measured over the worst that can come under it | none, keep | |
| 16 | Telegram's arrangement | everywhere | B | Justified | Convention by strategy, `docs/UX.md` | none, keep | |
| 17 | Black and white | tokens | A | Justified | The owner's choice for now. All five sets were measured | none, keep | |

By category: A 9 (three of them justified), B 1 (justified), C 0, D 7 (one of them left alone). The three worth most: 2, 1, 4.

**For the owner to look at, not to decide first:** whether the call should wear the person's picture (11). It is the
one place where the look is richer than today and not only calmer.

## The idea

**The bars belong to the hand, the page belongs to the people.** Anything a finger works is one quiet pane near the
glass of the phone, and it answers: it makes room when you read, comes back when you turn, grows where you press. Anything
people wrote or sent is never glass, runs from edge to edge, and is only ever covered by something you asked for.

It still has to be Sakina and not a demonstration:

- One solid button on a screen, the same black or white as before. It is the only thing that is not see-through.
- Glass is dense: 70 to 92 parts of our own tone. You see that something is behind it, never what it says.
- Nothing bounces and nothing glints. Apple's glass shimmers under a finger. Ours does not, because in Sakina light
  means "it arrived" (`MOTION.md`, ТОБ), and settling without a bounce is brand rule 3.
- The lens under the chosen tab travels with the strip, through Calls and Explore, on the strip's own curve. Apple has
  the glass and the owner has the strip; this is where they meet.

## The contract

Everything below was built and measured. The files are in
`/tmp/claude-0/s/297607642732/scratchpad/iphone-tried/`, with pictures (`picture-*.png`). They are a start and not
the finished thing. If the folder is gone, this section is enough to write them again.

### The material: `10-material.css`, in full

```css
#phone[data-platform=ios] {
  --glass-tint: color-mix(in srgb, var(--menu) 80%, transparent);   /* bars, bar buttons, composer */
  --glass-thick: color-mix(in srgb, var(--menu) 92%, transparent);  /* menus */
  --glass-sheet: color-mix(in srgb, var(--paper) 88%, transparent); /* sheets, dialogs */
  --glass-filter: blur(18px) saturate(1.8);
  --glass-filter-thick: blur(30px) saturate(1.8);
  --glass-quiet: color-mix(in srgb, var(--ink) 84%, transparent);   /* the faintest words glass may carry; --ink-2 is too faint */
  --glass-fill: color-mix(in srgb, var(--ink) 10%, transparent);    /* ON glass: chosen tab, pressed button, cross, field */
  --glass-rim: inset 0 0 0 .5px color-mix(in srgb, var(--ink) 16%, transparent), inset 0 1px 0 color-mix(in srgb, var(--ink) 14%, transparent);
  --glass-shadow: 0 6px 20px color-mix(in srgb, var(--viewer) 40%, transparent);
  --glass-edge: 92%; --glass-edge-filter: blur(12px);               /* the ground thickening under a bar's own words */
  --glass-side: 16px; --glass-gap: 8px; --glass-r: 22px;
  --press: .12s; --lift: .26s; --glide: cubic-bezier(.32, .08, .12, 1);
}
#phone[data-platform=ios][data-theme=day] {
  --glass-tint: color-mix(in srgb, var(--menu) 70%, transparent);
  --glass-thick: color-mix(in srgb, var(--menu) 86%, transparent);
  --glass-fill: color-mix(in srgb, var(--ink) 8%, transparent);
  --glass-rim: inset 0 0 0 .5px color-mix(in srgb, var(--ink) 10%, transparent), inset 0 1px 0 var(--paper);
  --glass-shadow: 0 6px 20px color-mix(in srgb, var(--viewer) 14%, transparent), 0 1px 3px color-mix(in srgb, var(--viewer) 8%, transparent);
}
```

Solid (tint and thick `--menu`, sheet `--paper`, filters none, edge 100%): `prefers-reduced-transparency`, no support for
`backdrop-filter`, and `#phone[data-solid]`, because I could not confirm that Safari passes the setting on. More contrast:
all glass becomes `--ground`, quiet words `--ink`, and the rim a 1 px line of `--ink`.

Rules that hold everywhere:

- Glass is background + both filter lines (`-webkit-` too) + `box-shadow: var(--glass-rim), var(--glass-shadow)`.
- Never glass on glass. On glass there are only fills. Bar pieces that sit in one header are neighbours, not layers.
- `opacity`, `filter`, `mask`, `clip-path` on a parent cut its glass children off from the page behind. Move glass with
  `transform`; fade what is on it, not it.
- No `brightness()` in the filter. With `blur()` it draws an uneven gradient in Chrome, seen and isolated here.
- Pressed: `--glass-fill` over it and `scale(1.06)` for a control up to 48 px, `scale(1.02)` for a wider one, in `--press`.
  Let go in `--lift` on `--settle`. No overshoot. With reduced motion only the tone.
- 44 px is the smallest thing to press. 4.5 : 1 for words, 3 : 1 for icons and big words, over white and over black.

On a phone wider than 600 the kit widens `--gutter` on the page and the bar. `--glass-side` has to follow it there
(`max(16px, var(--gutter))`, set on `.page`, `.tabbar` and `.tabs-copy`, not on `#phone`). The tried files do not do this
yet: at 834 the bars run from edge to edge.

### The float: `11-float.*`

The page is the whole height. `11-float.js` measures what stands over and under the body and writes `--above`, `--foot`
and `--tabs` on the page; the body gets them as negative margins and as padding, so it scrolls under everything and
still starts and ends clear. `--under` on the header goes from 0 to 1 over the first 16 px of scrolling. `data-still` is on pages that
lay themselves out (`people/call`, `people/scan`). Under a bar's own words the ground thickens and blurs, and fades out
over 14 to 24 px. No line, no slab. Where every word of a header stands on glass (a chat, a person), it only fades
towards the clock, and the page is seen between the pieces, as it is between those of the composer.

`z` inside a page: body, 2 the bottom edge, 3 bars, 4 `.tabs-copy`. In the phone: 10 tab bar, 25 scrim, 26 lifted copy,
30 overlay, 40 menus, 45 snack.

### The tab bar: `12-tabbar.*`

A full-width box that takes no touches, 60 high plus the gap under it (`max(12px, inset-bottom - 10px)`), because
`placeSnack` in `kit.js` asks for its height. The glass is `::before`, the lens `::after`. `#phone[data-tabs=small]`
after 24 px of reading on, gone after 12 px back. All rules are written for `:is(.tabbar, .tabs-copy)`.

### Traps

1. `runtime.js` redraws the first `.tabbar` it finds in `#phone`. A copy must be called `.tabs-copy`.
2. A copy of a page must have the class `leaving`, or the runtime and the kit take it for the page.
3. `painted` comes on every redraw, and before the page's `mount()`. A page puts its scroll back after it, so the first
   scroll event after `painted` is not a finger.
4. The menus are sheets. `kit.openMenu` is used by no screen, only by the specimen.
5. `stage.css` and the screens' CSS come after `kit/ios`. A rule needs the weight of `#phone[data-platform=ios]` and
   often the same `[data-screen]` as the rule it answers.
6. `closeOverlay` redraws the page at once. Something that goes away slowly has to be a copy.
7. Other people work in `screens/` and `kit/` today: the offline words became longer, a sent message now rises out of the
   field, and from text size 1.3 the rows have another shape. Look at the page as it is now, not as it is in my pictures.

### What the measurement said

`look.mjs --glass` puts a white and then a black sheet behind the glass and reads each word and icon from the picture.
19 screens, night and day, over both, in all five colour sets (black and white, firuza, anor, zardolu, lojvard):
**everything passes.** The lowest per kind:

| | Night | Day |
| --- | --- | --- |
| Tab bar, header | 4.74 | 7.64 |
| Chat: header, field | 7.89 | 9.98 |
| Search field's hint | 4.95 | 4.24 (icon) |
| Menu: words | over 4.5 | over 4.5 |
| Menu: the red bin | 3.03 (icon) | 3.59 (icon) |
| Dialog: red words | 5.08 | 4.75 |
| Sheets | 6.13 | 4.87 |
| Call | 4.54 | 4.97 |

What failed on the way, so nobody tries it again: `--ink-2` on glass; quiet words at 80% (4.40); menus at 86% at night (red word
4.44, red bin 2.78); dialogs at 86% (4.34 to 4.42). The viewer is not measured yet: it is not built.

Seen frame by frame: the strip with the lens in step at 0, 60, 120, 200, 400 ms; a page pushed, dragged back and let go.
Seen only standing still: menus at their message, sheets, dialogs, the call. With the tried files `check.mjs all --quick --platform ios` finds no
problems, on the app as it was this morning and as it is now.

## Five people

| | Files in `kit/ios/` | Part |
| --- | --- | --- |
| 1 | `10-material.css` `11-float.*` `12-tabbar.*` `look.mjs` | the material, the page under its bars, the tab bar, the snack |
| 2 | `20-top.*` | headers, the big title, search, the two notices |
| 3 | `30-composer.css` `30-foot.css` `30-keyboard.js` `31-controls.css` | writing, buttons at the foot, the keyboard, switches |
| 4 | `40-over.*` | menus, sheets, dialogs, how they come and go |
| 5 | `50-pictures.*` `60-back.*` | the call, photo and video, the camera, Back under the finger |

They meet only in the contract. Number 1 puts the tried files 10, 11 and 12 in place first, unchanged, and only then
works on them. Nothing is asked of the shared kit.

## Left out, and why

- **Glass that turns light or dark with what is behind it.** Apple's small bars do. In a chat black and white messages
  alternate every 60 px, and it would flicker while reading. Ours is dense enough to be read over both.
- **Light bent at the rim.** Safari cannot do it in a page, and Flutter does not promise it.
- **Bounce, shimmer, a light under the finger.** Brand rule 3, and light has one meaning here.
- **Search as its own round button beside the tabs.** Apple offers it as one of two ways. It would move Search, and the
  arrangement stays. If the owner wants it, it is one package.
- **The three tones on Apple's new slider.** A page cannot read the slider. The app will get it by itself.
- **Apple's font and symbols.** Not ours to ship. IBM Plex Sans has ғ ӣ қ ӯ ҳ ҷ.
- **Fields inside a page.** They are content, and stay solid with their 14 px corner.
- **The app's icon in six looks, and the phone with side bars.** Not this week's question.
- **A real iPhone, Safari, VoiceOver.** There is none here. The first look has to be somebody's own phone.
