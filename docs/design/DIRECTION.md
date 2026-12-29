# Design direction

Written by the design director for the departments in [`TEAM.md`](TEAM.md).
[`BRAND.md`](../BRAND.md) still wins on colour, the mark and motion;
[`UX.md`](../UX.md) still wins on arrangement. This document says what to do
with them. Where it proposes changing the brand it says **PROPOSAL**, and the
owner decides.

## Who is holding the phone

Nekruz works on a building site outside Moscow. His mother, sister and
grandfather are in Khujand, two hours ahead. Everyone has a cheap Android, his
is usually in direct sun, hers has a cracked corner, and all of them know
roughly how many megabytes are left this month. They already use Telegram and
WhatsApp and will not learn a new app; they will only notice whether this one
is easier on them.

[`docs/telegram/LESSONS.md`](../telegram/LESSONS.md) says what people coming from
Telegram will reach for, checked against its own clips and source. Departments
read their section before starting.

Every screen gets judged by one question: **does it help these four people, on
those phones, right now?**

## What was wrong with the last version

It worked and it was tidy, and it could have been any app. Specifically:

- Every person was the same grey circle, so the list could not be scanned.
- Every field, bubble, button and sheet had an outline and the same 12px corner.
- The logo sat on top of forms that had nothing to do with it.
- "My" bubble was `#14504A`, hue 174. On screen that is WhatsApp's dark green,
  which `BRAND.md` rules out by name. The accent moved to 185 and the bubble
  was left behind.
- Chat rows had no time, so you could not tell this morning from last week.
- Empty space was empty by accident: four rows, then nothing.

## The decisions

**1. People are round, rooms are square.** A person's picture is a circle. A
group or a channel is a rounded square. You can tell which you are about to
write to before reading the name, and writing to the wrong one is the most
expensive mistake in a messenger. This holds everywhere a picture appears.
Telegram draws ordinary groups round and keeps the square for groups with
topics, so nobody arrives knowing our sign: a group's member count always stands
near its name.

**2. Pictures carry the colour; the interface does not.** Someone without a
photo gets their initial on one of six glazes (cobalt, firuza, ochre,
pomegranate, pistachio, clay), picked from their id so it never changes. The
colours are the ones on the same tilework the accent comes from. They are there
to be recognised at a glance and are never used for buttons, states or
decoration. **PROPOSAL** (extends "one accent": this is content, not chrome).

**3. Separate with tone and space, never with outlines.** Ground, surface and
raised are three steps of one colour. A border appears only on a focused field.
No shadows except under a menu or a sheet.

**4. Corners say what a thing is.** Bubbles 18 with one 6px corner on the
sender's side; fields and buttons 14; sheets 22 at the top only; room pictures
30% of their size. Rows, headers and sections have no corners because they are
not objects. Messages from one person within five minutes are one group: 2
apart inside it, 10 between groups. Corners without rhythm are a stack of boxes.

**5. One filled button per screen, or none.** The main colour, for now black on
light and white on dark, means one of three things:
the main action, something unread, or something switched on. If it is on a
fourth thing, take it off. The active tab is a filled icon, never a coloured one,
and links are ink too.

**6. Distance is information.** When someone's clock differs from yours, their
local time shows in their chat and on their page (`там 23:40`), first in the line
when it is night there. In lists it shows only when it is night: the same hour
on every row tells nobody anything. A group has no clock. Photos, videos and files all show
their size before they are downloaded. When the app is offline it says how old
the screen is. Telegram shows the size of files and videos but not photos, and
does the other two not at all.

**7. The mark appears in three places:** signing in, About, and while something
app-wide is working. Not on forms, empty states or headers.

**8. Type does the hierarchy.** IBM Plex Sans, five sizes, three weights, sentence
case. Message text, names and the preview in the chat list are 16; the text size
setting reaches about 24, because grandfather will use it. Times and counts use
tabular figures. If a screen
needs a box to explain what matters, fix the type first.

**9. Tajik sets the widths.** Design each screen in Tajik first, at 360 wide,
then check 320. Nothing that is a control or a title may be cut.

**10. Every state is designed.** Loading, empty, offline, failed and full, for
every screen that can be in them. An empty screen says what will be here and
gives the one action that fills it.

**11. Nothing pretends.** No control that does nothing. If a feature needs a
server that does not exist yet, leave it out or say so in the row. No invented
subscriber counts, awards, partners or legal text. Sample people are samples.

**12. A gesture means one thing.** Dragging a message left replies. Dragging a row
in the chat list left archives it. Dragging right goes back. Tapping a row opens
it and never rings, sends or deletes. All three Telegram clients agree on the
first, and the shipping app currently does the reverse.

**13. Night is 22:00 to 7:00** wherever the app asks about it, and it asks before
anything that would wake someone: a text, a voice message, a photo, a call. It
does not ask about somebody who was here in the last half hour.

**14. The app starts the way the phone is set:** its theme, its text size, its
language if it is one of ours. A choice made inside Sakina wins from then on.

## Both platforms

Android is the phone in the tester's hand; iOS has equal priority. The layout is
the same. What changes: the back control (`arrow_back` or `arrow_back_ios_new`),
title alignment (start, or centred on iOS for pages under the root), switches,
the bottom inset, and that iOS has no hardware back, so every page and sheet
needs a visible way out. The paperclip sits inside the field at its right end on
Android and to the left of the field on iOS. New message is a button at the
bottom right on Android and at the top right on iOS.

Pages slide in from the right on both. Telegram for Android uses a shorter fade
now, but the owner asked for the slide. The four sections are one strip in the
order of the tab bar: changing section moves the strip, through whatever lies
between, in 280, 340 or 400 ms for one, two or three steps
(`STRIP`, `RUN` and `GLIDE` in `kit/runtime.js`).

**Each platform wears its own maker's newest style.** The owner asked for this on
26 December 2026, and for iPhone and Mac it replaces the rule against glass below.

- iPhone and Mac: Apple's Liquid Glass, on what floats over content and nowhere
  else: the tab bar, the bars, the composer, menus, sheets. Never on a message, a
  row or a page, and never glass on glass. With Reduce Transparency or Increase
  Contrast on, it is a solid surface. Words on it are readable over the lightest
  and the darkest thing that can pass underneath.
- Android: Google's Material 3 Expressive, without glass. It must hold on a phone
  with 3 GB of memory. Some of its numbers differ from decisions 4 and 5 on purpose:
  controls rest at corner 16, tighten to 8 while held and go fully round when on;
  sheets and dialogs 28; tab bar and app bar 64. The active tab has a 56 by 32 pill
  in tone behind its filled icon, never in colour, and the bar stays docked. Lists
  of one choice show a radio ring on every row. Sizes and springs are in
  `kit/android/0-base.css`.
- The arrangement, the words and what a gesture does stay the same on all of them.

Each team owns its folder, `kit/ios/` and `kit/android/`; the Mac has
[`docs/design/mac/`](mac/).

## Never

These are what make an interface read as machine-made. A department head rejects
a screen that has any of them.

Gradients, glows, blur or glass, except Apple's glass on iPhone and Mac as said
above (a photo's own tiny preview is content, not blur). A card around something that is not an object.
Cards inside cards. A grid of icon tiles. A floating pill-shaped tab bar on Android. An
icon in a tinted circle or tile beside settings rows (a bare icon on the first
level of settings is fine). Small uppercase labels over
sections. Dots or bullets between words (`·`). Emoji as interface icons.
Sparkles. A coloured bar on the left edge of a block. Illustrations of happy
people. Stat tiles. Decorative arrows on buttons. Zero-padded numbers. Pulsing
dots. Ikat, tiles or any ornament as a background. "Welcome back". Exclamation
marks. Text that explains the interface instead of naming the action.

And the opposite trap: do not add strangeness to look hand-made. If a plain list
is right, ship a very good plain list.

## Words

Russian first, then Tajik, then English, all three written and none translated
word for word. Address the person as «вы» and «шумо». Buttons are verbs. Errors
say what happened and what to do next, without apologising. Tajik uses
ғ ӣ қ ӯ ҳ ҷ wherever the word has them, and avoids Russian loanwords where an
ordinary Tajik word is in daily use.
