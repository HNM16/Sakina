# Using the kit

Every function is described at the top of `docs/design/app/kit/kit.js`. To see all of
it, run `node tools/design-lab/check.mjs systems` and open the two contact sheets.
Where the brief and the code disagree, the code is right.

**Start here.** `render: (c) => c.kit.page({ header, children, foot, fab })`. Use
`ground: 'chat'` for anything with bubbles. Set `tab:` on the screen only for the
four roots. Bind buttons in `mount(el, c)` with `c.kit.on(el, { name() {} })`.

**Use these before drawing your own**

- Any person, group or channel page: `header({ back: true })`, then `identity()`. People and You share it, so the two match.
- Any presence or clock: `kit.seen(p)` and `kit.clock(p)`. Any date: `kit.when()`. Any file size: `kit.size()`.
- A settings value: `row({ title, meta: 'Русский', go })`. Choosing one of a few: `radioRow` in a `sheet`.
- Done and reversible: `snack({ text, undo })`. Gone for good: `dialog`, and then no undo.
- First load: `skeleton()`. Offline: `kit.header(…) + kit.banner()`. Nothing yet: `empty()`.

**Common mistakes**

1. Firuza on a link, a name, a tick or the active tab. It means main action, unread, or on. Otherwise use `--ink`.
2. Two filled buttons on a screen. The FAB, and Send once there is text, each count as one.
3. A hex or a `font-size` in your CSS. Use the tokens and the `.t-*` classes. The checker fails both.
4. A box or border around rows. `section()` gives 24px of air; that is the separator.
5. An icon before every settings row. `lead` is for pictures of people and rooms.
6. `--mountain` for words in day. It is for icons. Words are `--ink` or `--ink-2`.
7. `--ts` ignored. Text can grow to 1.3, so use `min-height`, never `height`, on anything with words.
8. Passing world text into `children`, `foot`, `lead` or `trail` without `c.esc()`. Those four take HTML.
9. `fab()` without the same action in the header as `only: 'ios'`. On iOS the FAB is not drawn.
10. In groups, forgetting `chain`. Without it every message repeats the name and picture.
11. Fading something to show it is disabled or busy. Pass `disabled` or `busy`; in sun a faded word is gone.
12. `light()` for decoration. It fires once, when something became true.

**Changed after review.** Night `mine` moved from hue 192 to 195. Under a rough
simulation of a phone's night filter the old one drifted towards green (173); the new one
drifts less (178, WhatsApp is 158). Times now share the baseline of the last
line. Quotes line up with the text around them. Text no longer fades while something loads.

**Not settled.** No one has seen these colours on a real cheap phone. Tajik `seen`
has no word for "online" («дирӯз, он ҷо 15:07»), so the copy desk should look at it.
