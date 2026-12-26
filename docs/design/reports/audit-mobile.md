# Audit of the shipping app

The review board ran the `design-tells` skill in AUDIT mode over
`apps/mobile/lib/src/ui`. Nothing in the app was changed. This is for the owner
to read before anything is restyled, as `CLAUDE.md` asks.

**The bucket is "convention, by strategy".** Copying Telegram's arrangement is
not a finding here. Breaking it by accident is.

**The short version.** The app looks tidy and says untrue things. It shows the
sign-in page to people who are signed in, tells a family that everybody "left"
when one person did, and does nothing at all when a button is pressed offline.
Those come before any colour. The styling problem is real but narrower than it
looks: about half the surfaces were never chosen by anyone.

## How it was checked

Every finding was read in the code. Findings marked **ran** were also reproduced:
the app's own widgets were run in Flutter's test harness from a copy outside the
repo, with invented sample people. In the ten below that covers the main claim,
and the smaller ones beside it were read. Contrast was computed by script from
the hex values in
`theme.dart` and the colours Flutter generates from them. It has not been checked
on a phone.

Two things in the pictures come from the harness: thick black outlines around
anything that floats (test shadows), and boxes instead of letters. The boxes are
evidence, though. They appear exactly where the app forgot to ask for its own
font (finding 10).

Paths are under `apps/mobile/lib/src/` unless they start with another folder.

**May proceed** means the app is telling a person something false, hiding
something they need, or failing an accessibility floor, and the fix does not
change the design. **Waits** means it changes how a screen looks, so the owner
decides.

![Night: list, new chat, a group, a long press, members](audit-mobile/night.png)

![Day: list, a group, a direct chat, profile, new channel](audit-mobile/day.png)

![First screen, wrong code, a chat that failed to load, message states, a dialog](audit-mobile/states.png)

## The ten that matter most

```
1. SIGNED-IN PEOPLE ARE SHOWN THE SIGN-IN PAGE                          (ran)
WHERE     main.dart:157-170 and 252; api_client.dart:144-149;
          main.dart:127-130 and 197
CATEGORY  D        VERDICT  Integrity
SEES      Nekruz opens the app on a weak signal. His chats are on the phone, but
          he gets "Введите вашу почту" until the server answers. We held the
          connection open for five seconds and it stayed there for all five.
          Separately, if the signal drops at the moment his 15-minute token is
          being renewed, he is signed out and every stored chat and unsent
          message is deleted.
WHY       The chat list waits for the socket, although the comment above it says
          it does not. Any failure of the renewal, including no network, is
          treated as "the server refused you".
FIX       Show the shell straight after the local read, then connect. Sign out
          only when the server itself refuses the renewal.
BLAST     main.dart, api_client.dart. No visual change.
GATE      May proceed.
```

```
2. IN A GROUP, NOTHING SAYS WHO WROTE A MESSAGE                         (ran)
WHERE     ui/sections/chats/chat_screen.dart:466-477 and 736-788
CATEGORY  D        VERDICT  Integrity
SEES      In the family group, mother, sister and grandfather are three identical
          bubbles on the left. A name appears only inside a quote.
WHY       The name lookup exists (chat_screen.dart:241) and is used only for
          quotes. This is not Telegram's arrangement, it is a hole in it.
FIX       Author's name above the first bubble of each run, groups only, in the
          existing small text style. Coloured names and pictures wait.
BLAST     One widget.
GATE      May proceed (the name). Waits (its colour, the picture).
```

```
3. OFFLINE, BUTTONS DO NOTHING; ONLINE, ERRORS ARE IN ENGLISH           (ran)
WHERE     api_client.dart:82 and 103-109; ui/auth/auth_screen.dart:107 and 137;
          ui/sections/chats/chat_info_screen.dart:66 and 240-246;
          chat_list_screen.dart:203; create_chat_screen.dart:145;
          chat_sheets.dart:138; server text in packages/core/src/otp.ts:143
CATEGORY  D        VERDICT  Integrity
SEES      No signal: "Продолжить" flickers and nothing is said. The members page
          turns its mark forever. A wrong id closes the dialog in silence.
          With signal: a Russian or Tajik reader is told "invalid code".
WHY       Only server replies are caught, never a missing network, and the
          server's English sentence is printed as it arrives.
FIX       Turn network failures into the same error type in api_client.dart. Map
          the server's error codes to L10n strings and never print its message.
          Every catch shows a sentence and a way to try again.
BLAST     api_client.dart, l10n.dart, six call sites. New strings, three
          languages.
GATE      May proceed.
```

```
4. REMOVING AND LEAVING ARE DESCRIBED WRONGLY                           (ran)
WHERE     ui/sections/chats/chat_info_screen.dart:361-367, 72-85 and 125-157;
          chat_screen.dart:856-868
CATEGORY  D        VERDICT  Integrity
SEES      Beside a member the owner is offered "Участники" (takes away admin
          rights) and "Выйти" (removes that person, at once). When anyone is
          removed the whole group reads "Вы вышли". When someone is added they
          read "Добавить людей". A new group's first line is just its name. If
          the server refuses to let you leave, the app still says "Вы вышли".
          Leaving a group without a public link cannot be undone and is not
          asked about.
WHY       Button labels were reused as sentences, and the leave step does not
          look at whether it worked.
FIX       Menu: "Снять права администратора", "Удалить из группы". Service
          lines name the person: "Мадина в группе", "Мадина больше не в группе".
          The message carries only an id, so the server must send the name too.
          Say "left" only after success. Ask before leaving where there is no way
          back.
BLAST     Two files, about six strings, one server field. Copy desk checks the
          Tajik.
GATE      May proceed.
```

```
5. A LONG PRESS TURNS THE MESSAGE INTO GIANT RED TEXT                   (ran)
WHERE     ui/sections/chats/message_actions.dart:84 and 157-166
CATEGORY  D        VERDICT  Integrity
SEES      Hold a message to reply or copy. It is redrawn in red, 48 px, with a
          yellow double underline, half covered by the menu.
WHY       The lifted copy sits outside any Material, so Flutter uses its
          "you forgot something" text style.
FIX       Wrap the layer in a transparent Material.
BLAST     One line. Add a widget test: the analyzer cannot see this.
GATE      May proceed.
```

```
6. OLD CHATS OPEN AT THE WRONG END, OR BLANK, AND STAY THAT WAY         (ran)
WHERE     local_store.dart:158-167; chat_repository.dart:93-105, 144-148 and 287;
          ui/sections/chats/chat_screen.dart:442-444
CATEGORY  D        VERDICT  Integrity
SEES      With 150 messages stored, the app loads the first 100 and leaves out
          the newest 50. If one message arrives before the chat is opened, only
          that one is shown, though twenty are on the phone. If the first load
          fails the page is empty: no sentence, no button, and no second try
          until the app is restarted (three openings, one request).
WHY       The query sorts oldest first and then cuts. A chat is marked "already
          fetched" before the fetch succeeds.
FIX       Load the newest 100. Mark as fetched only on success and try again on
          reconnect. Give an empty chat its loading, failed and empty states.
BLAST     Two data files, one screen. The states need words.
GATE      May proceed.
```

```
7. UNREAD COUNTS AND "ПЕЧАТАЕТ" ARE NOT TRUE                            (ran)
WHERE     ui/sections/chats/chat_screen.dart:93 and 185-197;
          chat_repository.dart:314-317 and 365-374
CATEGORY  D        VERDICT  Integrity
SEES      Read a chat for the first time and its badge stays. A message that
          arrives while you are connected does not raise the count. "печатает…"
          stays on screen long after the person stopped.
WHY       "Read" is sent once, before the messages have loaded. A live message
          never updates the chat's last number. Nothing redraws when typing
          expires.
FIX       Send "read" whenever the newest visible message changes. Raise the
          count when a message is stored. One timer ends typing, and an arriving
          message ends it at once.
BLAST     Two files. No visual change.
GATE      May proceed.
```

```
8. A FAILED MESSAGE IS CELEBRATED AND HARD TO SEE                       (ran)
WHERE     ui/sections/chats/chat_screen.dart:508-515 and 810-822;
          ui/motion_primitives.dart:74-83
CATEGORY  D        VERDICT  Integrity
SEES      When a message fails, the band of light that means "delivered" runs
          across it. The only other sign is a 14 px icon at 2.34:1 on the night
          bubble (3:1 is the floor). Tapping it does nothing.
WHY       The light runs on any change of state. CLAUDE.md calls this the one
          rule worth defending. The red was tested on the ground colour, not on
          the bubble.
FIX       Run the light only when the state becomes "sent". Put the failure under
          the bubble in words, "Не отправлено. Повторить", in anor on the ground
          (4.76:1 night, 5.47:1 day), and let a tap resend.
BLAST     Two files, one string.
GATE      May proceed.
```

```
9. TO WRITE TO ANYONE YOU MUST PASTE A 36-CHARACTER ID                  (ran)
WHERE     ui/sections/chats/chat_list_screen.dart:177-214;
          create_chat_screen.dart:238-262; chat_info_screen.dart:87-117;
          ui/sections/profile/profile_screen.dart:92-97
CATEGORY  D        VERDICT  Integrity
SEES      New chat, new group and add people all open a field that says
          "Введите ID пользователя". A group cannot be created without one. Your
          own id is cut off on your profile, so it cannot be read out either.
WHY       The code and UX.md both call this the worst screen in the app. It is
          still the only way in, on the button that fills the first screen.
FIX       People and discovery designs it: @username search, a link or QR to
          send, then contacts. Until then, a wrong id must say so (finding 3).
BLAST     New screens and a server search. The largest item here.
GATE      Waits.
```

```
10. HALF THE INTERFACE WEARS COLOURS AND TYPE NOBODY CHOSE              (ran)
WHERE     theme.dart:238-246, 308-318, 320-325, 334-342 and 63-65;
          ui/shell.dart:97; ui/sections/profile/profile_screen.dart:79
CATEGORY  A        VERDICT  Default
SEES      Night is navy (hue 218), but the bottom bar, sheets, menus and dialogs
          are grey-green (hue 180) and look like a second app. The new-chat
          button is dull #004F55 at night and bright #9DF0FA by day; the profile
          picture matches it. My bubble is hue 174, which reads as WhatsApp's
          dark green. Every main button, and every short notice at the bottom, is
          set in the phone's font and not in IBM Plex Sans. Plex itself is spaced
          with Roboto's numbers, +0.5 on 16 px, so names look stretched.
WHY       Only four roles of Flutter's generated palette were replaced. The
          button style names a size and a weight and no family. The accent moved
          to 185 and the bubble did not.
FIX       Set every surface role from our own three steps. Add fontFamily to the
          button and notice styles. Set our own tracking. Move my bubble with the
          accent. The bubble has no entry in BRAND.md and should get one.
BLAST     theme.dart only, but every screen changes. Recheck contrast in both
          themes.
GATE      May proceed (font family). Waits (everything else).
```

## The rest

Ranked. "D" is integrity, "A" an inherited default, "B" structure, "C" wording.

| # | What a person sees | How | Where | Cat | Fix | Gate |
| --- | --- | --- | --- | --- | --- | --- |
| 11 | A document costs data to download and then cannot be opened. It gets a check mark and stops responding | read | `ui/sections/chats/media_bubble.dart:179`, `:225` | D | Hand the file to the phone to open | May proceed |
| 12 | "Выйти" sits one row under "Тема". One tap signs out, with no question, and deletes unsent messages | read | `ui/sections/profile/profile_screen.dart:142`, `main.dart:186` | D | Ask first, and say how many messages are unsent | May proceed |
| 13 | A sheet dims the page but not the bottom bar, which stays lit and tappable. The dimming stops 80 px short. Four sheets | ran | `chat_sheets.dart:34`, `:185`, `language_sheet.dart:21`, `theme_sheet.dart:16` | D | `useRootNavigator: true` | May proceed |
| 14 | Small text under 4.5:1. On my bubble: quote author 3.99 night, 3.98 day; file size 3.07, 4.36. On an unloaded photo: size 4.35, 4.28. By day: @username and roles 3.46, big-file size 3.03 | measured | `swipe_to_reply.dart:299`, `media_bubble.dart:204`, `:250`, `chat_info_screen.dart:209`, `:348`, `chat_sheets.dart:236` | D | Use the text colour on bubbles and for names, roles and sizes. Saffron is for rare warmth, not labels | May proceed |
| 15 | By day the other person's bubble is 1.07:1 against the page and its outline 1.16:1. In sun it is loose text | measured | `theme.dart:38`, `:66`, `chat_screen.dart:752` | A | A darker ground or a toned bubble | Waits |
| 16 | No time on chat rows and no date inside a chat. Messages a day apart read 19:41, 19:42 | ran | `chat_list_screen.dart:251-258`, `chat_screen.dart:796` | D | Time in the row, a day line in the chat | Waits |
| 17 | Your name is the part of your e-mail before the @, shown to everybody. With phone sign-in it will be your number. Nothing asks and nothing can change it | read | `services/api/src/routes/auth.ts:41`, `profile_screen.dart:60-62` | D | Ask for a name after the code. Needs an endpoint | Waits |
| 18 | Tap the wrong language on the first screen and there is no way back until you are signed in. The phone's Back button on the code step closes the app | ran | `ui/auth/auth_screen.dart:159`, `:171-177` | D | A back step to language; Back returns one step | May proceed |
| 19 | The four tabs stay under an open chat, and under the "full screen" photo. Telegram hides them | ran | `ui/shell.dart:88-108`, `chat_list_screen.dart:145`, `media_bubble.dart:265` | B | Push both over the shell | Photo may proceed; chat waits |
| 20 | A failed download says "Не удалось отправить", which means "could not send" | read | `media_bubble.dart:148` | D | Its own sentence | May proceed |
| 21 | "Копировать" on a photo does nothing. Service lines open the menu too and offer a reply | read | `message_actions.dart:119-122`, `chat_screen.dart:497` | D | Offer only what works | May proceed |
| 22 | The big-file question says "по мобильному интернету" on Wi-Fi as well. The app never checks | read | `chat_sheets.dart:233`, `media_service.dart:34` | D | Ask about size alone, or check the connection | May proceed |
| 23 | Swipe to reply, then attach a photo: it goes out as an ordinary message and the reply bar stays | read | `chat_screen.dart:301-309` | D | Carry the reply with the attachment | May proceed |
| 24 | A screen reader hears no "sent", "waiting" or "failed", and nothing for a photo | read | `chat_screen.dart:810`, `media_bubble.dart:165` | D | Labels in three languages | May proceed |
| 25 | With "reduce motion" on, the waiting mark stands still with no words. It is also drawn at 18 to 22 px, below the 32 px at which `theme.dart:379` says it turns to a blob | read | `auth_screen.dart:346`, `chat_info_screen.dart:245`, `chat_screen.dart:624`, `media_bubble.dart:133` | D | Pass the label it already accepts; use words on small buttons | May proceed |
| 26 | On a new phone, an existing user reads "Пока нет чатов" until the first sync ends | read | `chat_repository.dart:207-218`, `chat_list_screen.dart:75` | D | Keep the skeleton until the first sync or failure | May proceed |
| 27 | "4 участники", "3 участники". Russian needs "4 участника" | ran | `chat_screen.dart:409`, `chat_info_screen.dart:261` | C | Plural forms, and Tajik checked by a speaker | May proceed |
| 28 | Service lines are meant to be centred and hang at the left edge | ran | `chat_screen.dart:723-731` | D | Give the text the full width | May proceed |
| 29 | A Tajik phone hears Russian on "close reply" and on some back buttons | read | `swipe_to_reply.dart:250`, `create_chat_screen.dart:160`, `auth_screen.dart:174` | D | Our own strings, as `chat_screen.dart:359` does | May proceed |
| 30 | The new channel form prints the same sentence twice | ran | `create_chat_screen.dart:218-224`, `:268` | C | Delete the second | May proceed |
| 31 | The picture never flies from the list into the chat. Each tab has its own navigator and none runs the flight | ran | `ui/shell.dart:88` | A | A `HeroControllerScope` for each tab | May proceed |
| 32 | Everyone is the same disc, 1.44:1 at night and 1.16:1 by day. Saved messages is "?". "Без имени" gets the initial "Б" | ran | `chat_avatar.dart:32-52`, `chat_info_screen.dart:333`, `profile_screen.dart:63` | A | DIRECTION decisions 1 and 2. The "?" can go now | Waits |
| 33 | Fields are edged at 1.44:1 night, 1.16:1 day, and by day filled with the page colour. On error the corner jumps from 12 to 4 | ran | `theme.dart:289-306` | A | A filled field with no outline; an error border | Waits |
| 34 | Our logo heads the new-group form and the empty list, and stands where a group's own picture belongs | ran | `create_chat_screen.dart:167`, `chat_list_screen.dart:85`, `chat_info_screen.dart:192` | A | Keep it for sign-in, About and app-wide work | Waits |
| 35 | Corners of 4, 6, 10, 12, 14, 16 and 28 with no rule behind them | read | `theme.dart:295-324`, `chat_screen.dart:753`, `media_bubble.dart:113` | A | DIRECTION decision 4 | Waits |
| 36 | Two of four tabs are empty, and one promises "скоро откроется" | ran | `explore_screen.dart:50`, `calls_screen.dart:42` | B | Leave them out, or ship channel search first | Waits |
| 37 | In dialogs "Отмена" sits alone above a full-width button | ran | `theme.dart:314` | A | A dialog button size | Waits |
| 38 | Hairlines between profile rows and under every header, against BRAND rule 4 | ran | `profile_screen.dart:115`, `:130`, `:141`, `theme.dart:271` | A | Space instead | Waits |
| 39 | A short chat hangs from the top with a void above the field. Telegram's sits at the bottom | ran | `chat_screen.dart:444` | B | Anchor to the bottom | Waits |
| 40 | No privacy policy or terms to read, though sign-in takes an e-mail and people upload files | read | site-wide | D | A lawyer's text. We do not write it | Waits |

## The list we were given

| Suspected | Verdict |
| --- | --- |
| My bubble at hue 174 | Confirmed. The day version is 169 |
| Day bubbles at 1.08:1 | Confirmed, 1.07:1 |
| New-chat button and pictures use a generated colour | Half right. The button and the profile picture do. Chat and member pictures use our own line colour, with a generated colour for the letter |
| Sheets leave the bottom bar uncovered | Confirmed for four sheets. Dialogs and the message menu are fine |
| Chat rows have no time | Confirmed, and no dates inside a chat either |
| New chat asks for an id | Confirmed, in three places |
| Service messages reuse button labels | Confirmed, and one of them is false |
| History is not fetched again after a failure | Confirmed, with two worse faults beside it |
| Every corner is 12 | Not accurate. Seven different corners. Fields and buttons are 12 |
| The mark is used on forms | Confirmed, and on a group's page in place of its picture |

## Checked and kept

- **Telegram's arrangement**, including the coloured bar beside a quote. That bar
  is what people recognise as a quote, but `DIRECTION.md` bans coloured bars. The
  director should write down the exception.
- **Blur behind the message menu.** The skill allows it over moving content and
  `DIRECTION.md` does not. It also costs a cheap phone the most. Director's call.
- **Firuza, the black photo viewer, no flags on the language screen, stock
  Material icons.** Chosen, with reasons written down.

## Where our own documents are wrong

| Document | Says | In fact |
| --- | --- | --- |
| `docs/BRAND.md:81`, `docs/brand/identity.html:446` | The face is Noto Sans, nothing to download | The app ships IBM Plex Sans (`theme.dart:186`) |
| `CLAUDE.md:87`, `docs/MOTION.md:164`, `docs/TESTING.md:173-184` | It has never run and nobody has seen a frame | It has run on a Linux desktop (commit `ae577a5`, `apps/mobile/tool/desktop_harness.dart`). It has never run on a phone, which is what they should say |
| `docs/DIFFERENTIATION.md:31`, `docs/research.html:811` | Yekaterinburg is two hours from Kulob | Both are UTC+5. Moscow is the two-hour city, as `DIRECTION.md` has it |
| `docs/design/TEAM.md`, "Nothing in the shipping app changes until the owner has seen the prototype" | No exceptions | `CLAUDE.md` gates restyling only. If TEAM holds, no "may proceed" item here can start. **Decide** |
| `docs/UX.md:88` | A tick always means delivered | It means the server has it. There is no delivered or read state (`models.dart:10`), though `docs/MOTION.md:84` animates one |
| `docs/UX.md:67` | Leaving can be undone | Only for a chat with a public link |
| `docs/UX.md:47`, `:136` | Errors are plain sentences, Russian first | They are English |
| `docs/UX.md:132` | No tab until it is used weekly | Two of four are empty |
| `docs/BACKLOG.md:33` | The picture flight is done | It does not run. Each tab has its own navigator (31) |
| `docs/MOTION.md:135`, `:87` | The still mark carries a label; uploads breathe | No call passes a label; uploads turn the mark |
| `docs/BRAND.md:40`, `main.dart:223` | Dark by default | It follows the phone, so a light phone opens light |
| `docs/BRAND.md:50`, `:100` | Saffron for a greeting or a pinned chat | Also usernames, roles, the reply arrow and file sizes |
| `docs/BRAND.md:48` | One surface, `#18243A` | Two in code, `#111B2C` and `#18243A`; my bubble is not listed |
| `docs/DEVICES.md:102` | Text is capped at 1.6x | Only our spacing is. Text still grows to 2.0x |
| `docs/design/DIRECTION.md`, "same 12px corner" | Everything is 12 | See 35 |
| `ui/sections/section.dart:68`, `l10n.dart:7` | `pnpm test:sections`; fifteen strings | `pnpm test:boundaries`; 92 |

## Summary

40 findings: 26 integrity (D), 9 inherited defaults (A), 3 structure (B), 2
wording (C). 24 may proceed, 13 wait for the owner, and 3 split (2, 10 and 19).
27 of the 40 were reproduced or measured; 13 were read in the code only.

**Highest value, in order:** 1 (the sign-in page), 4 (remove and leave), 3
(silence and English). Finding 5 is one line and should go in the same hour.

**Only the owner can decide:** whether the "may proceed" fixes start before the
prototype is approved; my bubble's new colour and every other item marked Waits;
whether people are asked for a name (17); whether empty tabs ship (36); and who
writes the legal text (40).

The skill's scanner returned three candidates for this folder: missing privacy
policy, missing terms, and one code comment. It cannot read Flutter layouts, so
everything else here came from reading and running.
