# What each department should take from Telegram

Written 2026-12-26 by the senior on the Telegram watch, after opening twenty
sheets of frames from Telegram's own clips and re-reading about thirty numbers and
fifteen API claims at the source. Nobody has used the app for this, and no clip
shows a cheap phone, a bad connection, large text or Tajik.

Numbers are Android dp and iPhone points. "Same place" is what a hand does before
the head thinks: get it wrong and the app feels broken. "Simpler" and "leave out"
are our judgement. Where a line needs the server, see [`WATCHLIST.md`](WATCHLIST.md).
Codes in brackets say where the proof is: [C] [`visual-current.md`](visual-current.md),
[F] [`visual-features.md`](visual-features.md), [M] [`measurements.md`](measurements.md),
[W] [`features-visual.md`](features-visual.md), [A] [`technical-api.md`](technical-api.md).

**The rule for all of it.** Copy where things are and what a finger does. Do not
copy glass, gradients, coloured tiles, green bubbles or morphs. By day Telegram
paints your own message green on every platform, and at night blue to purple [M].
WhatsApp's is green too (general familiarity). Turquoise is already ours, so
sameness of place will not read as a copy.

## Arrival

1. **Same place:** one thing per page: address, then code, then name. The way forward sits at the bottom, above the keyboard.
2. **Same place:** the code sends itself on the last digit, and can be pasted. No button to find. (Source: `CodeFieldContainer`, app 13.4.6.)
3. **Same place:** only the first name is required; last name and picture can wait [W].
4. **Match:** the wait counts down in seconds, 15 at least, longer if the server says so. "Send again" then appears where the countdown stood. (`LoginActivity`, `createCodeTimer`.)
5. **Simpler:** they expect a phone number and an SMS, and ours is email. Say "почта" in the field's label and show the address on the code page.
6. **Simpler:** Telegram may send the code to another device, and people stare at SMS that never comes [W]. One place, always, named on screen.
7. **Simpler:** Telegram opens with six pages about itself and asks to read calls [W]. Ours opens with the three languages and asks for nothing.
8. **Simpler:** a new Telegram list is topped up with contacts until there are more than ten chats [W]. We cannot do that yet, so the empty list has one action: find or invite someone.
9. **Leave out:** intro pages, passkey, QR sign-in, contacts permission, greeting stickers.
10. **Conflict:** Telegram draws one box per digit; the kit draws one field. The kit wins, as long as line 2 works in it.

## Conversations

1. **Same place, the row:** picture, bold name, preview; time top right, count under it, own ticks just left of the time [C]. The kit brief also offers ticks before the preview: do not use that.
2. **Same place, left and right:** a message dragged left replies, a drag to the right goes back. All three clients agree [M]. Our shipping app does the reverse.
3. **Match, the reply drag:** it counts at 45 to 50, ticks in the hand once there, stops by 80, fires on release, then the keyboard opens [M, F].
4. **Same place, the menu:** Android people tap a message, iPhone people hold it [F]. Ours opens on both, everywhere, and a hold takes 400 ms, not Flutter's 500.
5. **Same place, the composer:** on Android the clip is inside the field at its right end, beside the mic; on iPhone it is left of the field [C, F]. The kit puts it left on both. Follow each platform.
6. **Match, voice:** hold records, sliding left 35% of the width (140 at most) cancels, up locks, under 0.7 s sends nothing [W]. Unheard means a dot after the length [F].
7. **Match, rhythm:** same sender within 5 minutes is one group, about 2 apart inside and 6 or more between. Bubbles may reach 300 of 360 wide; ours stop at 289, and Tajik needs the room [M].
8. **Match, coming back:** open at the unread line, with one round button to the newest message and a count on it [F].
9. **Simpler:** a short tap on the mic says "hold to record" and changes nothing. Telegram turns it into a camera. A row swipes one way only, to the archive, with undo and a sentence saying where it went.
10. **Simpler:** Telegram's photo tile shows no size before download; its videos and files do [F]. Put the size on all three. That one is ours.
11. **Leave out:** double tap, peeking, folders, round video, seen-by lists, crumbling deletes, stacked jump buttons, wallpaper.
12. **Conflict:** Telegram previews an unloaded photo as a tiny blurred picture, and `DIRECTION.md` bans blur. **The preview should win**: it is the photo, not a surface. The bar beside a quote stays banned; a step of tone does it.

## People

1. **Same place:** the pencil is bottom right on Android and top right on iPhone, and opens people with "new group" above them [C]. We have no Contacts tab, so this is where everyone will look for contacts.
2. **Same place:** tapping the name in a chat opens the profile: picture, name, status, a row of actions, then photos and files in tabs [C].
3. **Same place, Calls:** tapping the row opens the chat; only the phone button at the right rings [C]. `WATCHLIST.md` says the row calls back. **This line replaces it**: nobody should ring grandfather at midnight by brushing a list.
4. **Match, Calls:** arrow up for made, down for received, red for missed, with the time. Add the word "missed"; colour and a 16-pixel arrow are not enough in sun.
5. **Match:** a call also leaves a bubble in the chat with its length and a phone button [C]. Most people will find a missed call there first.
6. **Match:** group settings rows show their present value at the right, a count or "all" or "off" [C]. Do the same everywhere.
7. **Simpler:** the sample group in Telegram's clip has 15 permission switches, and there they are saved by a tick that is easy to miss [C, F]. Ours: who writes, who adds, who renames, each saved at once.
8. **Simpler:** many invite links with limits and expiry become one link, its QR and "replace".
9. **Simpler:** "last seen recently" reads as a fault [W]. Write a real time, or nothing but their clock.
10. **Leave out:** posts and gifts as the first tabs of a person, communities, topics, music on profiles, group calls, stars.
11. **Conflict, square rooms:** on Telegram ordinary groups are round, and a rounded square (corner 25 to 31%) means a group with topics or a community [C, M]. **`DIRECTION.md` should win**: a wrong recipient costs more than a new sign. But nobody arrives knowing it, so the member count always stands under a group's name.

## You

1. **Same place:** the last tab. On iPhone your profile and settings are already one page; on Android they are two tabs [C, W]. Ours follows iPhone, so the first settings rows must be visible without scrolling.
2. **Same place:** one flat list, no nesting beyond one level. The order is free: Android and iPhone disagree with each other [C]. So put data and storage near the top.
3. **Match:** text size comes first under appearance, a slider over two real bubbles, applied at once [F]. Telegram goes from 12 to 30, starting at 16 (`ThemeActivity`).
4. **Match, bigger:** the kit stops at 1.3 times, about 21. Add a step near 24. This is grandfather's setting and 21 may not be enough.
5. **Match, storage:** the button always says how much it will free, and a line says everything can be downloaded again [F].
6. **Simpler:** the smallest storage limit in Telegram's 2022 clip is 5 GB. On a 16 GB phone that is no limit. Ours starts at 500 MB.
7. **Simpler:** on mobile data Telegram fetches every photo, videos to 10 MB and files to 1 MB unasked [W]. Ours asks one question: nothing, voice only, or voice and photos.
8. **Simpler:** effects can be switched off in Telegram, but under battery saving [W]. We should have nothing worth switching off; one "less motion" row is enough.
9. **Match:** devices show the name, place and last use, with one red row to end all the others [F]. Say the place is a guess, because a wrong town frightens people.
10. **Leave out:** themes, wallpapers, bubble corners, icons, paid rows, settings search, folders.
11. **Conflict, coloured tiles:** in Telegram colour lets a slow reader find a row without reading it. `DIRECTION.md` bans the tiles and **should win**, but give the first level of settings bare 24-pixel icons in one tone, and watch the four people find "data" with and without them.

## Design systems

1. **Match:** message text 16. Names 16 or 17 and bold. Times 12 with even figures. All three clients agree within a point [M]. The shipping app's 14 and 12 are the outliers.
2. **Match, bigger:** the preview in the list is 15 on iPhone, 16 on Android and web. The kit has 14. Make it 16: name and preview already differ by weight and tone, two 22-pixel lines fit a 72 row, and it is the line read most in the sun.
3. **Match, bigger:** list pictures are 52, 54 and 60. The kit has 48. Take 52: pictures carry all our colour, and it moves the text 4 pixels.
4. **Keep:** row 72, bubble 18 and 6, badge 20, header 56, touch 48. All sit inside Telegram's range or above it [M].
5. **Do better:** Telegram's times on its own bubbles run from 1.5 to 5.6 against the bubble, mostly 3 or less, and its white initials on orange or green are near 2 [M]. Hold 4.5 for both.
6. **Match, speed:** an Android page opens in 150 ms, moving 48 and fading [M]. A full-width slide is iPhone's. On a cheap phone the short one also draws less, so use it on Android and keep the slide on iPhone. The comment in `motion.dart` says Telegram slides on both; on Android it does not.
7. **Match, speed:** tabs about 220 ms, sheets about 300, everything well under half a second [C]. An undo stays at least 5 seconds; the kit's 6 is right.
8. **Keep different:** Telegram marks the active tab with the accent and a pale capsule. Ours uses a filled icon in ink, so firuza still means unread. The place and the filled shape carry the habit.
9. **Keep different:** no green online dot. A status people can read sits under the name in the chat and in the people list.
10. **Leave out:** floating capsules, glass, shadows under bars, coloured names in groups. Telegram itself offers a switch to turn its effects off to save power, which says what they cost.
11. **Conflict:** none that Telegram should win, except the photo preview above.

## What I would change in DIRECTION.md

For the director. Each follows from something seen, not from taste.

1. **Decision 6, last sentence.** "The parts nobody else has" is not true. Telegram shows the size of files (a 2017 picture) and videos (a 2022 clip) before download [F], and since March 2026 a date in a message can adjust to the reader's time zone (`telegram.org/evolution`). What is still ours: the size on photos, their clock under the name, and the age of what you see offline. Say that instead.
2. **Decision 6, the example.** `у неё 23:40` guesses a gender. The kit writes `там 23:40`. Use that.
3. **Never list, blur.** Add: "a photo's own tiny preview is content, not blur".
4. **Decision 1.** Add that a group's member count always goes with its square picture, and that Telegram people will first read the shape as "a group with topics".
5. **Decision 3.** Remove the day-bubble border. The kit solved it by darkening the ground behind messages.
6. **Decision 4.** Add the grouping rule: same person within 5 minutes, 2 apart inside, 10 between. Corners without rhythm still look like a stack of boxes.
7. **Decision 5.** Say that the active tab and links are not firuza. The kit decided it; the direction should own it.
8. **Decision 8.** Preview in the list at 16, and text size that reaches about 24.
9. **A new decision: gestures have one meaning.** Left on a message replies. Left on a row archives. Right goes back. Tapping a row in a list opens it and never rings, sends or deletes.
10. **Both platforms.** The list of differences is too short. Add where the clip sits, where the pencil sits, and how a page opens.
11. **Never list, icons in settings.** Keep the ban on tiles. Allow bare icons on the first level, until the four people have been watched.

## What would change my mind

Someone with a real cheap phone. The capture list in
[`VISUAL-CAPTURE.md`](VISUAL-CAPTURE.md) is still the best hour anyone could
spend, above all numbers 5, 14, 16 and 24. Whether Telegram's own search field
scrolls away with the list, and how strong its blur really is on Android, could
not be told from the clips or the source.
