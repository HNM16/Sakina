# Arrival: the brief

From the manager of Arrival to A and B. The contract is the "Arrival" table in
[`SCREENS.md`](../SCREENS.md); this says how each of those screens is built, down
to the word. Every layout and every string below was tried in a throwaway build
at 320, 360 and 430, in three languages, both themes, and the checker was clean.
If something here does not work, say so. Do not improvise around it.

## Changed in review

Where this and the text below disagree, this wins.

- **Address** asks «На какую почту прислать код?». «Куда» invited a phone number, because every
  other messenger asks for one. Whoever types one anyway is told so (`error.phone`).
- **Code** has a state `expired` (type `333333`). A dead code, expired or wrong five times, stays
  readable on a closed field, the clock becomes the main text, and the button that follows is filled.
- **Invite** and **Name** have `offline`. The invite waits like the address does. The name does not
  wait: the phone keeps it, and he goes on to his chats.
- **Name**: the photo chosen here is the one in the profile. A file that will not open says so in its row.
- **First list** opens `people/new-chat?state=first` and `people/invite?state=app`. Without a state
  the second one opened the link of a group. Whoever he writes to is in this list when he comes back.
- **The sample world is made true for a new person.** `Sakina.arrival.begin()` takes away the old
  talk with the inviter, `comeBack()` returns it for someone who was here before.
- **Notifications** opens by itself after the first delivered message to a person, and not while the
  next one is being typed. It has two answers and no cross. It sets `prefs.notify`, the switch in
  `you/notifications`. No snack afterwards: it covered the first message they ever sent.
- **A small phone with the keyboard up** has 300px. Question, field and button share it, and
  `Sakina.arrival.keep()` holds the field in sight.

## Who is arriving

Nobody comes here because they found an app. Somebody they love asked them to.

- **Nekruz** does it standing up, in the sun, in a five-minute break, on a bad line.
- **His mother** has an email address only because Android made her get one, and does not know it by heart.
- **His sister Zarina** goes first, and then does it for the others on their phones.
- **His grandfather** will press what is big and clear, and stop at anything that is not.

So: one question per page, the first question answerable without reading, no
dead ends, and the first thing after signing in is a person, not an app.

## Start here

| File | Who | What |
| --- | --- | --- |
| `a-flow.js` `a-words.js` `b-words.js` | the manager | nobody retypes a word. Need a change? Tell me |
| `a.css` `b.css` | A and B | A adds to `a.css`, B to `b.css`. The first block of `a.css` is shared: B uses it, nobody changes it alone |
| `a-language.js` `a-address.js` `a-code.js` `a-invite.js` | A | one screen each |
| `b-name.js` `b-restoring.js` `b-first-list.js` `b-notifications.js` `b-ended.js` | B | one screen each |

`dept: 'arrival'` on every screen. `why:` is the Job line of the screen below, `needs:`
is its Needs line. Titles for the gallery are plain English: "Language", "Address", …

## The same on every page

**The skeleton.** Address, code, invite, name and ended are one layout, so the
question never moves as the pages go by:

```js
c.kit.page({
  header: c.kit.header({ back: true }),                       // no title: the question is the title
  children: `<div class="arrival-step"><h1 class="t-large">…</h1> … </div>`,
  foot: `<div class="arrival-foot">${c.kit.button({ … kind: 'filled' })}</div>`,
})
```

Everything is aligned to the left edge. Nothing is centred, nothing is in a box,
and nothing is there to decorate: the only icons are ones you can press.

**Focus.** `mount` focuses the input: `el.querySelector('input').focus({ preventScroll: true })`.
The keyboard is up from the first moment, because typing is the only thing to do.

**The button is always enabled.** Tapped too early, it says what is missing under
the field. A grey button explains nothing. Enter on the keyboard does the same as
the button (listen for `keydown`), and `input.enterKeyHint` is `'send'` on address,
`'go'` on invite, `'done'` on name.

**Never redraw the page while someone is typing.** The keyboard would drop. Change
only what changed: `Sakina.arrival.note(el, { error })`, `{ text }` or `{ text, busy: true }`
for the line under the field, and `el.querySelector('.arrival-foot').innerHTML = kit.button(…)`
for the button. Any typing clears an error and brings the hint back.

**While something is being sent** the words stay readable: `input.readOnly = true`,
never `disabled`, and the button is `busy` with what is happening ("Отправляем код").
No spinner, and no turning mark: the mark is on `arrival/language` and nowhere else.

**Timers** check `el.isConnected && !el.classList.contains('leaving')` before they act.
A person who pressed Back must not be thrown forward two seconds later.

**World text and typed text go through `c.esc()`** wherever they enter HTML. Our own strings too.

**Errors in the gallery.** The error states take `?error=`: `arrival/address?state=error&error=letters`.
The default is given on each screen. This lets the copy desk read every line without a server.

**Left out of all of it:** welcome pages, a list of features, "Welcome back",
flags, a progress bar or "step 2 of 4", password, passkey, QR sign-in, contacts
permission, a "remember me", a tick saying "I agree". There is no privacy text
to link to yet, and we do not write one.

## The way through

```
language ─> address ─> code ─┬─ new person ──────────────> name ─> first-list
   ^           ^             ├─ new, server wants an invite ─> invite ─> name ─> first-list?state=invited
   └── back ───┴── back ─────└─ known address ─> restoring ─> conversations/list
ended ─> address (filled in) ─> code ─> restoring
```

What to type in the prototype. The first line that fits wins. A builds this in `a-code.js`:

| Typed | What happens |
| --- | --- |
| `000000` | the code is wrong. The fifth time, the `wait` state |
| `333333` | the code has expired |
| `222222` | the server asks for an invite: `arrival/invite` |
| `111111`, or any code after the address `nekruz@example.com` | a returning person: `arrival/restoring` |
| any other six digits | a new person: `arrival/name` |

`Sakina.arrival` (in `a-flow.js`) holds what the pages must remember and two moves:

- `swap(c, ref)` goes forward and forgets the page being left. Use it when leaving
  code and invite: a used code is not a place to go back to. Back from name or
  invite is therefore address, with the address still in it.
- `land(tab, ...refs)` leaves sign-in for good, or enters it. Back never leads
  from the chats into a sign-in page.

Everything else is `c.go(…)` and `back: true`.

---

# A builds these

## `arrival/language`

**Job.** Pick a language without having to read one you do not know.
States: `default`.

**Top to bottom**

1. No header. Empty ground: the night, or the day. It is meant.
2. `kit.mark({ size: 120 })`, at the left edge.
3. `<h1 class="t-body">` `arrival.app_name`. Small and quiet; the languages are the words here.
4. Three rows, 72 high, full width: Русский, Тоҷикӣ, English, in that order, in the
   largest type we have. `kit.row({ title, act })` with `t-body` in the row's title class
   replaced by `t-large`. Wrapped in `<div class="arrival-langs" role="group" aria-label="…">`
   with `arrival.language.list`.

The markup is `.arrival-lang > .arrival-top + .arrival-langs`; the CSS is in `a.css`.

**Does.** One tap: `Sakina.set({ lang })`, then `c.go('arrival/address')`. No tick, no
Continue, no preselected row. Wrong one? The back arrow on the next page is a
picture, so it works in any language.

**iOS.** Nothing differs.

**Ordinary:** a centred logo, "Welcome", three outlined cards with flags and radio buttons, and Continue.
**Ours:** the three names are the page. Bottom of the screen, where the thumb is.

**Leave out:** a heading asking to choose (in which language?), flags, a note about
what the app is, the phone's language marked as "suggested", any movement of the mark.

## `arrival/address`

**Job.** Get one email address, typed correctly, from someone who may not know it by heart.
States: `default`, `error`, `sending`, `offline`.

**Top to bottom**

1. `kit.header({ back: true })`, to `arrival/language`.
2. `h1` `arrival.address.title`. Two lines in Tajik, one in Russian.
3. `kit.field({ name: 'email', label, placeholder, hint, inputmode: 'email', autocomplete: 'email', value: Sakina.arrival.email })`.
   The hint is `arrival.address.hint.android` or `.ios`, by `c.platform`. It answers
   mother's question, "what is my address?", with the one she surely has.
   In `mount`: `autocapitalize = 'none'`, `spellcheck = false`.
4. Foot: filled button `arrival.address.submit`, act `send`.

**Does.** `send` trims and checks, in this order:

| Typed | Line under the field |
| --- | --- |
| nothing | `arrival.address.error.empty` |
| any Cyrillic letter (`/[\u0400-\u04FF]/`) | `…error.letters`. The likeliest mistake of all here, and invisible: а and a look the same |
| no `@`, nothing before it, or no dot after it | `…error.format` |
| `…@mailinator.com` | `…error.refused`, as the server would |

Good: save it to `Sakina.arrival.email`, show the `sending` state in place for 900 ms,
then `c.go('arrival/code')`. If this address already got a code less than a minute
ago (`sentTo` and `until`), do not send again: go straight to the code page and
let its clock run on. Otherwise set `sentTo`, and `until = Date.now() + 60000`.

**States in the gallery.** `error`: value `nekruz@gmail`, `error.format`. `sending`: value
`nekruz@example.com`, button busy with `arrival.address.sending`. `offline`: the same
value, `kit.banner({ text: arrival.address.offline })` after the header, button busy
with `arrival.address.waiting`. It means he has already tapped, and it will go by
itself. Typing in the field there cancels the wait and brings the button back.

**iOS.** The hint names Apple. Header and bottom inset come from the kit.

**Ordinary:** "Sign in or create an account", email and password, and a row of Google and Apple buttons.
**Ours:** one question that says what is about to happen, and help with the one thing people get stuck on.

**Leave out:** the mark, the app's name, "we never share your email", a phone field
"coming soon". When phone sign-in comes it is a second button here, not a second flow.

## `arrival/code`

**Job.** Carry six digits from a letter to here, on a phone that shows one app at a time.
States: `default`, `again`, `wrong`, `wait`, `sending`, `offline`. (`again` is ours; it is in SCREENS.md.)

**Top to bottom**

1. `kit.header({ back: true })`.
2. `h1` `arrival.code.title`.
3. `<p class="t-body">` `arrival.code.sent`, and right under it the address, large enough to see a typo:
   `kit.row({ title: address, strong: true, trail: kit.iconButton({ icon: 'edit', label: arrival.code.change, back: true }) })`.
4. `kit.field({ kind: 'code', name: 'code', label: arrival.code.label, hint: arrival.code.hint })`.
5. `<div class="arrival-slot">`: one place with two contents. While the minute runs,
   `<p class="t-sub">` `arrival.code.wait` with `{time}` as `0:47`. When it ends, in the same
   place, `kit.button({ label: arrival.code.again, act: 'again' })`, plain.
6. No foot. No button to confirm: there is nothing to confirm.

**Does**

- **Six digits send themselves**, typed or pasted. Count digits yourself
  (`input.value.replace(/\D/g, '')`): the kit cleans the field after your listener runs.
  Then `readOnly`, `note(el, { text: arrival.code.checking, busy: true })`, 700 ms, and the table above.
- **Right:** `kit.light(el.querySelector('.field-box'))`, 320 ms, then `swap`. This is the one
  light in Arrival: something became true. With reduced motion go at once.
- **Wrong:** `note(el, { error: arrival.code.error.wrong })`, digits stay, `input.select()`.
  He can compare them with the letter, and the next digit he types replaces them all.
- **Fifth wrong:** the `wait` state, because the server will refuse this code from now on.
- **The clock** is counted from `Sakina.arrival.until`, not from when the page was drawn,
  so going back and forth does not restart it. `1:00`, `0:59`, never `0:60`.
- **`again`:** `until` a minute from now, field emptied and focused, the slot shows the
  clock again, and `note(el, { text: arrival.code.resent })`. On a slow line both letters
  arrive, and he will open the first one. That sentence is for him.
- **Pencil** and **back arrow** do the same: address, still filled in.

**States in the gallery.** When `Sakina.state.solo`, the address falls back to `nekruz@example.com`
and the clock starts at `0:47`. `again`: the clock is over. `wrong`: `000000`,
`error.wrong`. `sending`: `482913`, the checking line. `wait`: field empty and `disabled`,
`error.many`, the clock; when it ends the button is **filled**, since it is now the only
way on. Tapped, it does what `again` does and the field can be typed in again. `offline`: `482913` typed, `kit.banner({ text: arrival.code.offline })`, and it is
checked when the line is back.

**iOS.** `autocomplete="one-time-code"` is already in the kit: iPhones offer the code from Mail above the keyboard.

**Ordinary:** six small boxes, "Verify", and "Didn't receive the code? Resend" in blue.
**Ours:** one field that takes a paste, says where the letter went, and moves on by itself.

**Leave out:** six boxes, a Continue button, a snackbar saying "code sent", how many tries are left (the server does not tell us).

## `arrival/invite`

**Job.** Let in someone a friend has vouched for. Shown only when the server asks.
States: `default`, `error`.

**Top to bottom**

1. `kit.header({ back: true })`, to address.
2. `h1` `arrival.invite.title`, then `<p class="t-body">` `arrival.invite.body`: what this is and where to get one, in two sentences.
3. `kit.field({ name: 'invite', label: arrival.invite.label, hint: arrival.invite.hint, autocomplete: 'off' })` with the
   input's class `t-body` replaced by `t-code`, so it can be read back aloud. In `mount`: `autocapitalize = 'characters'`, `spellcheck = false`.
4. Foot: filled button `arrival.invite.submit`, act `join`.

**Does.** On every keystroke tidy the value: drop spaces and hyphens, capitals only,
and turn Cyrillic look-alikes into the Latin letters they were meant to be:
`АВЕКМНРСТУХ` to `ABEKMHPCTYX`. People type these from a voice message with the Russian
keyboard still on, and that should simply work. If a character is then not in
`ABCDEFGHJKMNPQRSTUVWXYZ23456789`, say `error.chars` at once. Keep the caret where it was.

`join`: nothing, `error.empty`. Fewer than eight, `error.short`. `AAAAAAAA`, `error.unknown`.
Anything else: button busy with `arrival.code.checking` for 700 ms, `Sakina.arrival.inviter = 'zarina'`,
`swap(c, 'arrival/name')`.

**State in the gallery.** `error`: `KH7PQ2MX`, `error.unknown`. Also `used`, `expired`, `short`, `chars`.

**iOS.** Nothing differs.

**Ordinary:** "Invite only" as a badge of honour, a waiting list, and an email to leave.
**Ours:** a door with a person behind it, and a field that forgives the wrong keyboard.

**Leave out:** a waiting list, "exclusive", sending itself at eight (longer codes may exist).

**Needs.** The server must hold a proven address while it waits for the invite. Today it
spends the email code first, so the invite arrives with a dead code. See the end.

---

# B builds these

## `arrival/name`

**Job.** Say what people should call you. The first thing here that is about them, not about us.
States: `default`, `filled`, `sending`.

**Top to bottom**

1. `kit.header({})`: empty, so the question stays at the same height. No back arrow: the account exists now, and the button is the way on.
2. `h1` `arrival.name.title`.
3. The picture, as one row: `kit.row({ lead, title: arrival.name.photo, sub: arrival.name.photo.later, act: 'photo' })`.
   `lead` is 72 across. While the name is empty: `<span class="av gone" style="--av:72px">` with `kit.icon('photo_camera', { size: 28 })`.
   From the first letter: `kit.avatar({ id: 'me', kind: 'person', name }, { size: 72 })`, redrawn as they type. This is
   how others will see them in a list, and it makes a missing photo look finished rather than missing.
4. `kit.field({ name: 'name', label, hint: arrival.name.hint, autocomplete: 'name', maxlength: 64 })`. In `mount`: `autocapitalize = 'words'`.
5. Foot: filled button `arrival.name.submit`, act `save`.

**Does**

- **`photo`** opens the phone's own picker: a hidden `<input type="file" accept="image/*">`.
  The chosen picture fills the circle for real (`URL.createObjectURL`, `<span class="av arrival-pic" style="--av:72px"><img alt="" src="…"></span>`).
  Then the title is `arrival.name.photo.other`, there is no `sub`, and `trail` is
  `kit.iconButton({ icon: 'close', label: arrival.name.photo.remove, act: 'unphoto' })`. Redraw only the row.
- **`save`** with nothing typed: `note(el, { error: arrival.name.error.empty })`. Otherwise the button is
  busy with `arrival.name.saving` for 600 ms, `Sakina.world.people.me.name = name`, so the profile
  shows it too, and `Sakina.arrival.land('chats', 'arrival/first-list')`, or
  `'arrival/first-list?state=invited'` when `Sakina.arrival.inviter` is set.

`filled` and `sending` have «Некруз» typed.

**iOS.** Nothing differs.

**Ordinary:** "Complete your profile", a grey head with a plus, first name, last name, username, bio.
**Ours:** one word, and you watch it become your picture.

**Leave out:** last name as a second field, username (it is in `you/username` when they want it), a birthday, a Skip.

**Needs.** A way to save a name and a picture. Today the server uses the part of the email before the @, and shows it to everybody.

## `arrival/restoring`

**Job.** Show a returning person that their people are still here, and that it is not eating their megabytes.
States: `default`, `offline`.

**Top to bottom**

1. `kit.header({})`, empty.
2. `.arrival-step`: `h1` `arrival.restoring.title`, `<p class="t-body">` `arrival.restoring.note`.
3. `kit.section({ title: arrival.restoring.count, children })`: a row for each chat that has arrived,
   `kit.row({ lead: kit.avatar(room or person), title: name })` with no `go`, then
   `kit.skeleton({ rows: the rest, kind: 'person' })`. Order as in `c.world.chats`. The saved chat is named `kit.saved`.

**Does.** Starts at 0 of 9. Every 300 ms one more: append a row, remove one `.sk-row`, change the
count in `.group-title`. After the last, 400 ms, then `land('chats', 'conversations/list')`. It ends by itself.
When `Sakina.state.solo`, it stands still at 4 of 9, so it can be looked at.

**`offline`.** Stands at 4 of 9, `kit.banner({ text: arrival.restoring.offline })`, and a foot with a filled
button `arrival.restoring.open`, act `open`: `land('chats', 'conversations/list?state=offline')`. Four chats are
better than a waiting room. In the real app the same button appears after ten seconds, connected or not.

**iOS.** Nothing differs.

**Ordinary:** a spinner, "Restoring your data", 47%.
**Ours:** the names come back one at a time. Оча is the second.

**Leave out:** the mark and `kit.working()`, percentages, a Cancel, taps on rows that are not ready.

**Needs.** The number of chats in the first sync reply. Only the list is waited for; old messages come when a chat is opened.

## `arrival/first-list`

**Job.** Get a new person to one other person. If this page fails, they never open the app again.
States: `default`, `invited`, `offline`. (`invited` is ours; it is in SCREENS.md.) `tab: 'chats'`.

**Top to bottom**

1. `kit.header({ title: c.t('kit.tab.chats'), large: true })`: the same header as `conversations/list`, so nothing jumps later. No actions in it: there is nothing to search.
2. `invited` only: the person who asked them here, already in the list.
   `kit.row({ lead: kit.avatar(p, { size: 52 }), title: p.name, sub: arrival.first.inviter, meta: c.world.now, go: 'conversations/chat?id=zarina&state=new' })`,
   where `p` is `c.world.get(Sakina.arrival.inviter ?? 'zarina')` and the id in `go` is `p.id`.
3. `kit.empty({ title, body: arrival.first.body, action })`. Title `arrival.first.title`, or `arrival.first.title.more` when someone is already there.
   `action` is HTML, `<div class="arrival-actions">` with two buttons:
   filled `arrival.first.find` to `people/new-chat`, and plain `arrival.first.invite` to `people/invite`.

One filled button: finding someone who is here gives a chat now. Inviting gives one later.

**`offline`.** `kit.banner({ text: arrival.first.offline })` after the header, and the first button goes to
`people/new-chat?state=offline`. Nothing is disabled.

**Does.** In `mount`, take the unread badge off the Chats tab: `#phone > .tabbar [data-tab=chats]`, remove `.badge`
and its `aria-label`. The bar counts the sample chats, and a new person has none. I have asked for a proper fix.
Tapping Чаты again opens the full sample list. Leave that: it is how the owner walks on into the app.

**iOS.** No pencil in the header here, and on Android no `fab`. Both would be a second main action.

**Ordinary:** a grey illustration of two speech bubbles, "No chats yet", and an arrow pointing at a pencil.
**Ours:** Zarina is the first row, because she is why they came.

**Leave out:** an illustration, tips, a welcome message from "the Sakina team", a sample chat, asking for contacts.

**Needs.** Redeeming an invite must return who made it. The database knows.

## `arrival/notifications`

**Job.** Ask to make a sound at the one moment the answer is obviously yes: they have just written to someone.
States: `default`. `kind: 'sheet'`, `over: 'conversations/chat?id=zarina&state=new'`.

**Top to bottom**

1. `kit.sheet({ title })` with `arrival.notifications.title`, `{name}` being the first word of the name of the person they wrote to:
   `c.world.get(c.params.id ?? Sakina.arrival.inviter ?? 'zarina').name.split(' ')[0]`. «Зарина», not «Зарина Раҳимова»: it is a question, not a record, and it fits.
2. `<p class="arrival-said t-body">` `arrival.notifications.body`.
3. Actions: filled `arrival.notifications.allow`, act `allow`; plain `arrival.notifications.later`, `close: true`.

**Does.** `allow`: `Sakina.prefs.notifications = true`, `c.closeOverlay()`, `kit.snack({ text: arrival.notifications.done })`.
In the real app the system's own question comes after it, and the snack only if they agree.

Opened straight from the gallery a sheet cannot close; the runtime holds it. Test it through `Sakina.go('arrival/notifications')`.

Conversations opens it with `go('arrival/notifications?id=…')` about a second after the first message ever sent.

**iOS.** The system lets us ask only once, ever. That is why ours comes first: "Не сейчас" here costs nothing.
Android 13 and later is nearly as strict. Android 12 and older does not ask, so this sheet is never shown.

**Ordinary:** the system prompt on first launch, before anyone could want it.
**Ours:** "Сообщить, когда ответит Оча?"

**Leave out:** a bell, a list of kinds of notification, asking a second time. After "Не сейчас" the way back is `you/notifications`.

## `arrival/ended`

**Job.** Say what happened, that nothing is lost, and what to do if it was not you. In that order.
States: `default`, `idle`. (`idle` is ours; it is in SCREENS.md.)

**Top to bottom**

1. `kit.header({})`, empty. There is nothing behind this page.
2. `h1` `arrival.ended.title`.
3. `<p class="t-body ink">`, the reason. `default`: `arrival.ended.device`, `{time}` `21:40`, `{device}` `c.world.devices[1].name`. `idle`: `arrival.ended.idle`.
4. `<p class="t-body">` `arrival.ended.kept`.
5. `default` only: `<p class="t-body">` `arrival.ended.not_you`.
6. Foot: filled button `arrival.ended.again`, act `again`.

**Does.** `again`: `Sakina.arrival.email = 'nekruz@example.com'`, then `land('arrival', 'arrival/language', 'arrival/address')`. The phone remembers whose it was.

**iOS.** Nothing differs.

**Ordinary:** a dialog, "Session expired. Please log in again."
**Ours:** which device did it and when, so a frightened person can tell "that was me" from "that was not".

**Leave out:** red, a warning icon, a town (we only guess it, and a wrong town frightens people), the word "сессия".

**Needs.** When the server refuses a phone it must say why, from which device and when. Today it says only no.
The app must also keep unsent messages until the same person signs in again. Today they are deleted.

---

# What the server says, and what we say

A keeps this table for engineering. The keys exist; the ones nobody can reach by tapping are seen with `?error=`.

| Server | Where | Key |
| --- | --- | --- |
| email domain refused, or disposable | address | `arrival.address.error.refused` |
| could not deliver the code | address | `arrival.address.error.failed` |
| a code was already sent, wait | address | none: go to the code page, the clock runs on |
| invalid code | code | `arrival.code.error.wrong` |
| code expired, or no pending code | code | `arrival.code.error.expired` |
| too many attempts | code | `arrival.code.error.many`, in the `wait` state |
| too many accounts from this device | code | `arrival.code.error.device` |
| too many accounts from this network | code | `arrival.code.error.network` |
| that invite code is not valid / used up / has expired | invite | `arrival.invite.error.unknown` / `.used` / `.expired` |
| this device or account is blocked | code | no words yet: somebody has to decide whom such a person can write to |

# Done means

- `node tools/design-lab/check.mjs arrival --full` finds nothing of ours. Links to screens other departments have not built yet are fine.
- You have run it once without `--full` as well (with it, there are too many pictures for a contact sheet), opened `sheet-night.png` and `sheet-day.png`, and the Tajik pictures at 360 and 320 one by one.
- All four rows of the table under "The way through" were walked by tapping, starting from a fresh page, in Tajik,
  including: wrong code five times, back from every page, `ended` to the chats, and a code pasted as `482 913`.
- Tab and Enter get through it without a mouse, and once with reduced motion.
- With `--ts` at 1.5 no title or button is cut and no word is broken in two. Questions grow to 1.2 and stop, like the kit's headers.

# The words and the shared code

They live in `a-words.js`, `b-words.js`, `a-flow.js`, `a.css` and `b.css`, and only there. The
copies that stood here were cut after the review, because two copies of a sentence never stay
equal. «Сакина» is declined in Russian as a person's name would be («в Сакину»); the shipping
app does not do this, and the copy desk should rule on it.

# For the director and engineering

1. **An invite-only server lets anyone in on the second try.** `routes/auth.ts` creates the account and spends the
   email code, and only then looks for an invite. Whoever is refused asks for another code, is now "known", and walks in.
   Read in the code, not run. Check the invite first, and hold the proven address until it comes.
2. **Put the code in the subject of the email** ("482913, код для входа в Сакину"). It then shows in the notification, and
   nobody has to leave our page to read it. `packages/core/src/email.ts`.
3. **Coming back from the mail app.** A 3 GB phone will have closed us. The code page must return with the same address and the same clock.
4. `index.html`: add `interactive-widget=resizes-content` to the viewport, or on Android the keyboard covers the button on address, invite and name.
5. `kit.tabbar` counts the sample chats for a person who has none. `arrival/first-list` hides it by hand, but it returns on the other tabs.
6. **You**, signing out: `Sakina.arrival.land('arrival', 'arrival/language', 'arrival/address')`. `go()` would leave a way back into the profile.
7. Later, in Flutter only: a plain "Открыть почту" under the code field. Here it could do nothing, so it is not drawn.
8. Sign-in takes an email address and there is no privacy policy to read. A lawyer has to write it; its place is under the button on address.
