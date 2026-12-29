# What the review board found, and who repairs it

Six seniors who built none of it, 26 December 2026. Three said "not yet", three
said "yes, after the fixes". Their full reports are beside this file
(`review-*.md`). Every finding is below under the person who repairs it. The
director's rulings come first and win wherever they differ from a finding.

## Rulings

1. **Accepted unless a ruling says otherwise.** Polish items too, if they take
   minutes. If a change turns out wrong when you look at the picture, leave the
   old one and say so.
2. **A new person is a new person** (W2 and F1 are one job, Arrival does it).
3. **Pictures (T1).** Four drawn things: bread, tulips, mountains, teapot. No
   people. Everyone else keeps a letter, as in life. Real photographs replace
   these when the owner gives some.
4. **Night is 22:00 to 7:00 everywhere**: the late sheet, the call sheet, quiet
   notifications. One constant.
5. **At night a voice message and a photo ask too** (W4), and nobody is asked
   about somebody who was here less than 30 minutes ago (W18).
6. **Leaving the call page keeps the call** (W12). Going back while recording
   keeps the recording (W6). Missed calls put a number on the Calls tab (W9).
   These three are what Telegram users expect; the owner can still say no.
7. **Voice bars (T14): yes**, because `VoicePayload` already carries a measured
   waveform. Drawn only when the message has one; a line when it does not. Add
   "loudness measured while recording" to `needs`.
8. **Calls cost 0,6 МБ a minute** (F12 is right, T7 has the right idea and the
   wrong number). The call page, the list and the month must add up. The month
   shown, the near and the over states keep their meaning after calls are added;
   You owns the sum, People B owns the call page.
9. **The theme starts as the phone's** (Как на телефоне), and text starts at the
   phone's own size. In the prototype that means `prefers-color-scheme` until
   somebody chooses. Pictures from the checker still set a theme explicitly.
10. **A turned phone works** (A2, A3, A15) but gets no design of its own.
11. **Restoring (F23)**: the first version. No count; skeletons, then the list.
12. **A blocked phone (F25)**: the text ends «Адрес для вопросов появится здесь до
    запуска», the same honest gap as in About. No invented address.
13. **Members see old messages (F17)**: say it, as the server does it today.
14. **No first-build switch yet (F21).** The owner is told in words, and
    `server-needs.md` says what a first build holds. Drawn after approval.
15. **Words.** The tables in `review-russian.md` and `review-tajik.md` are applied
    line by line by whoever owns the file. In Tajik apply *sure* and *likely*;
    leave *ask* exactly as it is until a speaker answers `tajik-questions.md`.
    Tajik buttons: infinitive, thing first, verb last. Where the two editors
    differ on a Tajik word, the Tajik one wins, so leaving a channel is «Аз канал
    баромадан» everywhere and «Отписаться от канала» in Russian.
    «Приватность» stays.
16. **New words** written during these repairs follow the same rules, in all three
    languages, and are listed in the final report so they can be read.
17. **Nothing here removes an existing state or check.** A repair that needs a new
    state adds it to `SCREENS.md`.

## systems

### W1 (reject)

**Where:** every page, any state (seen from conversations/chat)  
**File:** `docs/design/app/kit/runtime.js:155`

The phone's Back button or a swipe from the left edge leaves Sakina: the browser went to about:blank and everything the person had done was gone. The runtime writes no history entry and listens for none. A drag to the right inside a page also does nothing (kit/kit.js:880 drops it), though DIRECTION decision 12 says it goes back. The owner will do this in the first minute on a phone.

**Change:** In runtime.js call history.pushState for every pushed page, opened sheet or dialog, and tab change from the root. On popstate call back(); at the root of Чаты push one entry again so the app stays. Make the on-screen back and close buttons use history.back() so the two never drift. Add overscroll-behavior-x: none to html and #phone. In kit.js, a right drag of more than a third of the width on a page with a back button calls S.back(), unless an open row is closing.

### A1 (reject)

**Where:** you/sign-out, conversations/delete-chat, people/leave (channel, owner, delete): text 1.5 at 320x568, and turned phone 780x360  
**File:** `/home/user/Sakina/docs/design/app/kit/kit.css:398 and :400`

The dialog scrolls as one piece, so its buttons leave the screen. At 1.5 in Tajik, sign-out stops in the middle of a sentence with no button in sight; delete-chat and leave show part of the red button and no Cancel. Nothing hints at scrolling. On a turned phone at normal text size, sign-out and leave (owner) show only the red button. A sheet keeps its buttons in view, a dialog does not.

**Change:** Set .dialog-actions to { position: sticky; bottom: -16px; margin: 16px 0 -16px; padding: 8px 0 16px; background: var(--paper); } and keep its flex column and 8px gap. Tried on sign-out, delete-chat and leave at 320x568 with text 1.5, and on sign-out at 780x360: all buttons stay in view and the words scroll above them.

### T1 (fix)

**Where:** conversations/list, conversations/chat, people/person, people/call, people/calls (default, both themes)  
**File:** `docs/design/app/data/world.js:9 (people, rooms) and docs/design/app/kit/kit.js:251 (K.avatar), 416 (ART)`

No person and no room in the sample world has a picture. Every row is one letter on a coloured disc, and the first two rows of the chat list, Оила and Оча, both show 'О'. With the name covered this could be any messenger template, and it is the strongest sign of a mock-up. I tried it: with the bread picture on Оча and the map on Маҳаллаи Гулистон, the same list looks like a phone somebody uses.

**Change:** Let K.avatar also accept photo: { art: 'non' }: when photo is an object with art, draw ART[art]() as an inline svg over the letter, class av-photo, preserveAspectRatio 'xMidYMid slice'. Add three flat drawings to ART in the manner of 'non' and with theme.css picture tokens: 'lola' (red tulips), 'kuh' (a mountain ridge), 'choynak' (a teapot and a bowl). In world.js set ocha 'non' cropped to one loaf (viewBox 22 26 144 144), zarina 'lola', umed 'kuh', oila 'choynak'. Leave everyone else on letters, because half of real people have no picture. Do not draw people and do not add smiling faces. If the owner gives real photos, use those instead.

### T8 (fix)

**Where:** arrival/code state again; also you/edit and every page with a plain button near a field, both themes  
**File:** `docs/design/app/kit/kit.css:255-256, 258 and 262; docs/design/app/kit/tokens.css:5 and 29`

A plain button has the same fill, width and radius as a field (--raised equals --field in both themes) and almost the same height. On arrival/code 'Прислать новый код' stands right under the code field and reads as a second field with text in it. I tried the button one tone further: it reads as a button at once, by night and by day.

**Change:** Add two tokens: --btn #22314B and --btn-pressed #2E405F for night, --btn #C9D5E3 and --btn-pressed #B7C6D8 for day. Use --btn for .btn.plain and .btn.danger (lines 255, 256) and in the busy rule (262), and --btn-pressed for their pressed state (258). Contrast on the new fill: text 11.1 night and 12.3 day, red text 5.3 night and 4.8 day. Then remove the channel page's own override in screens/people/b.css, the rules for .foot .btn.plain, which repairs the same thing locally.

### W3 (fix)

**Where:** every page change (seen on conversations/list)  
**File:** `docs/design/app/kit/runtime.js:114`

During the 320 ms slide the arriving page already takes touches, so the second tap of a double tap presses something there. Double tap on the pencil opened a chat with Шаҳло Ғафурова; on «Архив» it opened «Синфи 11 «Б»»; on a chat row (120 and 250 ms apart) it opened a message menu with «Удалить» in it. A first-time phone user taps twice.

**Change:** In paint(), when there is motion, set host.dataset.moving = '1' and remove it in the 330 ms timeout; do the same for 330 ms in openOverlay when entering is true. In stage.css add #phone[data-moving] > .page, #phone[data-moving] > .overlay { pointer-events: none; }. Leave keyboard focus as it is.

### W5 (fix)

**Where:** people/call-late opened from a chat; people/person opened from a chat  
**File:** `docs/design/app/screens/people/b-call.js:158`

The same chat is stacked on top of itself. If a voice was already recorded in that chat, «Записать голосовое» on the night call sheet slides in the same chat again and nothing records. «Написать» on a person opened from their own chat also opens a second copy: chat, person, «Написать», person, «Оила», group page took six Backs to leave.

**Change:** In runtime.js go(): if conversations/chat with the same id is already in this tab's stack, cut the stack back to that entry, take over the new params and paint('pop'), or paint('none') when it is on top. In b-call.js replace go on the record button with an act that sets S.conversationsB.view(p.id).recDone = false and then goes to the chat with state=recording.

### W9 (fix)

**Where:** tab bar on all four root pages  
**File:** `docs/design/app/kit/kit.js:233`

Оча rang twice at 12:38 and nothing says so: no mark on the Звонки tab, nothing in the chat list, nothing in her chat. «Пропущенных: 2» can only be seen by someone who opens Calls for another reason.

**Change:** Count missed calls not yet seen: const n = tab === 'chats' ? waiting : tab === 'calls' ? S.people.calls.filter((x) => x.kind === 'missed' && !x.seen).length : 0, with its own spoken label «Пропущенных звонков: {n}». Mark them seen when people/calls is opened. For a new person it is 0.

### A2 (fix)

**Where:** Every page, sheet and the tab bar on a turned iPhone (844x390, 47 px insets left and right)  
**File:** `/home/user/Sakina/docs/design/app/kit/tokens.css:62`

index.html asks for the whole screen (viewport-fit=cover) but only the top and bottom insets exist. With a 47 px notch the Back button (4 to 48 px), attach, the microphone, the first letters of every heading and the times at the end of rows lie under it.

**Change:** Add to kit.css: #phone > .page, #phone > .overlay.kind-sheet, #phone > .tabbar { padding-left: env(safe-area-inset-left, 0px); padding-right: env(safe-area-inset-right, 0px); }. Tried: list, chat, profile and row-menu come clear. In a chat the side strips then show the page colour, so give that page background var(--bar).

### A5 (fix)

**Where:** Closing any sheet or dialog, and most buttons that redraw the page (about 60 screens and states)  
**File:** `/home/user/Sakina/docs/design/app/kit/runtime.js:147 (also :120 and :136)`

After closing a sheet, focus is on nothing and the next Tab starts from the top of the page. The line that returns focus can never work, because paint('none') has just replaced the button it remembers. Pressing mute, block, answer or join loses the place too. Not visible by touch.

**Change:** Remember what the control is (tag, data attributes, name, aria-label, message number and its position among equals), not the element, and focus the match after the repaint, else the page. Tested code is at the end of docs/design/reports/review-access.md; it brings about 60 cases down to 11. The 11 left are buttons that vanish when pressed (Retry, Unblock, Save): there the screen itself must focus the field or the heading.

### A6 (fix)

**Where:** Every sheet and dialog  
**File:** `/home/user/Sakina/docs/design/app/kit/runtime.js:135`

In the accessibility tree each one is a 'dialog' with an empty name, and the page behind stays readable. Tab walks out of the sheet into the list behind it; Shift+Tab goes to the tab bar.

**Change:** In openOverlay add aria-modal="true", give the h2 an id and point aria-labelledby at it, and set inert = true on #phone > .page and #phone > .tabbar. paint() builds both anew, so nothing has to be undone. Tried: the tree then holds only dialog "Оча" and its rows. Same patch as A5.

### A10 (fix)

**Where:** people/new-chat (default, offline) and people/room (owner), text 1.5 at 320  
**File:** `/home/user/Sakina/docs/design/app/kit/kit.js:299`

The line under a name reads «дар шабака, он ҷо 15:…»: the hour, the reason the line is there, is what gets cut. In people/room it is cut at 360 as well.

**Change:** Let that line wrap on these two screens: [data-screen="people/new-chat"] .row-sub.one, [data-screen="people/room"] .row-sub.one { white-space: normal; }. Tried on new-chat: the time moves to a second line. A row option such as wrap: true used by S.peopleA.presence rows would do the same.

### A11 (fix)

**Where:** conversations/list, selecting  
**File:** `/home/user/Sakina/docs/design/app/kit/runtime.js:150 and :166; /home/user/Sakina/docs/design/app/screens/conversations/a-list.js:153`

While choosing chats («Выбрано: 1»), Escape and Back do nothing; only the cross gets you out. On Android everyone presses Back at that point.

**Change:** In back(), and on Escape when there is no page to go back to, first send a cancelable 'leaving' event to the current page and stop if it was cancelled. In a-list.js, inside if (picked), add: el.addEventListener('leaving', (e) => { e.preventDefault(); endPicking(c); redraw(); }). Tried: both keys now end the choice. The phone's own Back (W1) should use the same path.

### A12 (fix)

**Where:** conversations/list and every row with an unread number or a voice message  
**File:** `/home/user/Sakina/docs/design/app/kit/kit.js:345 and :303`

A screen reader gets a bare '2' at the end of the row and must guess what it counts. A voice row is read as «Паёми овозӣ Паёми овозӣ, 0:07», the same words twice.

**Change:** In K.badge put a hidden <span class="sr"> before the number: «Непрочитанных:», «Нахонда:», "Unread:". In K.row give the small icon no label when the text after it already begins with that label.

### A13 (fix)

**Where:** The undo bar, for example after removing a person from a group or archiving a chat  
**File:** `/home/user/Sakina/docs/design/app/kit/kit.js:645`

The bar with Undo goes after 6 seconds even while a finger or focus is on it. With large text or a screen reader that is too short, and removing a person from a group asks nothing beforehand, so this is the only way back.

**Change:** Use 10 seconds when there is an undo action (6 without), and stop the timer on pointerdown and focusin on the snack, starting it again on pointerup and focusout.

### A14 (fix)

**Where:** you/blocked, iOS, Russian, text 1.5 at 320  
**File:** `/home/user/Sakina/docs/design/app/kit/kit.css:30`

The page title breaks inside the word, «Заблокированн / ые», with no hyphen. A centred iOS title has less room than the Android one.

**Change:** After line 33 add .hd.centred .t-title { font-size: calc(20px * min(var(--ts), 1.1)); }. Tried: it stands on one line.

### F15 (fix)

**Where:** you/devices default, you/device one, arrival/ended default  
**File:** `docs/design/app/data/world.js:78`

The second device is 'Lenovo IdeaPad, Windows'. There is no Sakina for Windows, and a browser cannot know a laptop's name. The owner will ask where the Windows app is.

**Change:** Make it a phone: { id: 'd2', name: 'Samsung A15', platform: 'Android 14', city: 'moscow', last: 'yesterday' }. The three screens follow by themselves. Add 'the version of the phone's system' to NEEDS in you/b-devices.js:6: the server stores only android, ios or web.

### J2 (fix)

**Where:** every dialog; conversations/chat recording  
**File:** `docs/design/app/kit/kit.js:127`

The safe button in every dialog reads «Бекор». Alone it is an adjective meaning idle or for nothing, not an action. The verb is «бекор кардан», which the kit already uses for Undo.

**Change:** kit.cancel: «Бекор» -> «Бекор кардан» (likely). Fits in dialogs and beside the send button at 320. Do J1 first, or that dialog gets worse.

### J3 (fix)

**Where:** conversations/chat evening, people/new-chat default, people/room, people/person  
**File:** `docs/design/app/kit/kit.js:150-153`

Under Grandfather's name it says «дирӯз, он ҷо 15:07», which can be read as «yesterday, there at 15:07». The Russian is safe because it says «в сети вчера»; the Tajik has no verb, so the last visit and the clock run together. The same happens with «5 дақиқа пеш, он ҷо 15:07».

**Change:** Add the verb that closes the first half. kit.seen.min -> «{n} дақиқа пеш буд»; kit.seen.hour -> «{n} соат пеш буд»; kit.seen.yesterday -> «дирӯз буд»; kit.seen.week -> «ҳамин ҳафта буд» (all likely). Leave kit.there and kit.seen.online. «1 соат пеш» itself is correct, and «дар шабака» is not needed. One line at 360; at 320 the chat header breaks cleanly before «он ҷо».

### J6 (fix)

**Where:** arrival/name, you/edit, you/username against people/create-group edit, conversations/viewer  
**File:** `docs/design/app/screens/arrival/b-words.js:13, :14; docs/design/app/screens/you/a-0-words.js:23, :41, :42, :43`

Save is «Нигоҳ доштан» when you save your own name and «Захира кардан» when you save a group's name or a photo. The saved-messages chat is «Захирашуда». Two words for one button.

**Change:** Keep «захира кардан». arrival.name.submit and you.save -> «Захира кардан»; arrival.name.saving -> «Захира мекунем»; you.edit.saving -> «Захира мешавад»; you.edit.failed -> «Захира нашуд: алоқа нест. Вақте пайдо шавад, аз нав пахш кунед.»; you.edit.unsaved -> «Тағйирот захира нашуд» (all likely). «Ҳадди нигоҳдорӣ» in storage stays: that really is keeping.

### J11 (fix)

**Where:** conversations/chat failed and group, conversations/message-menu failed, people/join offline  
**File:** `docs/design/app/kit/kit.js:129`

Retry is «Такрор», a noun: repetition. In the menu of an unsent message it stands between verbs as «Repetition / Copy / Edit / Delete», while the error text on the same page says «аз нав кӯшиш кунед».

**Change:** kit.retry: «Такрор» -> «Аз нав кӯшиш кардан» (likely). One line under a failed message at 360, two clean lines at 320.

### J20 (fix)

**Where:** conversations/list default (third row), conversations/chat channel  
**File:** `docs/design/app/data/world.js:62, :68`

The caption «Кӯчаҳое, ки дахл доранд» stops before its end: «streets that have a relation», from «которых это касается» without the «это». It is the third row of the first real screen the owner will see.

**Change:** Both places: «Кӯчаҳое, ки дахл доранд» -> «Дар ин кӯчаҳо об намешавад» (likely).

### T11 (polish)

**Where:** conversations/search, day  
**File:** `docs/design/app/kit/kit.css:231`

By day the search field in Chats is white on #F4F7FB (contrast 1.07), so only the magnifier and the cross show where it is. In Explore, New message and Add people the same field is #DEE6F0 and clearly visible. One job, two looks. The rule was meant for a field on a coloured bar, and this header has none.

**Change:** Remove '.hd .field-box,' from the selector and leave '.composer .field-box { background: var(--field-bar); }'. The search field then takes --field as everywhere else. Tried in day, and it matches the other three pages. Night does not change.

### T13 (polish)

**Where:** conversations/list and conversations/chat state channel, night compared with day  
**File:** `docs/design/app/kit/tokens.css:41`

Five of the six letter colours stay the same from night to day. The sixth turns from dark teal with a light letter (#1B687C) to pale turquoise with a dark letter (#8ACED9). Умед and Маҳаллаи Гулистон become a different colour when the theme changes, although colour is how one finds a person in the list. By day the pale one is also close to the bubbles you send yourself.

**Change:** In the day block set --glaze-firuza: #1B687C and --glaze-firuza-ink: #E7F9FF, the same as at night.

### T14 (polish)

**Where:** conversations/chat default and all voice messages  
**File:** `docs/design/app/kit/kit.js:451-462 (K.voice) and docs/design/app/kit/kit.css:344-346`

A voice message is a flat grey line, the same line as the text size slider in You. Voice is what his mother and grandfather send most, and beside Telegram's this is the plainest thing on the page. The brief forbids a waveform nobody measured, but the message format already has a place for a measured one (packages/protocol/src/message.ts:117, up to 128 values of 0 to 31).

**Change:** For the director to allow first, since the app does not measure loudness yet. K.voice takes waveform: number[]; when it is there, draw about 40 bars, 2 px wide with 2 px between, 3 to 20 px high, --theirs-track for what is still to come and --ink for what has been played. Without values keep today's line. Give the sample voice messages in world.js fixed values. Add to needs: 'Measure loudness while recording and send it with the message.'

### W15 (polish)

**Where:** every sheet, e.g. conversations/message-menu  
**File:** `docs/design/app/kit/kit.js:542`

Pulling a sheet down does nothing. The cross and the dimmed area close it, but someone coming from Telegram pulls first.

**Change:** On .sheet-head follow the finger down with translateY; past 80 px or a quick flick call S.closeOverlay(), otherwise settle back. Without motion when reduce motion is on.

### W16 (polish)

**Where:** conversations/chat, file message, 320 wide, largest text  
**File:** `docs/design/app/kit/kit.css:355`

The file name shows a hole in the middle: «рӯйхат…  зор.pdf». The head box is wider than the letters that fit, and the tail starts after the empty rest.

**Change:** Let a message file name wrap to two lines instead of cutting it: .file-name.fn { display: block; white-space: normal; overflow-wrap: anywhere; } with .fn-head and .fn-tail inline and no overflow. Keep the middle cut in quotes and rows.

### A16 (polish)

**Where:** All screens on a tablet, 834x1112 and 1112x834  
**File:** `/home/user/Sakina/docs/design/app/kit/tokens.css:68`

It works, but every row, field and button runs the full width: a button is about 800 px wide and a chat's time is a hand away from its name.

**Change:** Add @media (min-width: 640px) and (min-height: 600px) { #phone { --gutter: max(16px, calc((100vw - 600px) / 2)); } #phone > .overlay { --gutter: 16px; } #phone > .overlay.kind-sheet { width: 600px; margin-inline: auto; } }. Tried upright on eight screens.

### A17 (polish)

**Where:** conversations/chat, my own voice message, both themes  
**File:** `/home/user/Sakina/docs/design/app/kit/tokens.css:11 and :35`

The part not yet played differs from my bubble by 2.3 to 1, so how much is left can hardly be seen. In the other person's bubble it is 3.2 at night and 4.2 by day.

**Change:** --mine-track: #6A9DB1 at night (3.1 to 1) and #3C7684 by day (3.2 to 1).

### A19 (polish)

**Where:** conversations/row-menu, conversations/message-menu, people/person (in-room)  
**File:** `/home/user/Sakina/docs/design/app/kit/kit.css:156`

The red row touches the ordinary row above it with no gap (0 px measured), so a shaky finger aiming at Edit or 'Make admin' lands on Delete or Remove. The kit's own menu already keeps 8 px there (line 413).

**Change:** Add .row + .row.danger { margin-top: 8px; }. Tried in row-menu: it still fits at 320x568 with text 1.5.

### A21 (polish)

**Where:** conversations/list loading, and every loading list, outdoors  
**File:** `/home/user/Sakina/docs/design/app/kit/kit.css:212`

The grey shapes differ from the page by 1.17 to 1 by day and 1.21 at night. With glare added they nearly vanish, and a loading list looks like an empty one.

**Change:** .sk { background: var(--pressed); }, which gives 1.39 by day and 1.44 at night. Tried in both themes; it stays quiet indoors. At night in strong glare it is still faint.

### F27 (polish)

**Where:** the needs line of ten screens  
**File:** `docs/design/app/screens/people/a-person.js:45`

needs leaves out work that these screens show. Missing: the other person's clock on person, room, new-chat, add and chat; mute on person and room; storing a picture outside a chat on you/edit; a personal token on you/qr, where a person without @name gets 'sakina.tj/+me'; the size of a voice message on chat.

**Change:** Copy the missing items into each needs line from docs/design/reports/server-needs.md, rows 4, 6, 8, 10 and 2. The report lists which screen lacks which.

### F28 (polish)

**Where:** row-menu and people/room; chat headers; save and copy  
**File:** `docs/design/app/screens/conversations/0-words.js:55`

One thing has two names. A channel is 'Выйти из канала' in the menu and 'Отписаться' on its page. 'Участников: 7' in the chat is '7 участников' on the page. 'Имя пользователя' is '@имя' in New chat. In Tajik, Save is 'Нигоҳ доштан' and 'Захира кардан', and copying is 'нусха бардоштан' and 'нусха гирифтан'.

**Change:** Line 55 becomes 'Отписаться' / 'Обунаро бекор кардан' / 'Unsubscribe'. Chat headers use S.people.count(n,'members') and 'subscribers'. The copy desk picks one word each for username, Save and copy, and all departments use it.

### R23 (polish)

**Where:** English on every chat header and person page; closed composer in the specimen  
**File:** `docs/design/app/kit/kit.js:150`

In English 'online 5 min ago' contradicts itself, because online means now. In Russian the kit says «администраторы» while every other screen says «админы».

**Change:** en. kit.seen.min (150) 'last seen {n} min ago'; kit.seen.hour (151) 'last seen {n} h ago'; kit.seen.yesterday (152) 'last seen yesterday'; kit.seen.week (153) 'last seen this week'. ru. kit.readonly (165) «Писать могут только админы».

### R25 (polish)

**Where:** people/new-chat results and default, and every list of shared groups  
**File:** `docs/design/app/data/world.js:20`

The sample group is called «Бригада, Химки». Under a person the shared groups read «@farrukh_n, Оила, Бригада, Химки», which looks like three groups.

**Change:** world.js:20 name: 'Бригада, Химки' -> 'Бригада Химки'. The name is not written out in any other file.

### J27 (polish)

**Where:** tab bar on every root screen, people/explore title  
**File:** `docs/design/app/kit/kit.js:121`

The third tab is «Кашф», discovery in the sense of science or solving a crime. The page behind it holds only channels, and its own section is called «Каналҳои кушода».

**Change:** kit.tab.explore: «Кашф» -> «Каналҳо» (ask, question 1). It fits the tab; the word is already on the page.

### J30 (polish)

**Where:** systems/dialog, systems/specimen  
**File:** `docs/design/app/screens/systems/specimen.js:24, :42, :53`

The specimen has two broken sentences: «Онҳоро баргардонда намешавад» (wrong verb form) and «Сӯҳбатҳои шумо дар ин ҷо мешаванд» (unfinished). It also says «Рамз аз мактуб» where the real screen says «Рамз аз нома».

**Change:** sys.delete_body -> «Паёмҳо аз ин телефон нест мешаванд. Онҳоро баргардондан мумкин намешавад.» (sure); sys.empty_title -> «Сӯҳбатҳоятон дар ин ҷо пайдо мешаванд» (sure); sys.code -> «Рамз аз нома» (likely).


## arrival

### W2 (reject)

**Where:** arrival/first-list, new person, and the calls, profile, invite and new-chat pages after it  
**File:** `docs/design/app/screens/arrival/a-flow.js:28`

A new person lands in Некруз's account. As Далер I tapped the already lit «Чаты», and separately made a group and pressed Back: both showed Оила, Оча, Бригада. With no odd tap at all, Calls shows «Оча, Пропущенных: 2», Profile shows @nekruz_r, «Дар Маскав, то баҳор», 34 из 200 МБ and 3 devices, Invite shows sakina.tj/+nekruz5K, and new chat finds «оча» and opens her old talk. The root stays conversations/list and begin() only removes the inviter's chat.

**Change:** In begin(world): set S.TAB_ROOTS.chats = 'arrival/first-list'; keep aside and empty world.chats, world.messages and S.people.calls; take 'me' out of every room's members; clear the person's handle and bio; set usage month, photos, voice, files and onPhone to 0; keep only this phone in devices; build the invite code from the new name. In comeBack(world): put all of it back and set S.TAB_ROOTS.chats = 'conversations/list'.

### F1 (reject)

**Where:** you/profile, people/calls, you/devices after signing up as a new person  
**File:** `docs/design/app/screens/arrival/a-flow.js:28`

The prototype opens at sign-up. I signed up as 'Рустам' with an invite code. The profile then showed @nekruz_r, 'Дар Маскав, то баҳор', 34 of 200 MB used, 212 MB stored and 3 devices, and Calls listed seven calls with strangers. The owner will type his own name first and see another man's life.

**Change:** In begin(world), keep copies and then clear them: delete people.me.handle, bio and photo; set world.usage month, photos, voice, files and onPhone to 0; leave only the current device in world.devices; empty S.people.calls. Put everything back in comeBack(). In people/b-calls.js:25 show the empty state when P.calls is empty. In you/b-data.js:8 read MONTH from world.usage when the page is drawn.

### T9 (fix)

**Where:** arrival/first-list default, then people/new-chat state first  
**File:** `docs/design/app/screens/arrival/b-first-list.js:55-61`

A new person sees a title, a grey sentence and two wide buttons on an otherwise empty page. He taps 'Найти человека' and lands on another nearly empty page that offers the same choice again: search, QR code, invite. The first page after signing in is the stock empty page, and it costs a tap at the moment when he is most likely to leave.

**Change:** Put the choice on the first page itself. Under 'Чаты': the search field, drawn as a button that opens people/new-chat?state=first with the field focused, then two rows with icons, 'Сканировать QR-код' to people/scan and 'Пригласить нового человека' to people/invite?state=app, then the grey line 'Здесь будут ваши чаты. Начните с того, кому пишете каждый день.' Drop the two wide buttons and the 'Здесь будут ваши чаты' heading. When someone has invited him, his row stays on top. Offline, the field and the QR row are disabled under the banner. I tried the default state and it looks like the start of a chat list.

### F14 (fix)

**Where:** arrival/ended default and idle  
**File:** `docs/design/app/screens/arrival/b-ended.js:11`

Both states name a reason: another device, or 90 days. The server only answers 'invalid or expired'. A reply lost on a bad network ends the same way, because the old token is already dead. There is no page for 'we do not know why', which is the only thing the app can say today.

**Change:** Add the state 'unknown' and make it the first: title as now, then 'Войдите снова, код придёт на почту.', then the existing 'Чаты целы…' line, then the not_you line. Keep device and idle for when the server gives a reason.

### F23 (fix)

**Where:** arrival/restoring default  
**File:** `docs/design/app/screens/arrival/b-restoring.js:21`

It counts '4 из 11' for about four seconds. The server sends all chats in one answer, so there is nothing to count. 'Скачиваем только сообщения' is also untrue: needs says messages come when a chat is opened. Someone who does this on Wi-Fi and then loses the network finds empty chats.

**Change:** Remove the count and the one-by-one drawing: skeleton rows, then the list. The note becomes 'Сначала список. Сообщения загрузятся, когда вы откроете чат.' Or, if the owner wants them kept offline, fetch the last 50 messages of each chat; then the count is real and needs says so.

### F25 (fix)

**Where:** arrival/code, a blocked phone or account  
**File:** `docs/design/app/screens/arrival/a-words.js:39`

The server refuses a blocked phone or account at this step. arrival-brief.md says 'no words yet'. The person has typed the right code and would read that it is wrong, or nothing at all.

**Change:** Add arrival.code.error.banned: 'Вход для этого телефона или аккаунта закрыт. Если это ошибка, напишите: {address}.' No field and no 'new code' button in this state. Show it with ?error=banned. The address comes from the owner.

### F26 (fix)

**Where:** no such screen: the app is too old  
**File:** `docs/design/SCREENS.md`

When the protocol changes, the gateway tells an old app 'unsupported protocol version' and closes (services/gateway/src/server.ts). There is no screen for it, so it would look like no network for ever. With test builds passed from hand to hand, this will happen.

**Change:** Add a full page 'arrival/update': 'Нужна новая Сакина', 'Эта версия больше не работает с сервером. Чаты останутся на месте.', button 'Обновить'. needs: 'An answer of its own for an app that is too old, and a link to the new one.'

### R4 (fix)

**Where:** arrival/ended default and idle  
**File:** `docs/design/app/screens/arrival/b-words.js:35`

«Вход на этом телефоне закрыт» reads as «you are not allowed in», like a ban. The person was only signed out and can come back with the button below.

**Change:** arrival.ended.title (line 35) ru: «Вход на этом телефоне закрыт» -> «Этот телефон отключён от аккаунта». arrival.ended.idle (line 37) ru: «Сакину здесь не открывали 90 дней, поэтому вход закрылся.» -> «Сакину здесь не открывали 90 дней, поэтому он отключился сам.» arrival.ended.device stays as it is.

### R14 (fix)

**Where:** arrival/first-list invited  
**File:** `docs/design/app/screens/arrival/b-words.js:27`

The first chat a new person sees says «Зарина Раҳимова / Вы здесь по приглашению». It does not say that she is the one who invited. The English and Tajik do.

**Change:** arrival.first.inviter ru: «Вы здесь по приглашению» -> «Вас пригласил этот человек»; en: 'You came with their invite' -> 'This person invited you'. The verb agrees with «человек», so it is right for a man or a woman.

### J4 (fix)

**Where:** arrival/address, code again and expired, name, restoring, first-list, notifications  
**File:** `docs/design/app/screens/arrival/a-words.js:14, :27, :32; docs/design/app/screens/arrival/b-words.js:4, :6, :7, :20, :25, :32`

Buttons come in two orders. Arrival and You put the verb first («Кушодани ин сӯҳбатҳо», 22 labels); Conversations and People put the thing first («Сӯҳбатро нест кардан», about 40). The app changes voice right after signing in.

**Change:** Rule for all: infinitive, verb last, «-ро» only on something already named. arrival.address.submit -> «Рамз гирифтан»; arrival.code.change -> «Суроғаро иваз кардан»; arrival.code.again -> «Рамзи нав гирифтан»; arrival.name.photo -> «Акс илова кардан»; arrival.name.photo.other -> «Акси дигар интихоб кардан»; arrival.name.photo.remove -> «Аксро нест кардан»; arrival.restoring.open -> «Ин сӯҳбатҳоро кушодан»; arrival.first.find -> «Одам ёфтан»; arrival.notifications.allow -> «Огоҳиномаҳоро фаъол кардан» (all likely; both orders are grammatical, the mix is the fault).

### J21 (fix)

**Where:** arrival/invite error, with a used code  
**File:** `docs/design/app/screens/arrival/a-words.js:50`

«Ин рамзро … истифода бурдаанд»: this verb takes «аз», not «-ро».

**Change:** arrival.invite.error.used -> «Аз ин рамз аллакай истифода бурдаанд. Рамзи нав пурсед.» (sure).

### T10 (polish)

**Where:** arrival/language default, both themes  
**File:** `docs/design/app/screens/arrival/a-language.js:11 and 13, docs/design/app/screens/arrival/a.css:36, 37 and 39`

The first thing the owner sees has a good composition, but the product's name is the smallest and palest text on it, like a caption under a small mark, while 'English' is large and bold. More than half of the screen is empty above it.

**Change:** kit.mark({ size: 232 }) with width and height min(232px, 34vh) and margin-left -23px. The h1 becomes class t-large in --ink (remove a.css:37). The three languages become t-title instead of t-large, with row min-height 60px. I tried this at 360x780 and 360x600, night and day: everything fits, and the mark and the name are what you remember. Keep the composition low and to the left.

### R20 (polish)

**Where:** arrival/first-list invited and offline  
**File:** `docs/design/app/screens/arrival/b-first-list.js:52`

With a person already in the list the title asks «Кому ещё напишете?» and the body answers «Начните с того, кому пишете каждый день», which starts over. Offline says «Людей найдём, когда она появится», but the app searches for nobody by itself.

**Change:** Line 52: body: ids.length ? undefined : c.t('arrival.first.body'), and kit/kit.js:655 must skip the empty <p class="t-body"> when there is no body. arrival.first.offline (b-words.js:28) ru -> «Нет связи. Искать людей можно, когда она появится.»

### J29 (polish)

**Where:** arrival/ended default, idle  
**File:** `docs/design/app/screens/arrival/b-words.js:35`

«Вуруд дар ин телефон баста шуд» can be read as entry from this phone is forbidden, just above a button that asks the person to come in again.

**Change:** arrival.ended.title -> «Дар ин телефон аз ҳисоб бароварда шудед» (ask, question 24). Two lines at 360, three at 320.


## conversations A

### T5 (fix)

**Where:** conversations/chat states group and channel, conversations/forward, conversations/send-photo in a group  
**File:** `docs/design/app/screens/conversations/0-words.js:98-99, used at b-chat.js:109 and 112, a-send.js:70, b-photo.js:39`

The chat says 'Участников: 7' and 'Подписчиков: 184'. One tap further the group and channel pages say '7 участников' and '184 подписчика'. The first is how software avoids Russian grammar, and the same fact changes its form between two neighbouring pages.

**Change:** Use the helper People already has: S.people.count(e.members.length, 'members') at b-chat.js:109, a-send.js:70 and b-photo.js:39, and S.people.count(e.subscribers ?? 1, 'subscribers') at b-chat.js:112. Then delete the keys conversations.members and conversations.subscribers.

### W10 (fix)

**Where:** conversations/search, nothing found  
**File:** `docs/design/app/screens/conversations/a-search.js:95`

Search a name or «самолёт», get nothing, tap «Найти человека»: an empty search field opens and the name must be typed again. Explore already passes the words on (people/b-explore.js:44).

**Change:** go: `people/new-chat?q=${encodeURIComponent(query.trim())}`

### F20 (fix)

**Where:** conversations/chat with a person, people/person default  
**File:** `docs/design/app/screens/people/a-person.js:89`

Search inside one chat exists, and groups, channels and Saved have a door to it. A chat with one person has none: the header holds only the phone, and the person's page has no such row. These are the longest chats people have.

**Change:** Add a row 'Поиск в чате' as the first row of the section with 'Без звука', going to conversations/search?chat={id}, shown only when a chat exists. While calls are not built, the header action in b-chat.js:107 stays the search icon.

### R1 (fix)

**Where:** conversations/row-menu on a channel you own  
**File:** `docs/design/app/screens/conversations/a-menu.js:35`

I made a channel, held it in the list and tapped «Выйти из канала». The question that opened was «Удалить канал «Нонпазии Оча»? Он исчезнет у всех…». The person asked to leave and is offered to destroy the channel for everyone.

**Change:** Replace line 35 with: else if (e.kind === 'channel') rows.push(K.row({ leadIcon: e.owner === 'me' ? 'delete' : 'logout', title: c.t(e.owner === 'me' ? 'people.room.delete' : 'conversations.leave_channel'), go: `people/leave?id=${id}&state=channel`, danger: true })); The owner then reads «Удалить канал».

### R2 (fix)

**Where:** conversations/row-menu on a channel you follow, e.g. id=mahalla  
**File:** `docs/design/app/screens/conversations/0-words.js:55`

The menu row says «Выйти из канала», the question that follows says «Отписаться от…» and its button says «Отписаться». Two names for one action, one tap apart.

**Change:** conversations.leave_channel. ru: «Выйти из канала» -> «Отписаться от канала». en: 'Leave the channel' -> 'Unsubscribe'. tg: 'Аз канал баромадан' -> 'Обунаро бекор кардан' (already the word on the button, Tajik reviewer to confirm).

### R11 (fix)

**Where:** conversations/delete-message on my message in a one to one chat; conversations/chat new  
**File:** `docs/design/app/screens/conversations/0-words.js:130`

«Удалить у обоих» and «Вы оба в группе» are masculine or mixed forms. When two women write to each other it must be «обеих» and «обе», and the app does not know who is reading.

**Change:** ru. conversations.delete_both (130): «Удалить у обоих» -> «Удалить у всех», the same as in groups. conversations.new_common (107): «Вы оба в группе «{room}».» -> «Общая группа: «{room}»».

### R12 (fix)

**Where:** conversations/search none and none-here; people/explore none  
**File:** `docs/design/app/screens/conversations/0-words.js:65`

««Раҷаб» не нашлось» has broken agreement: the verb is neuter and the word is a name. Explore says the same thing another way, «По слову…», which is wrong when two words were typed.

**Change:** ru. conversations.none_title (conversations/0-words.js:65) -> «По запросу «{q}» ничего не нашлось». people.explore.none_title (people/0-words.js:205) -> «По запросу «{q}» каналов нет».

### R18 (fix)

**Where:** conversations/list, snack after a chat goes to the archive  
**File:** `docs/design/app/screens/conversations/0-words.js:16`

«Теперь в архиве, в начале списка» gives two places for one chat. It is easy to read that the chat is now first in the list.

**Change:** conversations.archived ru -> «Убрано в архив вверху списка». True for one chat or several, and shorter.

### J16 (fix)

**Where:** conversations/message-menu mine and theirs, conversations/viewer, conversations/forward, conversations/chat saved  
**File:** `docs/design/app/screens/conversations/0-words.js:80, :81; docs/design/app/screens/conversations/a-send.js:131`

Forward is «Бозфиристодан», a bookish coinage. «Боз» is «again», so in the menu of your own message it can be read as send again, which is a different action.

**Change:** conversations.forward: «Бозфиристодан» -> «Ба дигарон фиристодан»; conversations.forwarded: «Бозфиристода» -> «Фиристандаи аслӣ» (both ask, questions 6 and 7). In the viewer use kit.send «Фиристодан»: the longer phrase takes two lines in that half-width button.

### J17 (fix)

**Where:** conversations/chat, while holding the microphone  
**File:** `docs/design/app/screens/conversations/0-words.js:117`

«Барои бекор ба чап кашед» is missing its verb: «for idle, pull left». It is read in the one second when a person is trying not to send a recording.

**Change:** conversations.slide_cancel: «Барои бекор ба чап кашед» -> «Ба чап кашед, бекор мешавад» (sure it is wrong, likely for the new words). Two lines at 320, which the hint allows.

### W14 (polish)

**Where:** conversations/list, chat with a failed message and a draft  
**File:** `docs/design/app/screens/conversations/a-list.js:35`

The red mark stands directly before «Черновик: …», so it reads as if the draft failed to send. The failed message itself is not mentioned.

**Change:** While a message has failed, show that message in the row and not the draft: who and sub use the draft only when failed is false.

### W17 (polish)

**Where:** conversations/chat header, group and channel  
**File:** `docs/design/app/screens/conversations/b-chat.js:109`

The chat header says «Участников: 7»; one tap later the group page says «Группа, 7 участников». Same with «Подписчиков: 38» and «38 подписчиков».

**Change:** Use S.people.count(e.members.length, 'members') here and at line 112 with 'subscribers', and the same in a-send.js:70 and b-photo.js:39. Remove the keys conversations.members and conversations.subscribers.

### R19 (polish)

**Where:** conversations/chat group and channel, conversations/forward, conversations/send-photo  
**File:** `docs/design/app/screens/conversations/b-chat.js:109`

The chat header says «Участников: 7». One tap later the group page says «7 участников». A new channel says «Подписчиков: 1». The first form sounds like an official form, and a function with correct plurals already exists.

**Change:** Use S.people.count(e.members.length, 'members') in b-chat.js:109, a-send.js:70 and b-photo.js:39, and S.people.count(e.subscribers ?? 1, 'subscribers') in b-chat.js:112. Then delete conversations.members and conversations.subscribers.

### J24 (polish)

**Where:** conversations/delete-chat, delete-message, forward default  
**File:** `docs/design/app/screens/conversations/0-words.js:56, :83, :127`

Conversations asks in the passive («Паём нест карда шавад?») while People and You ask the person («Аз «Оила» мебароед?»). «Интихоб кунед, ба кӣ» keeps the Russian order and its comma.

**Change:** conversations.delete_chat_q -> «Сӯҳбатро нест мекунед?»; conversations.delete_q -> «Паёмро нест мекунед?»; conversations.choose_whom -> «Сӯҳбатро интихоб кунед» (likely). At 320 the chat question takes two lines.


## conversations B

### T4 (fix)

**Where:** conversations/chat, states group and evening  
**File:** `docs/design/app/screens/conversations/b-chat.js:109 and 105`

The family group's header says 'Участников: 7, там 15:07', but Фаррух is in this group and is in Moscow, so 'там' is not true for the group and does not say whose time it is. In the evening chat with Оча, 'в сети 1 ч назад, там 23:40' puts the important fact last, in the same place and grey as in the daytime.

**Change:** Line 109: remove V.clock(C, e] from the group's subtitle, so only the number of members stays, and delete the group branch of V.clock in 0-shared.js:140-143. Line 105: when V.night(p, W.now) is true, put the clock first: [V.clock(C, p), cut ? '' : K.seen(p)], giving 'там 23:40, в сети 1 ч назад'. By day keep today's order.

### T6 (fix)

**Where:** conversations/send-photo, state file  
**File:** `docs/design/app/screens/conversations/b.css:36-37 and docs/design/app/screens/conversations/b-photo.js:42`

About three quarters of the page is empty. The file line is pushed down to the caption field and has no size under its name; the size is only on the button. The photo version of the same page starts at the top, so this one looks unfinished rather than calm.

**Change:** Delete b.css lines 36 and 37, so the file stands where the photo stands, right under the header. In b-photo.js:42 show the size under the name ('180 КБ', class meta t-num). K.file hides the size in state 'here', so either let K.file take showSize: true, or write that line here. The button stays 'Отправить, 180 КБ'.

### W4 (fix)

**Where:** conversations/chat recording, conversations/send-photo, at night (22:40, there 00:40)  
**File:** `docs/design/app/screens/conversations/b-chat.js:412`

A text at night asks whether to wait for the morning. A voice message and a photo at the same minute went at once with no question. The night call sheet says «Голосовое подождёт до утра», and the voice recorded from it had state sent a second later, so the sentence is untrue.

**Change:** Move the night check from submit() (line 502) into one function used by submit(), voice() and the send in b-photo.js:64. Keep the voice or photo in v.waiting, open conversations/late, and in its choose() (b-over.js:236) send v.waiting with the text. When recording is opened from people/call-late set B.view(id).tonight = 'morning' first, because that sheet has already asked.

### W6 (fix)

**Where:** conversations/chat, recording  
**File:** `docs/design/app/screens/conversations/b-chat.js:617`

Going back in the middle of a recording, or tapping the phone button in the header, throws the recording away. On return the field is empty and nothing says so. Text drafts and edits survive the same move, so people will expect this one to survive too.

**Change:** In the painted listener, when to is not the chat and rec exists, store v.recDraft = { seconds } instead of only rec = null. On return show the composer in the stopped state: length, play, «Удалить» and Send. Drop it without a word only if it is shorter than one second.

### A4 (fix)

**Where:** conversations/chat, recording, held or hands-free  
**File:** `/home/user/Sakina/docs/design/app/screens/conversations/b-chat.js:265 and :440 (same line in kit/kit.js:530)`

The recorder's clock sits in role="status" and is rewritten five times a second (18 page changes counted in 3 s). A blind person's screen reader will read the seconds aloud, and the microphone records that into the voice message.

**Change:** In both places replace role="status" with role="timer" aria-live="off", keeping the aria-label. In tick() write time.textContent only when the text differs.

### A7 (fix)

**Where:** conversations/chat: sending, failed, a new message; and people/call when it is answered  
**File:** `/home/user/Sakina/docs/design/app/screens/conversations/b-chat.js:652 (and /home/user/Sakina/docs/design/app/screens/people/b-call.js:74)`

Nothing is announced when a message is sent, fails, or arrives: the chat has no live region at all. When a call is answered, the status role is removed at that very moment, so a person who cannot see the screen is not told that the talk began.

**Change:** Add one hidden <p class="sr" role="status"> to the chat page, outside the message list, and write into it when a state changes: «Отправлено», «Не отправлено», or the author and text of a new message, in three languages. In people/call keep one such line across states and write «Разговор начался» on answering.

### A8 (fix)

**Where:** conversations/chat, every message  
**File:** `/home/user/Sakina/docs/design/app/screens/conversations/b-chat.js:200`

Each bubble takes focus and opens a menu, but has no role and no name. In a chat with one person nothing says whose words these are, and nothing says that a menu opens.

**Change:** In tag() next to tabIndex set aria-label to author, time, text or kind, state ("Оча, 12:41: ...", "Вы, 13:06: ..., не отправлено"), aria-haspopup="dialog", and role="button"; use role="group" when the bubble holds its own buttons or a quote link, so those stay reachable.

### F5 (fix)

**Where:** conversations/chat, a group where only admins write  
**File:** `docs/design/app/screens/conversations/b-chat.js:37`

I set 'Кто пишет: Админы' for Бригада, Химки, where Nekruz is not an admin. people/room shows the rule, but the chat still offers the field, the clip and the microphone. Once the rule exists, whatever is written there will be refused.

**Change:** In mine(e), for a group return true only if S.people.rule(e,'write') is 'all' or S.people.role(e) is owner or admin. In foot() (line 252), when a group is not writable return K.composer({state:'closed'}), not the mute button. Add the state 'readonly' (brigada). Change kit.readonly to 'Писать могут только админы'.

### F7 (fix)

**Where:** conversations/attach default, conversations/viewer, conversations/chat  
**File:** `docs/design/app/screens/conversations/b-over.js:191`

The sheet offers 'Фото или видео', but nothing can show a video: no bubble, no still, no player, no line in you/data or you/storage. The server takes videos to 64 MB and the present app sends and plays them (apps/mobile .../media_bubble.dart:169).

**Change:** Draw video. K.photo gets video:true with a play mark, length and size ('0:34, 8,2 МБ'), the states away, loading, here and failed, and a play and pause bar in conversations/viewer. Add a sample to one chat and the line 'Видео' to the bill in you/b-data.js:62 and to you/storage. If it must wait, the row says 'Фото' and needs says so.

### F8 (fix)

**Where:** conversations/chat after sending from conversations/send-photo  
**File:** `docs/design/app/screens/conversations/b-photo.js:70`

I sent a photo 'Без сжатия, 3,1 МБ'. It appears with a small clock and nothing more: no count of what has gone and no way to stop it. On a slow line that is minutes of nothing and money that cannot be saved. docs/BACKLOG.md B4 and B5 ask for both.

**Change:** Send with state 'uploading'. K.photo and K.file draw the own picture clear, with the same chip as a download: '1,2 / 3,1 МБ' and a cross that stops it and removes the message. Offline it reads '3,1 МБ' with the clock. A failed upload keeps 'Не отправлено. Повторить'. The kit has the chip already in the loading state.

### F9 (fix)

**Where:** conversations/send-photo file; conversations/chat composer  
**File:** `docs/design/app/screens/conversations/b-photo.js:30`

No state says that something is too big. The server refuses files over 100 MB, videos over 64, photos over 12, text over 4096 letters and captions over 1024. I sent 5000 letters without a word. A refused text comes back without its number, so in the real app it would stay 'sending' for ever.

**Change:** Add the state 'too-big' to send-photo: the file's row, 'Файл 140 МБ. Отправить можно до 100 МБ.', button disabled. Caption maxlength 1024. In the composer show the letters left from 3900 on, and at 4096 turn send off with 'Слишком длинно для одного сообщения'.

### F10 (fix)

**Where:** conversations/chat group  
**File:** `docs/design/app/screens/conversations/b-chat.js:181`

The server writes a line when a group is made or renamed and when people are added, leave or are removed. The design draws every one as '{who} теперь в группе'. I added Умед, renamed the group and joined another: no line appeared. people/leave promises 'Остальные увидят, что вы вышли'. Someone removed while reading sees nothing explained.

**Change:** Pick words by m.system: created; added one ('{by}: добавлен(а) {who}' or a form without gender); added several ('Новых участников: {n}'); left; removed; renamed ('Теперь группа называется «{title}»'). people/add, create-group edit, leave and join push such a line. Add the state 'removed': the thread stays, the foot reads 'Вы больше не в этой группе'.

### F11 (fix)

**Where:** conversations/chat with Оча, opened from people/calls  
**File:** `docs/design/app/screens/conversations/b-chat.js:177`

Calls shows two missed calls from Оча at 12:38. I tapped the row and her chat has nothing between 09:02 and 12:40. LESSONS.md, People 5, says most people look for a missed call in the chat first. No brief gives a reason for leaving it out.

**Change:** Draw a call as an item in the thread: icon and 'Пропущенный звонок, 12:38' or 'Звонок, 12 мин', with a phone button that goes to S.people.callRef. Fill it from S.people.calls for that person and add the words to conversations/0-words.js. If the owner leaves calls out for now, write the reason in the brief.

### F24 (fix)

**Where:** conversations/chat, the microphone when the phone does not allow it  
**File:** `docs/design/app/screens/conversations/b-chat.js:436`

people/scan has a page for a camera that is not allowed. The first voice message makes the phone ask about the microphone, and if the answer is no there are no words for it. The button would seem broken.

**Change:** Add the state 'no-mic': a sheet 'Нет доступа к микрофону', 'Разрешите микрофон в настройках телефона, чтобы записывать голосовые.', button 'Открыть настройки', built like people/scan denied. After permission is first given, the press does not start a recording; the person presses again.

### W13 (polish)

**Where:** conversations/chat, new, after the chat was deleted  
**File:** `docs/design/app/screens/conversations/b-chat.js:144`

Delete a chat, open the same person again: «Вы ещё не писали друг другу». They have, and the person knows it.

**Change:** Remember deleted chats when the delete runs (view(id).wiped = true). In quietNew, if wiped, use a new key: ru «Здесь пока пусто», tg to the copy desk, en «Nothing here yet».

### W18 (polish)

**Where:** conversations/late, person seen minutes ago  
**File:** `docs/design/app/screens/conversations/b-over.js:224`

The sheet says «Наверное, уже спят» about Зарина, whose header shows she was in the app 5 minutes ago.

**Change:** Skip the question when the person was seen less than 30 minutes ago: add that to the condition beside lastSeen !== 'online' in b-chat.js:502.

### W19 (polish)

**Where:** conversations/chat «Оила», default  
**File:** `docs/design/app/screens/conversations/b-chat.js:603`

«Пулро бегоҳ мефиристам» from 13:05 keeps its clock the whole session while the phone is online and later messages get ticks in a second. After sending the failed one again, sign-out still warns «Не отправлено сообщений: 1».

**Change:** On mounting the chat in any state but offline, call deliver(id, n) for every message from me with state sending and no later, not only for those marked offline.


## people A

### T3 (fix)

**Where:** people/new-chat default, people/room and people/add member lists  
**File:** `docs/design/app/screens/people/a-shared.js:9`

Under 'Недавние' six of six rows end with 'там 15:07', in the same grey as last seen. The same figure repeated on every row says nothing about anyone, so the two time zones look like a label stuck on, and the one case that matters, that it is night there, would look the same.

**Change:** In lists, show the clock only when it is night for that person: A.presence = (k, p, offline, always) => [offline ? '' : k.seen(p), always || S.conversations.night(p, S.world.now) ? k.clock(p) : ''].filter(Boolean).join(', '). Pass true from people/a-person.js:55, so a person's own page always shows it. Leave a-new-chat.js:24, a-room.js:20 and a-make.js:73 without it.

### W8 (fix)

**Where:** people/leave, channel opened from Explore  
**File:** `docs/design/app/screens/people/a-room.js:185`

Leave a channel that was opened from Explore: you land in Чаты with the right message. Tap «Обзор» and the channel's page is still there with «Без звука» and «Отписаться», as if nothing had happened.

**Change:** In leave(), before c.tab('chats'), remove from every tab's stack all entries whose params.id is this room: for each key of S.state.stacks, filter the stack; if only the root or nothing is left, set it to undefined.

### W11 (fix)

**Where:** people/add, one person refused  
**File:** `docs/design/app/screens/people/a-make.js:48`

The page says «Шаҳло Ғафурова вступает в группы только по приглашению. Отправьте ссылку.» The button «Отправить ссылку» sends nothing: it opens the QR page, where a second «Отправить ссылку» opens the phone's share list. Шаҳло has to be found again by hand.

**Change:** Make the button open her chat with the group's link already in the field: an act that sets the chat draft of the refused person to P.link(room) and goes to conversations/chat?id=${no}. The person presses Send there. Keep the label.

### A9 (fix)

**Where:** people/person, people/room; the actions live in conversations/row-menu  
**File:** `/home/user/Sakina/docs/design/app/screens/people/a-person.js:89 and /home/user/Sakina/docs/design/app/screens/people/a-room.js:63, :79`

Pin, mark read, archive, take out of the archive, delete a chat and choose several can be reached only by a 0.4 s hold in which the finger moves less than 8 px, or by a swipe. A person with a tremor cannot do that. The conversations brief left out a 'more' button because these are 'on the person's page', but only Mute is there.

**Change:** In the section with S.peopleA.muteRow add rows, using the words and actions row-menu already has: pin or unpin, to or from the archive, and on people/person also a red row that opens conversations/delete-chat?id=<id>.

### F17 (fix)

**Where:** people/add default, people/join group  
**File:** `docs/design/app/screens/people/a-make.js:41`

Whoever is added can read everything written before them: the server's history has no start for new members. I joined Тӯйи Мадина and read that morning's messages. Neither the person who adds nor the people who wrote are told.

**Change:** When a room is given and it is a group, addFoot says above the button 'Новые участники увидят и старые сообщения.' If the owner decides they should not see them, add 'History from the day of joining' to needs and say nothing.

### R5 (fix)

**Where:** people/leave group, channel, owner, and the snack after it  
**File:** `docs/design/app/screens/people/0-words.js:150`

«Выйти из «Оила»?» and «Вы вышли из «Бригада, Химки»» have a name in the wrong case straight after a preposition. Names are not declined here, so the sentence needs a noun to carry the case.

**Change:** ru only. people.leave.group_title (150): «Выйти из группы «{name}»?». channel_title (153): «Отписаться от канала «{name}»?». owner_title (159): «Кому передать группу «{name}»?». left (163): «Вы вышли из группы «{name}»». unsubscribed (164): «Вы отписались от канала «{name}»». Seen at 320: all fit in two lines.

### R6 (fix)

**Where:** people/new-chat none and results, people/scan denied  
**File:** `docs/design/app/screens/people/0-words.js:43`

The username is «@имя» in People («по точному @имени», «Найти по @имени») but «Имя пользователя» in Profile and in chat search. A person cannot tell it is the same thing. «Не найдёт кто попало» is also rude slang and hard for a second-language reader.

**Change:** ru. new.exact (37): «Имя пользователя @{handle}». new.none_body (43): «Остальных находят по имени пользователя, например @umed_k, или по QR-коду. По обычному имени вас чужие не найдут.» new.none_handle_title (44): «Имени @{handle} нет в Сакине». new.none_handle_body (45): «Проверьте буквы: имя пользователя пишут латиницей, от 5 знаков.» scan.denied_body (54): «Разрешите доступ к камере в настройках телефона или найдите человека по имени.» scan.by_name (56): «Найти человека».

### R13 (fix)

**Where:** people/explore offline  
**File:** `docs/design/app/screens/people/0-words.js:208`

«Список за 12:58» is wrong: «за» goes with a day or a month, not a clock time. Every other offline line says «Обновлено в 12:58».

**Change:** people.explore.offline ru: «Нет связи. Список за {time}, поиск пока не работает.» -> «Нет связи. Список обновлён в {time}, поиск пока не работает.»

### R15 (fix)

**Where:** people/invite app  
**File:** `docs/design/app/screens/people/0-words.js:142`

The inviter sees «Код, если спросят: NEKRUZ5K», but the friend is asked for the «Код приглашения». On the phone to each other they need one name for it.

**Change:** people.invite.code ru: «Код, если спросят: {code}» -> «Код приглашения: {code}»; en: 'Code, if asked: {code}' -> 'Invite code: {code}'.

### R16 (fix)

**Where:** people/scan other  
**File:** `docs/design/app/screens/people/0-words.js:51`

«Это посторонний код. Нужен тот, что показан в профиле, группе или канале.» «Посторонний» is said about people who may not enter, and the second sentence is long for someone holding up a camera.

**Change:** people.scan.other ru -> «Этот код не из Сакины. Нужен код человека, группы или канала.»; en -> 'This code is not from Sakina. You need the QR code of a person, group or channel.'

### R17 (fix)

**Where:** people/calls empty  
**File:** `docs/design/app/screens/people/0-words.js:174`

«…кому вы звонили и кого пропустили» says you missed or let through a person, not a call.

**Change:** people.calls.empty_body ru -> «Здесь будет видно, кому вы звонили и чьи звонки пропустили.»; en -> 'You will see here who you called and whose calls you missed.'

### J1 (fix)

**Where:** people/leave channel, people/room channel; reached from conversations/row-menu  
**File:** `docs/design/app/screens/people/0-words.js:93, :153, :164`

Hold the channel row in the chat list and tap «Аз канал баромадан». The dialog it opens has two buttons, «Обунаро бекор кардан» and «Бекор»: both say cancel, and neither repeats the words just tapped. Someone who wants to stay has to work out which cancel is safe.

**Change:** people.room.unsubscribe: «Обунаро бекор кардан» -> «Аз канал баромадан» (sure). people.leave.channel_title: «Обунаи «{name}»-ро бекор мекунед?» -> «Аз канали «{name}» мебароед?» (likely). people.leave.unsubscribed: «Обунаи «{name}» бекор шуд» -> «Шумо аз «{name}» баромадед» (likely). Drawn: the title drops from three lines to two.

### J7 (fix)

**Where:** people/new-chat none, when an @name is not found  
**File:** `docs/design/app/screens/people/0-words.js:45`

The hint says «аз 5 аломат зиёд», more than 5 characters. The rule, the Russian and you/username all say at least 5. A person with a five-letter @name is told it cannot exist.

**Change:** people.new.none_handle_body: «Ҳарфҳоро санҷед: @ном бо ҳарфҳои лотинӣ, аз 5 аломат зиёд.» -> «Ҳарфҳоро санҷед: @ном бо ҳарфҳои лотинӣ, на камтар аз 5 аломат.» (sure).

### J8 (fix)

**Where:** people/new-chat first, results  
**File:** `docs/design/app/screens/people/0-words.js:38, :41`

«бо онҳо менависед» and «бо ҳам нанавиштаед» copy the Russian «с которыми переписываетесь». In Tajik you write «ба» someone; «бо» makes it «write by means of them». conversations.new_title already has it right: «ба ҳамдигар нанавиштаед».

**Change:** people.new.stranger: «Ҳанӯз бо ҳам нанавиштаед» -> «Ҳанӯз ба ҳамдигар нанавиштаед» (sure). people.new.first: «Ин ҷо онҳое пайдо мешаванд, ки бо онҳо менависед ё дар як гурӯҳед.» -> «Ин ҷо касоне пайдо мешаванд, ки ба онҳо менависед ё бо онҳо дар як гурӯҳед.» (sure).

### J10 (fix)

**Where:** people/calls default, offline  
**File:** `docs/design/app/screens/people/0-words.js:167, :168`

Under Farrukh's name: «Аз шумо, 1 дақ», «from you, 1 min»; under Zarina's: «Ба шумо, 12 дақ», «to you». Nothing says call, so the small arrow has to do all the explaining.

**Change:** people.calls.out: «Аз шумо, {min} дақ» -> «Занг задед, {min} дақ»; people.calls.in: «Ба шумо, {min} дақ» -> «Занг заданд, {min} дақ» (likely). The verb ending says who called. Put \u00a0 between {min} and «дақ». Stays on one line at 320; the longer «Ба шумо занг заданд» does not.

### J12 (fix)

**Where:** people/call calling, talking, weak, lost; people/add  
**File:** `docs/design/app/screens/people/0-words.js:101, :183, :189`

The red button says «Тамом», «finished», as if reporting that the call is over. «Идома» is the noun «continuation». The weak-signal button takes two lines at both 320 and 360, with «кардан» alone on the second.

**Change:** people.call.end: «Тамом» -> «Тамом кардан»; people.add.next: «Идома» -> «Идома додан»; people.call.weak_do: «Тамом карда, паёми овозӣ сабт кардан» -> «Тамом карда, овоз сабт кардан», one line at 320 (all likely).

### J14 (fix)

**Where:** people/person, people/invite against conversations/message-menu  
**File:** `docs/design/app/screens/people/0-words.js:21, :22`

Copy is «Нусха бардоштан» in a chat and «Пайвандро нусха гирифтан» on a person's page, with two different confirmations. «Нусха» also takes «аз», not «-ро».

**Change:** people.copy_link: «Пайвандро нусха гирифтан» -> «Аз пайванд нусха бардоштан»; people.link_copied: «Пайванд нусха шуд» -> «Нусха бардошта шуд» (likely).

### J15 (fix)

**Where:** people/explore none, people/room owner, people/calls empty, people/new-chat; conversations/search none  
**File:** `docs/design/app/screens/people/0-words.js:28, :33, :79, :175, :207; docs/design/app/screens/conversations/0-words.js:69`

Find someone is «Ҷустуҷӯи одам», «Одамеро ёфтан» and «Одамро ёфтан» on different screens. «Одамонро илова кардан» and «Одамро интихоб кардан» put «-ро» on people nobody has named yet, so they read as the people and the person.

**Change:** people.new.find, people.explore.none_do and conversations.find_person -> «Одам ёфтан»; people.room.add -> «Одам илова кардан»; people.calls.empty_do -> «Одам интихоб кардан»; people.new.invite «Даъват кардани каси нав» -> «Одами нав даъват кардан» (all likely).

### J18 (fix)

**Where:** people/scan other  
**File:** `docs/design/app/screens/people/0-words.js:51`

After scanning a shop's QR code the screen says «Ин коди дигар аст», «this is another code». It does not say the code is not Sakina's, which is the point of the state.

**Change:** people.scan.other -> «Ин QR-коди Сакина нест. Коде лозим, ки дар профил, гурӯҳ ё канал нишон дода мешавад.» (likely).

### J19 (fix)

**Where:** people/person default, in-room, stranger  
**File:** `docs/design/app/screens/people/0-words.js:62, :63`

«Гурӯҳҳои умумӣ» means general or public groups. Russian «общие» has both senses and the wrong one was taken; over a family group it reads as if it were open to everyone.

**Change:** people.person.shared -> «Гурӯҳҳои муштарак»; people.person.no_shared -> «Гурӯҳи муштарак нест.» (likely, question 21).

### J22 (fix)

**Where:** people/create-channel, link too short; people/explore default; people/leave delete  
**File:** `docs/design/app/screens/people/0-words.js:132, :157; docs/design/app/screens/people/0-base.js:21`

Three sentences are Russian underneath. «Аз 5 аломат: …» is «from 5 characters» with nothing after it. «Дастурҳо, ки оча менавишт» needs «-е» before «ки». «Аз ҳамаи обуначиён нест мешавад» is «у всех».

**Change:** people.channel.link_short -> «На камтар аз 5 аломат лозим: ҳарфҳои лотинӣ, рақамҳо ва _. Аввалаш ҳарф.» (likely). Channel text at 0-base.js:21 -> «Дастурҳое, ки оча менавишт» (sure). people.leave.delete_body -> «Канал бо ҳамаи навиштаҳояш барои ҳамаи обуначиён нест мешавад. Онро баргардондан мумкин намешавад.» (likely).

### T12 (polish)

**Where:** people/create-channel default, people/create-group with an empty name  
**File:** `docs/design/app/screens/people/a-make.js:143 and 246-247`

On New channel the button is grey and nothing says why. The example 'Новости нашей улицы' in the name field looks like a name already filled in, so a person sees a filled form and a dead button. Arrival keeps its button lit and says what is missing, and the forward sheet writes 'Выберите, кому' on the button itself.

**Change:** Do as the forward sheet does: while the name is empty, the disabled button says what is needed, 'Напишите название' / 'Номашро нависед' / 'Type a name' (Tajik to be checked by the copy desk), and changes to 'Создать канал' or 'Создать группу' once there is a name. Other reasons, such as a taken link, already have their own text under the field.

### T15 (polish)

**Where:** people/invite default and app, compared with you/qr  
**File:** `docs/design/app/screens/people/a-invite.js:30, 35 and 37`

The same thing, a code to hold up and a link to send, is drawn twice in different ways. The code is 288 wide in You and 248 here, the send button is plain there and filled here, and here 'Заменить ссылку' starts at the left edge under content that is all centred.

**Change:** Use size: 288 at line 30, as in you/qr, and check at 360x640 that the link stays in view. Put the 'Заменить ссылку' row into k.section({ children: ... }), so the gap separates it from the centred block. Keep the filled button here, because sending the link is the job of this page; in you/qr the code itself is, so its plain button is right.

### T16 (polish)

**Where:** people/create-group filled  
**File:** `docs/design/app/screens/people/a.css:20 (add a rule) for the rows made at docs/design/app/screens/people/a-make.js:152`

The crosses that remove people end 15 px short of the right edge of the name field above them (measured: about 329 against 344), so the right side of the page is ragged. Arrival had the same thing and repaired it.

**Change:** Add to a.css: [data-screen='people/create-group'] .row .ib { margin-right: -12px; } as in arrival/a.css:25. The touch area keeps its size.

### W20 (polish)

**Where:** people/new-chat and people/room, largest text at 320  
**File:** `docs/design/app/screens/people/a-shared.js:9`

The line under the name is cut inside the clock: «дар шабака, он ҷо 00:…», «5 дақиқа пеш, он ҷо 0…». The hour there is the part a person needs before writing.

**Change:** Let this line wrap: give rows whose sub comes from A.presence the class two on .row-sub (kit.css:34, two lines) so nothing is cut at --ts 1.5.

### R22 (polish)

**Where:** people/leave owner, delete and alone; people/room channel; people/room-who; people/join offline; snacks after block and after replacing a link  
**File:** `docs/design/app/screens/people/0-words.js:160`

«Выберите его и выходите» sounds like being told to get out. «Больше не сможет вам писать» has no subject. «Каждый может привести своих» and «Ссылка никуда не денется» are idioms a second-language reader may take literally.

**Change:** ru. leave.owner_body (160) «Группе нужен владелец. Выберите, кто им станет.»; leave.delete_body (157) «Он исчезнет у всех подписчиков вместе с записями. Вернуть его будет нельзя.»; leave.alone_body (162) «Кроме вас, здесь никого нет. Группа и вся переписка исчезнут.»; person.blocked_snack (68) «Человек заблокирован»; room.add_all (90) «Каждый может добавить знакомых»; room.privacy (95) «Список подписчиков видят только админы.»; join.offline_body (224) «Без интернета приглашение не открыть. Ссылка будет работать и позже.»; invite.replaced (146) «Ссылка новая. Старая больше не работает.»

### R24 (polish)

**Where:** English on people/person, people/new-chat none, people/explore, people/invite, people/create-channel  
**File:** `docs/design/app/screens/people/0-words.js:146`

Some English is translated or harsh: 'New link made, the old one is dead', 'That is why not just anyone can find you', 'People decide by it', a button 'Write'.

**Change:** en. invite.replaced (146) 'The link is new. The old one no longer works.'; new.none_body (43) 'Everyone else is found by username, for example @umed_k, or by QR code. Strangers cannot find you by your name.'; new.exact (37) 'Username @{handle}'; channel.about_hint (124) 'One sentence. People read it before subscribing.'; person.write (59) 'Message'; explore.open (202) 'Public channels'; explore.none_body (206) 'Try a shorter word. Only channels are listed here.'

### J25 (polish)

**Where:** people/new-chat, create-group, create-channel, channel: all offline states  
**File:** `docs/design/app/screens/people/0-words.js:46, :47, :118, :129, :213; docs/design/app/screens/conversations/0-words.js:110`

When the network returns, Arrival and You say «Вақте пайдо шавад, …» as people speak. People says «баъди пайвастшавӣ», office language, five times. Conversations has a third form, «Баробари пайдо шудани алоқа».

**Change:** people.new.offline -> «Алоқа нест. Ба онҳое, ки дар рӯйхатанд, нависед: вақте алоқа пайдо шавад, мерасад.»; people.new.offline_handle -> «Вақте алоқа пайдо шавад, @{handle}-ро меҷӯем.»; people.make.offline -> «Алоқа нест. Вақте пайдо шавад, сохтан мумкин мешавад.»; people.channel.link_offline -> «Вақте алоқа пайдо шавад, пайвандро месанҷем.»; people.channel.offline -> «Алоқа нест. Вақте пайдо шавад, навиштаҳо меоянд.»; conversations.waits_network -> «Вақте алоқа пайдо шавад, меравад» (all likely).


## people B

### T2 (fix)

**Where:** people/scan, default and other  
**File:** `docs/design/app/screens/people/b-scan.js:13 and docs/design/app/screens/people/b.css:10`

The camera is an empty blue rounded square on black with the word 'Образец'. It looks like a picture that failed to load. When you tap through, the empty square lights up and a stranger's page opens, though nothing was ever in front of the camera. In state other the page says 'Это посторонний код' about an empty square.

**Change:** Put a drawn view inside .people-scan-window before the chip: a light phone shape, tilted about 6 degrees and cut off by the bottom edge, holding kit.qr('https://sakina.tj/farrukh_s', { size: 120 }). In state other, draw a QR code on a plain paper sheet instead of a phone. Mark the window with four corner brackets, 32 by 4 px in --on-viewer, and set border-radius 0 and overflow hidden. Keep the 'Образец' chip inside the brackets. I tried this in an override and it reads as a camera at once.

### W12 (fix)

**Where:** people/call, calling and talking  
**File:** `docs/design/app/screens/people/b-call.js:70`

The only way out of a call is «Завершить». A person on the line with Оча cannot open the chat to read the address or see the photo she just sent, and there is no back control on the page.

**Change:** Add a back button to the header (kit.header with back, no title) for calling and talking. It leaves the call running and shows a one-line bar above the tab bar and under the chat header: «Звонок, Оча, 0:42», which opens the call again. If the owner says no to this, leave the page as it is.

### A3 (fix)

**Where:** people/call: weak at 320x568 with text 1.5; weak and no-answer at 780x360  
**File:** `/home/user/Sakina/docs/design/app/screens/people/b.css:27`

In Russian on iOS at 1.5 the call clock and megabytes are off the screen; in Tajik on Android the megabytes line is cut in half. Turned, 'weak' shows half a face with no name and no clock, and 'no answer' does not show the words that there was no answer.

**Change:** In the max-height 639px block set .people-call > .av { --av-d: max(0px, calc(112px - (var(--ts) - 1) * 224px)); } and padding-top 8px for .banner + .body > .people-call. Add @media (orientation: landscape) and (max-height: 480px): make .page[data-screen="people/call"] a grid (grid-template: auto 1fr / 1fr 1fr), banner across both columns, .body in row 2 left, .foot in row 2 right with align-self: end. Both were tried and show name, clock and megabytes.

### A15 (fix)

**Where:** people/scan, you/qr and arrival/language on a turned phone, 780x360  
**File:** `/home/user/Sakina/docs/design/app/screens/people/b.css:10; /home/user/Sakina/docs/design/app/screens/you/a.css:15; /home/user/Sakina/docs/design/app/screens/arrival/a.css:36, :39`

The scan page shows an empty window while the instruction and the button are below the edge. My QR code is cut at the bottom, so nobody can scan it. On the first page English is below the edge.

**Change:** Under @media (orientation: landscape) and (max-height: 480px): .people-scan-window { width: 150px; height: 150px; }; the code in .you-qr { width: auto; height: calc(100dvh - 150px); }; .arrival-langs > .row { min-height: 56px; } and .arrival-lang .sakina-mark { width: 56px; height: 56px; }. All three were tried and fit.

### F2 (fix)

**Where:** people/room, states channel and own-channel  
**File:** `docs/design/app/screens/people/a-room.js:65`

'Кто подписан, видят только админы канала.' is false. The server gives any subscriber the full member list (services/api/src/routes/chats.ts:207) and sends the first 64 with every chat list. The needs line does not mention it. The admin's own page has no subscriber list either.

**Change:** Remove the foot people.room.privacy until the server hides subscribers. Add to needs at line 36: 'A channel hides its subscribers from everyone but admins: the member list and the chat list both give them away today.' When it is built, add a row 'Подписчики, 184' to own-channel that opens the list, and bring the sentence back.

### F4 (fix)

**Where:** people/person stranger, people/channel, conversations/message-menu theirs  
**File:** `docs/design/app/screens/people/a-person.js:72`

A person can block but cannot report a stranger, a message or an open channel. people-brief.md:190 leaves it out until somebody reads reports. Both shops ask for reporting wherever strangers can write to each other, and docs/BACKLOG.md I2 asks for it too.

**Change:** Add a row 'Пожаловаться' beside 'Заблокировать' on people/person (stranger and blocked), at the end of people/channel, and as the last row of the message menu for other people's messages. One sheet: four reasons and 'Отправить'. needs: 'A place reports go to, and a person who reads them.'

### F12 (fix)

**Where:** people/call talking and ended; you/data default  
**File:** `docs/design/app/screens/people/b-call.js:11`

A call of 4:12 is shown as 1,3 MB. A phone both sends and receives, so docs/CALLS.md's 40 kbps is 36 MB an hour, or 2,5 MB. The brief halves it by mistake. you/data has no line for calls, though people-brief.md:443 says it does. The 53 minutes in the sample list would cost about 32 MB, as much as the whole month shown.

**Change:** Change the divisor in used() from 10 to 5 (0,2 MB for every 20 seconds, 36 MB an hour) and correct people-brief.md:480. Note for the build: show measured bytes, sent plus received. Add the line 'Звонки' to the bill in you/b-data.js:62 with 32 MB, and raise the month to 66 in world.js:81 and in the sums.

### F16 (fix)

**Where:** people/join group and expired; people/invite default  
**File:** `docs/design/app/screens/people/b-join.js:24`

Three sentences are untrue. 'Приглашает Зарина' prints the group's owner; one link serves everyone, so nobody knows who sent it. 'Кто откроет ссылку, сразу окажется в группе' contradicts the next screen, which asks 'Вступить'. 'Её заменили' would also be shown for a mistyped link.

**Change:** In 0-words.js:217 change people.join.by to 'Владелец: {name}'. Lines 137 and 139: 'По ссылке в группу может вступить любой.' and 'По ссылке на канал может подписаться любой.' Line 228: 'Её могли заменить. Попросите новую у того, кто прислал.' Change the Tajik and English to match.

### R3 (fix)

**Where:** people/calls default and offline  
**File:** `docs/design/app/screens/people/0-words.js:167`

Under one named person the list says «Вам звонили, 12 мин». «Вам звонили» is what phone operators send about a missed call, and it is plural beside one name. A call that was answered reads as a missed one.

**Change:** people.calls.out (line 167) ru: «Вы звонили, {min} мин» -> «Исходящий, {min} мин»; en: 'You called, {min} min' -> 'Outgoing, {min} min'. people.calls.in (line 168) ru: «Вам звонили, {min} мин» -> «Входящий, {min} мин»; en: 'Called you, {min} min' -> 'Incoming, {min} min'. They then match «Пропущенный».

### A18 (polish)

**Where:** people/call, ended  
**File:** `/home/user/Sakina/docs/design/app/screens/people/b-call.js:126`

The page with the length and the cost of the call leaves by itself after 2.5 seconds. With large text or a screen reader it is gone before it is read.

**Change:** Wait 5000 ms instead of 2500, and do not leave while the page is touched or a control in it has focus.


## you

### T7 (fix)

**Where:** you/data default, near and over; you/profile default  
**File:** `docs/design/app/screens/you/b-data.js:8-10 and 16, docs/design/app/data/world.js:81`

The call screen shows a call of 4:12 costing 1,3 МБ, and the call list holds 53 minutes, about 16 МБ at that rate. The month's bill lists only photos, voice messages, files and text and adds up to 34 МБ. This page exists so he can trust the figure, and it leaves out something the app itself just charged him for.

**Change:** Add calls to the three sample months and keep the near and over totals: MONTH calls 16 (total becomes 50), NEAR photos 105 and calls 16 (total stays 186), OVER photos 117 and calls 16 (total stays 204). Line 16: used = photos + voice + files + calls. Add a line 'Звонки' / 'Зангҳо' / 'Calls' to the bill after voice messages. In world.js:81 set usage.month to 50 and add calls: 16, so the profile row says '50 из 200 МБ'. Hide the line until calls ship, together with the Calls tab.

### W7 (fix)

**Where:** you/sign-out, with unsent messages  
**File:** `docs/design/app/screens/you/a-sign-out.js:37`

The dialog says about the unsent messages «Если выйти сейчас, они пропадут». After «Всё равно выйти» and signing in again both are still in «Оила», one with its «Повторить». The warning is not true.

**Change:** In out(), before S.arrival.land(...), go through Sakina.world.messages and mark every message from me with state failed or sending as gone (Sakina.conversations.set(chat, n, { gone: true })), so the chat and its row show the last message that was really sent.

### F3 (fix)

**Where:** you/edit default; no such screen exists  
**File:** `docs/design/app/screens/you/a-edit.js:73`

Nowhere can a person delete their account, and no document mentions it. As I know the shop rules, Apple and Google both require this inside an app that creates accounts, so the app would be refused.

**Change:** Add a danger row 'Удалить аккаунт' in its own section under the email row. It opens a new dialog you/delete-account that says what disappears, what stays in other people's chats and that it cannot be undone, and asks for a code from the email. needs: 'Deleting an account.' Add it to SCREENS.md.

### F6 (fix)

**Where:** you/privacy-choice seen; conversations/chat new; people/room member  
**File:** `docs/design/app/screens/people/a-shared.js:9`

The sheet says 'Кто не видит вас, того не видите и вы'. I chose «Никто» and Оча was still 'в сети'. The usual answer is «Мои собеседники», yet Алишер, 'Вы ещё не писали друг другу', is shown 'в сети' in the chat, on his page and in the member list.

**Change:** Use one function for presence in A.presence and in conversations/b-chat.js:105. It returns no last seen when S.prefs.privacy_seen is 'nobody', or when it is 'known' (the default) and there is no chat with that person. Алишер then shows only @alisher_usto. Write the rule in you-brief.md: a собеседник is someone you have a chat with; sharing a group is not enough.

### F13 (fix)

**Where:** you/notifications default  
**File:** `docs/design/app/screens/you/b-notifications.js:17`

needs says 'The rest is decided on the phone'. It is not. The server sends one general line, always in Tajik (worker.ts:65), that names nobody and ignores mute. So the kinds, the quiet night and 'Если выключить, видно только имя' cannot work yet.

**Change:** Replace needs with: 'A push project from the owner; the alert in the reader's language; mute respected on the server; code on both phones that reads the message and rewrites the alert before it is shown. Until then only the first switch is shown.' Add the same kind of needs to arrival/b-notifications.js, which has none.

### F18 (fix)

**Where:** you/profile default, an account without @name  
**File:** `docs/design/app/screens/you/a-profile.js:23`

Every new account starts without an @name, and without it nobody can find that person. I removed the sample's @name: the profile says nothing about it. The only warning is on you/username, two pages down. If nobody has a name, 'Найти человека' finds no one.

**Change:** When me.handle is empty, show in its place 'Придумайте @имя, чтобы вас нашли', in the link colour, going to you/username. Add the state 'no-handle'. After F1 this is what a new person sees.

### F19 (fix)

**Where:** you/profile unnamed  
**File:** `docs/design/app/screens/you/a-0-words.js:28`

The page says 'Без имени. Так вас видят в чатах.' That is false: people see the start of the email address, because the server uses it as the name (auth.ts:137). It is also the one fact that would make a person add a name.

**Change:** In this state show the name the server uses, 'nekruz', as the title, and under it 'Так вас видят в чатах. Это начало вашей почты.' Keep the button 'Добавить имя'. Keep the grey picture.

### F22 (fix)

**Where:** you/device one and others  
**File:** `docs/design/app/screens/you/b-0-words.js:88`

'Ваши чаты исчезнут оттуда.' This is true only when that phone is next online. A stolen phone in flight mode keeps every chat, and this is the page a person opens after a theft.

**Change:** Change it to 'Чаты исчезнут оттуда, когда устройство выйдет в сеть. В аккаунте всё останется.' Change the Tajik and English in the same row.

### R7 (fix)

**Where:** you/devices, you/device one, all and offline  
**File:** `docs/design/app/screens/you/b-0-words.js:84`

The red row says «Выйти на всех остальных», the sheet says «Все остальные» and «Выйти на всех». Without the word «устройства» the first meaning is «reach all the other people». Offline, «Выйти здесь можно» points at the phone in the hand, not the device on the sheet.

**Change:** ru. you.devices.others (84): «Выйти на остальных устройствах». you.device.all (87): «Остальные устройства». you.device.offline (89) and you.device.offline_all (90): «Нет связи. Выйти можно, когда она появится.» you.device.end_all (92): «Выйти на этих устройствах».

### R8 (fix)

**Where:** you/sign-out unsent  
**File:** `docs/design/app/screens/you/a-sign-out.js:19`

With one unsent message the text says «Они в чате… они пропадут». With two chats it says «Они в чате «Оча», «Оила»», and in English the quotes break: “Оча», «Оила”. I saw all three.

**Change:** In a-sign-out.js:19 replace .join('», «') with .join(', '). In a-0-words.js:76 you.out.unsent_body: ru «Кому: {chat}. Если выйти сейчас, неотправленное пропадёт.»; en 'To: {chat}. If you sign out now, unsent messages are lost.'; tg 'Ба кӣ: {chat}. Агар ҳозир бароед, паёмҳои нафиристода гум мешаванд.' (Tajik reviewer to confirm).

### R9 (fix)

**Where:** you/data default, near, over  
**File:** `docs/design/app/screens/you/b-0-words.js:25`

«Что загружать само по мобильной сети?» is not grammatical Russian: a thing can load by itself, you cannot «загружать само». The note under it, «Столько это заняло бы», does not say what «столько» is.

**Change:** ru. you.auto (25): «Что загружается само по мобильной сети?». you.auto.foot (29): «Справа указано, сколько бы ушло с {date}. Видео и файлы сами не загружаются.»

### R10 (fix)

**Where:** you/data over  
**File:** `docs/design/app/screens/you/b-0-words.js:17`

«Писать и открывать касанием можно как раньше» is a word-by-word translation. It does not say what is opened or why a touch is needed, at the moment the person worries about money.

**Change:** you.data.over ru -> «Лимит на декабрь закончился. Писать можно как раньше. Фото и голосовые откроются, если на них нажать.»

### J5 (fix)

**Where:** you/profile, edit, qr, sign-out unsent, storage, notifications, device  
**File:** `docs/design/app/screens/you/a-0-words.js:16, :29, :32, :34, :59, :77; docs/design/app/screens/you/b-0-words.js:39, :46, :91`

Same rule as J4, and here both orders sit in one department: «Танзимотро кушодан» but «Кушодани сӯҳбат». The share button is «Фиристодани пайванд» on you/qr and «Пайвандро фиристодан» on people/invite. «Баромадан аз ҳисоб» is Russian word order next to «Аз гурӯҳ баромадан».

**Change:** you.sign_out -> «Аз ҳисоб баромадан» (likely); you.profile.add_name -> «Ном навиштан» (likely); you.edit.pick «Интихоби акс» -> «Акс гузоштан» (likely; «Акс интихоб кардан» breaks into two lines at 320); you.edit.remove -> «Аксро нест кардан» (likely); you.qr.share -> «Пайвандро фиристодан» (sure); you.out.open -> «Сӯҳбатро кушодан» (likely); you.storage.free -> «{size} холӣ кардан» (likely); you.notify.show -> «Огоҳиномаҳоро нишон додан» (likely); you.device.end -> «Аз ин дастгоҳ баромадан» (likely).

### J9 (fix)

**Where:** you/devices default, you/device others  
**File:** `docs/design/app/screens/you/b-0-words.js:84, :87, :92`

The red row reads «Баромадан аз ҳамаи дигарон». «Дигарон» is other people, and the app uses it that way («Дигарон мебинанд, ки шумо баромадед»). On a list of phones it says you are leaving all the other people.

**Change:** you.devices.others: «Баромадан аз ҳамаи дигарон» -> «Аз дастгоҳҳои дигар баромадан» (sure). you.device.all: «Ҳамаи дигарон» -> «Дастгоҳҳои дигар» (sure). you.device.end_all: «Баромадан аз ҳама» -> «Аз ҳамааш баромадан» (likely). All fit at 320.

### J13 (fix)

**Where:** you/notifications denied  
**File:** `docs/design/app/screens/you/b-0-words.js:59`

The manager was right to doubt «намегузаронад»: it means does not conduct or carry across, copied from «не пропускает». The sentence right under it already uses the ordinary word, «иҷозат диҳед».

**Change:** you.notify.denied_title: «Телефон огоҳиномаҳоро намегузаронад» -> «Телефон ба огоҳиномаҳо иҷозат намедиҳад» (likely). Two lines, as now.

### J23 (fix)

**Where:** you/privacy, you/privacy-choice seen, you/data over  
**File:** `docs/design/app/screens/you/b-0-words.js:17, :68, :73`

«Кӣ шуморо намебинад, …» opens as a question; the rest of the app writes «Ҳар кӣ». «Назди шумо шаб аст» is «it is night beside you», from «у вас». «Бо ламс» is feeling by touch, while the app elsewhere says «пахш кунед».

**Change:** you.privacy.seen_foot -> «Ҳар кӣ шуморо намебинад, шумо ҳам ӯро намебинед.»; you.privacy.clock_sub -> «Агар хомӯш кунед, намебинанд, ки дар ҷойи шумо шаб аст»; you.data.over -> «Ҳадди декабр тамом шуд. Навиштан ва бо пахш кушодан мисли пештара мумкин.» (all likely).

### A20 (polish)

**Where:** you/profile and you/appearance, keyboard focus  
**File:** `/home/user/Sakina/docs/design/app/screens/you/a.css:8 and :22`

The focus ring round the profile card is cut off on three sides, and round the two letter buttons for text size at the top.

**Change:** Add .you-me:focus-visible, #phone .you-size .ib:focus-visible { outline-offset: -2px; }.

### R21 (polish)

**Where:** you/about, you/storage, you/data near, over and no limit, you/username taken, you/edit saving, you/devices only  
**File:** `docs/design/app/screens/you/b-0-words.js:103`

Small stumbles. «на сервере Сакина технически может» reads as a server called Sakina. «Хранить не больше: Без лимита» contradicts itself. «Прежний ответ» was never an answer. «Ремесло» is an old-fashioned word for a job.

**Change:** ru. b-0-words.js: about.read_a (103) «…зашифрованы, но Сакина технически может прочитать их на сервере: сквозного шифрования пока нет.»; keep (43) «Сколько хранить»; auto.foot_near (30) «Осталось мало, поэтому сейчас выбрано «Ничего». {date} вернётся ваш прежний выбор. Изменить можно и сейчас.»; auto.foot_over (31) «До {date} само ничего не загружается. Потом вернётся ваш прежний выбор. Изменить можно и сейчас.»; data.no_limit (18) «Лимита нет. Мы только считаем расход.»; devices.only (86) «Других устройств нет.»; about.rules (104) «Правила и политика конфиденциальности». a-0-words.js: username.taken (48) «ремесло» -> «профессию»; edit.saving (41) «Сохраняем».

### J26 (polish)

**Where:** you/blocked, you/privacy, people/person  
**File:** `docs/design/app/screens/you/b-0-words.js:75; docs/design/app/screens/people/0-words.js:65`

«Манъшудагон» is correctly formed but means the forbidden ones, and «Манъ кардан» under a person's name is «forbid». Both can be understood, and neither is clearly what people say.

**Change:** Do not change before a speaker answers questions 17 and 18. Then you.blocked: «Манъшудагон» -> «Рӯйхати сиёҳ», and people.person.block: «Манъ кардан» -> «Бастан» or «Блок кардан», with unblock to match (ask).

### J28 (polish)

**Where:** you/about, against arrival/code and arrival/address  
**File:** `docs/design/app/screens/you/b-0-words.js:97, :99`

An email letter is «нома» and an address «суроға» when signing in, but «мактуб» and «нишонӣ» in About. «Сакина яъне оромӣ» has no verb.

**Change:** you.about.who_a -> «Ҳанӯз навишта нашудааст. Дар ин ҷо номи масъулони барнома ва суроға барои нома меояд.»; you.about.meaning -> «Сакина маънои оромӣ дорад. Нишони боло чорхона аст, равзанаи боми хонаи помирӣ.» (likely). If question 19 chooses «мактуб», change the sign-in words too.


## director (after approval)

### F21 (fix)

**Where:** the tab bar and every header in the first build  
**File:** `docs/design/app/kit/kit.js:225`

Calls and open channels are not built, and the brief says their buttons are not shown until then. Nobody has drawn that app. It has two tabs, a chat header with no action, and no way to start a channel, because the only entry is in Explore. The owner would approve one app and receive another.

**Change:** Add S.build = 'first' or 'full' and a switch for it in the gallery. In 'first', TABS keeps Chats and Profile, phone buttons and call rows are left out, and people/a-new-chat.js:18 gains 'Новый канал' after 'Новая группа'. Take one set of pictures of it and show it to the owner beside the full one.
