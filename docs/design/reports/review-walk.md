# Review: walk

Reviewer who used the prototype as people would. Prefix W.

## Verdict

Not in front of the owner yet. Two things break the first five minutes on a phone:
the phone's own Back throws the person out of Sakina (W1), and a person who signs
up as somebody new finds Некруз's mother, brigade and calls in their account (W2).
With those two fixed I would show it. Nearly every task finishes, and changes stay
changed on the next page.

## How it was tested

- A private copy built from the tree, opened in Chromium through Playwright with
  `hasTouch` and `isMobile`. Taps are touches; swipes and holds are touch events.
- Started at arrival/language every time. Android and iOS chrome, night and day.
- Three people: Некруз (320x568 and 360 wide, largest text), Оча (Tajik, 320 and
  360), a Telegram user of 19 (iOS, 390x844).
- Night was reached by setting `Sakina.world.now = '22:40'` in the console. A
  person cannot reach it by touch.

**Not tested:** a real phone; a real phone keyboard covering the page; offline and
weak-signal states (they exist in the gallery, no tap leads to them, so "bad
signal" was only met through the two unsent messages); an incoming call; pinch and
double-tap zoom in the photo viewer; a screen reader; Tajik wording (copy desk).
Landscape was looked at on two pages only (chat, list): both hold.

## Tasks

| # | Task | Result |
| --- | --- | --- |
| 1 | Arrive with an invite, give a name, send the first message | done |
| 2 | Type a phone number, then a Cyrillic address, where the email goes | done, told each time |
| 3 | Wrong code, expired code, ask for a new one | done |
| 4 | Back from the code, correct the address | done |
| 5 | Invite code too short, then unknown, then right | done |
| 6 | Come back as someone who has an account | done |
| 7 | Set the largest text, read on at 320 | done, stays on every page |
| 8 | Send the failed message again | done |
| 9 | Swipe a message to reply, go back in the middle, return, send | done, draft and quote kept |
| 10 | Edit a message, go back in the middle, return, save | done, edit kept |
| 11 | Send a photo, see what it costs first, change the size | done |
| 12 | Hold to record and release; slide to cancel; slide up to lock | done |
| 13 | Go back, or call, while recording | **recording lost, no word** (W6) |
| 14 | Delete for both, delete an unsent one and undo | done |
| 15 | Forward a file | done |
| 16 | Download a photo, view, save | done |
| 17 | Find a person by name in either spelling, and by @name | done |
| 18 | Search for nothing, for a word that is not there | done, but the name is typed twice (W10) |
| 19 | Find a word, jump to it, come back to the results | done |
| 20 | Block a stranger, undo, block, find them in Privacy | done |
| 21 | Block someone known, look at the chat, unblock there | done |
| 22 | Make a group, add people later, one refuses | done as Некруз, link button misleads (W11) |
| 23 | Make a group as a new person, press Back | **stuck in Некруз's list** (W2) |
| 24 | Rename a group, remove a member, undo, replace the link | done |
| 25 | Leave a group as its owner, choosing an heir | done |
| 26 | Leave a channel opened from Explore | done, but the old page stays in Explore (W8) |
| 27 | Call Оча, end, find it in the list | done |
| 28 | Look at a chat during a call | **stuck** (W12) |
| 29 | Text at night: choose the morning | done |
| 30 | Voice and photo at night | **sent at once, nobody asks** (W4) |
| 31 | Night call from a chat: record a voice instead | **nothing records** after an earlier voice (W5) |
| 32 | Notice that Оча rang twice | **only by opening Calls** (W9) |
| 33 | Change the language to Tajik and back | done |
| 34 | See where the megabytes went, free storage, leave mid-way | done |
| 35 | Archive, undo, take out of the archive | done |
| 36 | Delete a chat, write to the person again | done, wrong sentence (W13) |
| 37 | Pick several chats, archive them | done |
| 38 | Find a channel, read, join, open | done |
| 39 | Make a channel, link taken, choose another, delete it | done |
| 40 | Join from a pasted link; scan a QR code | done |
| 41 | Change name and username, leave without saving | done, offered to save |
| 42 | Notifications off and on; end one device, end all | done |
| 43 | Change privacy, change theme | done, both stay |
| 44 | Sign out with unsent messages, sign in again | done, dialog says something untrue (W7) |
| 45 | Phone Back, or swipe from the left edge | **out of Sakina** (W1) |

Wrong things tried on purpose: double tap everywhere (W3; double Send sends once,
double Create makes one group, double Back goes one page, double Join joins once),
a sheet and then a swipe back, tabs in rotation, Back after deleting, search for
nothing, message menu while recording (recording goes on: right).

## Findings

### Must not be shown like this

**W1. Phone Back and the edge swipe leave Sakina.** Anywhere; the cause is in the
runtime, so on both platforms. From an open chat, system Back took the browser to `about:blank`; everything the
person had done was gone. `kit/runtime.js` writes no history entry and listens for
none. A drag to the right in the page does nothing, though DIRECTION decision 12
says it goes back; `kit/kit.js:880` drops it.

**W2. A new person lands in Некруз's account.** I arrived as Далер with Зарина's
invite. Tapping the already lit «Чаты», or making a group and pressing Back, showed
Оила, Оча, Бригада and the rest. Without any wrong tap: Calls shows «Оча,
Пропущенных: 2» and more, Profile shows @nekruz_r, «Дар Маскав, то баҳор», 34 из
200 МБ and three devices, Invite shows `sakina.tj/+nekruz5K` and code NEKRUZ5K, new
chat finds «оча» under «Из ваших чатов и групп» and opens her old talk.
Cause: `TAB_ROOTS.chats` stays `conversations/list`, and `begin()` only takes the
inviter's chat out of the sample world.

### Repair before showing

**W3. The second tap of a double tap lands on the next page.** For 320 ms the
arriving page already takes touches. Double tap on the pencil opened a chat with
Шаҳло; on «Архив» it opened «Синфи 11 «Б»»; on a chat row it opened a message menu
with «Удалить» in it. Someone afraid of breaking things taps twice.

**W4. The night question is only asked for text.** At 22:40 (there 00:40) a text
asks. A voice and a photo went at once. The call sheet promises «Голосовое
подождёт до утра»; the voice recorded from it had state "sent" a second later.

**W5. The same chat gets stacked on itself.** Chat, header, «Написать» opens the chat
a second time; chat, person, «Написать», person, «Оила», person of the group took
six Backs to leave. From the night call sheet it is worse: if a voice was already
recorded in that chat, «Записать голосовое» slides in the same chat and nothing
records.

**W6. A recording disappears without a word.** Back in the middle, or the phone
button in the header, and it is gone on return. Text drafts and edits survive the
same move, so a person expects this one to.

**W7. The sign-out dialog threatens what does not happen.** «Если выйти сейчас, они
пропадут». After «Всё равно выйти» and signing in, both are still in «Оила».

**W8. A channel you left is still open in Explore.** Leave from Explore, land in
Чаты, tap «Обзор»: the page is there with «Без звука» and «Отписаться».

**W9. Missed calls are silent.** Оча rang twice at 12:38. Nothing on the Calls tab,
in the list or in her chat says so. The word «Пропущенных: 2» exists only inside
Calls, which nobody has a reason to open.

**W10. «Найти человека» forgets who.** Search «самолёт» or a name, get nothing, tap
the button: an empty search field. Explore already passes the words on.

**W11. «Отправить ссылку» sends nothing.** After «Шаҳло Ғафурова
вступает в группы только по приглашению. Отправьте ссылку.» the button opens the QR page, whose own «Отправить ссылку» opens the
share list. Шаҳло has to be found again by hand.

**W12. A call cannot be left except by ending it.** No Back, no way to read the
address Оча just sent while she is on the line.

### Better, not needed

**W13.** After deleting a chat and opening the person again: «Вы ещё не писали друг
другу». They have.

**W14.** A chat with both a failed message and a draft shows the red mark directly
before «Черновик: …». It reads as if the draft failed.

**W15.** A sheet does not follow a finger pulling it down. The cross and the dimmed
area both close it.

**W16.** Largest text at 320: the file name reads «рӯйхат…  зор.pdf», with a visible
hole, because the head ends in an ellipsis inside its own box and the tail starts
after the leftover space.

**W17.** The chat says «Участников: 7», one tap later the group page says «Группа, 7
участников». Same for «Подписчиков: 38» and «38 подписчиков».

**W18.** «Наверное, уже спят» about Зарина, who was in the app five minutes ago.

**W19.** «Пулро бегоҳ мефиристам» at 13:05 keeps its clock all session, online,
while later messages get ticks in a second. It also keeps the sign-out dialog at
«Не отправлено сообщений: 1» after the person has done everything right.

**W20.** Largest text at 320, new message page: the second line cuts the clock, «дар
шабака, он ҷо 00:…». The hour is the part worth reading. Same rows on the group
page.

## What is good and must stay

- Drafts, quotes and edits survive Back. This is better than most messengers.
- Undo on block, archive, remove from group, delete unsent, replace link.
- The cost stands before the act: on the photo, on the send button, on the file.
- The night question for text, with both clocks.
- Error lines at sign-in say what happened and what to do.
- Largest text at 320x568 in Tajik: no sheet, dialog or call page lost a button.
- The stranger page: «Имя похоже, но это не Фаррух Назаров».
- No console errors and no missing words in the runs that recorded them.

## By department

- **Arrival** is good up to the first list; W2 starts after it.
- **Conversations** is the strongest part to use. W4 and W6 are gaps in things done
  well next door.
- **People** is complete; the seams are where it hands over to a chat (W5, W8, W11).
- **You** has one untrue sentence (W7). Everything else did what it said.
- **Systems** holds the two causes that touch every page (W1, W3).
