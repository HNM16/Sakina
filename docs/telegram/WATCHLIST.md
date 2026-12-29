# Watchlist: what Telegram ships and what we do about it

Decided 2026-12-26 by the senior on the Telegram watch, from
[`features-visual.md`](features-visual.md) and
[`features-technical.md`](features-technical.md), after checking both against the
source. The people meant below are the four in
[`DIRECTION.md`](../design/DIRECTION.md): Nekruz near Moscow, and his mother,
sister and grandfather in Khujand.

**Adopt**: do it the way Telegram does. **Adapt**: keep the habit, change the
thing. **Ignore**: leave it out, and do not draw it. **Watch**: not now, look again.

**Needs** says what stands between us and it. *built*: in the app today. *app*:
work on the phone only. *server*: the server cannot do it yet, so under decision
11 the screen either leaves it out or says so.

| Feature | Verdict | Why, for Sakina | Department | Needs |
| --- | --- | --- | --- | --- |
| Six welcome slides before sign-in | Ignore | They come because a relative asked them to; nobody needs it sold | arrival | |
| Offer to continue in the phone's language | Adapt | Ours is a choice of three, each in its own language, Russian first | arrival | built |
| "Is this right?" check before the code goes out | Adapt | A typo costs a wait on a bad line; show the address large, with a way back, rather than a dialog | arrival | built |
| Countdown on the code, with the next option ready | Adopt | A wait with a number is patience, without one it is a fault | arrival | app |
| Code sent quietly to another device | Ignore | People stare at SMS that never comes. One place, named on screen | arrival | |
| Asking to read calls and the call log | Ignore | A frightening question in the first minute, for a small saving | arrival | |
| Passkey instead of a number | Watch | Useful on a new phone, risky on a cracked one shared at home | arrival | server |
| Contacts explained before the system asks, and skippable | Adapt | Only once matching exists; until then asking would be a pretence | arrival | server |
| Contacts filling a short chat list | Adapt | The best cure for an empty first screen: names, not advice | arrival | server |
| Greeting sticker in an empty chat | Ignore | He knows what to say to his mother | conversations | |
| Four bottom tabs with labels | Adopt | Known to everyone; ours are Chats, Calls, Explore, Profile | you | built |
| Glass, blur, floating bar | Ignore | Banned in `DIRECTION.md`, and costly to draw on a cheap phone | you | |
| News feed of recommended posts | Ignore | A feed spends megabytes nobody chose to spend | people | |
| Stories | Ignore | `DIFFERENTIATION.md` rejects them: loud, heavy, and a race we lose | conversations | |
| Row with name, preview, time, unread count | Adopt | Tells grandfather what is new without opening anything | conversations | built |
| Half a dozen possible marks on one row | Adapt | At most two beside the count: muted and pinned | conversations | server |
| One tick on the server, two ticks read | Adopt | "Did it arrive?" is the daily worry; see the note on ticks below | conversations | server |
| Typing shown in the row and header | Adopt | Costs bytes, says someone is there. Recording can follow with voice notes | conversations | built in part |
| Draft shown in the list | Adopt | Twenty minutes on a Sunday, interrupted; the words must survive | conversations | app |
| Swipe a row, action chosen in settings | Adapt | One fixed action, archive, with undo. Telegram's changes by itself once a folder exists | conversations | server |
| Long-press the picture to peek | Ignore | Two results a few millimetres apart, on a cracked corner | conversations | |
| Selecting several chats | Ignore | A tool for people with hundreds; long-press opens a short menu for one | conversations | |
| Pin a chat | Adopt | The family group must not sink under a channel | conversations | server |
| Mute a chat, for a time or for good | Adopt | A loud brigade group is the first reason to leave | conversations | server |
| Archive that can be hidden and pulled back | Adapt | Keep the archive, never hide it: a hidden chat looks deleted | conversations | server |
| Folders | Watch | Pays off with dozens of chats; start without | conversations | server |
| One search for people, messages and files | Adapt | Own chats first; public channels under their own heading | conversations | app |
| Date lines, unread line | Adopt | He returns to forty messages and needs the place he stopped. The date floating over the chat is refused: it covered words ([round two](../decisions/2026-12-27-rnd-round-2.md)) | conversations | app |
| Button to the newest message, with a count | Adopt | One button only. Drop the stacked ones for mentions, reactions and votes | conversations | app |
| Swipe left to reply; tap the quote to jump back | Adopt | Makes a family group readable. The habit is in their thumbs | conversations | built |
| Quoting part of a message, replying in another chat | Ignore | Needs text handles; rare and fiddly | conversations | |
| Tap a message for the menu | Adapt | Tap or long-press, same menu. Five or six items, no scrolling | conversations | built in part |
| Selecting several messages | Adapt | Start it from the menu, so no one enters it by accident | conversations | app |
| Reactions | Adapt | Saves twelve "ok" messages. A few fixed ones, inside the menu | conversations | server |
| Double tap to react | Ignore | A shaky or wet thumb sends one by mistake, and it alerts someone | conversations | |
| Edit, and delete for everyone | Adopt | Wrong person, wrong sum: it must be possible to take back | conversations | server |
| Forward, with its source named | Adopt | How photos travel round a family; the label slows rumours | conversations | server |
| Failed message stays put, with retry and delete | Adopt | Ordinary on his connection. Pending offers cancel | conversations | app |
| Silent, scheduled and "when online" behind a long-press | Adapt | Nobody finds it. Offer 07:00 their time when it is night there | conversations | server |
| Hold to record, slide to cancel, slide up to lock | Adopt | Easier than typing for his mother and grandfather. Keep the distances and the 0.7 s floor | conversations | app |
| Short tap turns the mic into a camera | Ignore | A mistimed tap should not open a camera | conversations | |
| Round video messages | Ignore | Megabytes for something a photo or a voice note does | conversations | |
| Voice notes fetched by themselves up to 512 KB | Adapt | The one thing worth fetching unasked, with a switch. This changes today's rule that nothing loads until tapped, so the director decides | conversations | app |
| Speaking to write, and voice turned into text | Watch | Good in Russian; Tajik is not ready, and we say so | conversations | app |
| Attachment sheet with recent photos | Adopt | One habit, one place | conversations | app |
| "As photo or as file" | Adapt | Say megabytes: one is 300 KB, the other 4 MB | conversations | app |
| Tiny blurred preview inside the message | Adopt | Shows it is his mother's bread before he pays for it | conversations | server |
| Downloads that resume | Adopt | A dropped link must not cost the same megabytes twice | conversations | app |
| Animated stickers, custom emoji, effects | Ignore | Heavy, and mostly a way to sell Premium | conversations | |
| Still stickers | Watch | A small Tajik set would be liked; words come first | conversations | server |
| Several pinned messages stepped through a bar | Adapt | One pinned message, one line, for the address or the time | conversations | server |
| Who has seen a message, by name | Ignore | Turns a quiet group into a register, and we do not want anyone to feel bad for not replying | conversations | |
| Locked composer that says why | Adopt | "Only admins write here", where he would type | conversations | app |
| Compose opens people, with New group on top | Adopt | The habit is there. Finding people by name still has to be built | people | built in part |
| Profile: message, call, mute, then shared media | Adapt | Three actions, and three tabs: photos, files, voice | people | app |
| Gifts, status emoji, stars on a profile | Ignore | Selling between a son and his mother | people | |
| Last seen, exact or vague | Adapt | Online, or a real time. Never "recently". If hidden, only their local time | people | server |
| Group, channel, community, topic | Adapt | Two: a group talks, a channel announces. One line each at the choice | people | built |
| Long list of member permissions | Adapt | Who can write, who can add people, who can change the name | people | server |
| Slow mode, comments, group statistics | Ignore | For crowds. A family group is seven people | people | |
| Invite links with limits, expiry and approval | Adapt | One link and its QR, and one button to replace it | people | server |
| Usernames | Adopt | One name across a Tajik and a Russian SIM | people | server |
| Similar channels and public post search | Ignore | Nothing real to recommend yet, and invented lists are banned | people | |
| Calls list inside Contacts, tab optional | Adapt | We give calls a tab; keep names and the way to call back in one row | people | server |
| Call states in words, weak network included | Adopt | Silence on the line is frightening; a word is not | people | server |
| Encryption-key status while calling | Ignore | Noise to the person waiting for a voice | people | |
| Less data for calls | Adapt | On by default on mobile, with a rough cost per minute if we can measure it | people | server |
| Video calls | Adapt | A split family wants faces. Voice first, and say that video costs far more | people | server |
| Group calls and live streams | Ignore | One-to-one has to work first | people | |
| Settings order, one flat list | Adapt | Keep the order, move data and storage near the top | you | app |
| Coloured icon tile on each settings row | Ignore | Banned; type does it | you | |
| Second line saying what is inside | Adapt | Show the present value instead: "34 of 200 MB", "Русский" | you | app |
| Settings search | Ignore | A sign the tree is too deep. Ours is one screen and one level | you | |
| Auto-download by network, type and chat kind | Adapt | One question: what may load by itself on mobile data | you | app |
| Its generous defaults | Ignore | 10 MB of unasked video is a real part of his month | you | |
| Storage screen that clears safely | Adopt | 16 GB phones. Say what can be fetched again before clearing | you | app |
| Traffic counters deep in settings | Adapt | Item 3 in `DIFFERENTIATION.md`: the month's figure in plain sight | you | app |
| Devices: end one, end all others | Adopt | A lost phone in a hostel must be cut off from another | you | server |
| Privacy with per-person exceptions | Adapt | Everyone, contacts, nobody. Exceptions later | you | server |
| App passcode | Watch | The phone's own lock may be enough; ask people before building | you | app |
| Text size shown on a sample chat | Adopt | Grandfather's setting. Check it in Tajik | you | app |
| Night mode by schedule, sunset or light | Adapt | Night, day, same as phone | you | built |
| Bubble radius, accent colours, wallpapers, app icons | Ignore | The brand decides these | you | |
| Power saving, one switch per effect | Adapt | One switch, "less motion"; we should not need more | you | app |
| Premium, Stars, Money, business accounts | Ignore | Nothing for sale here; payments wait for a licensed partner | you | |
| Bots and mini apps | Watch | The super-app comes after people open this daily, not before | people | server |
| Waiting, connecting, connecting to proxy, updating | Adapt | Two states: no internet, or connecting. And when it last heard from us | conversations | app |
| Placeholder rows while loading | Adopt | Only when nothing is stored on the phone | conversations | built |
| Built-in proxies | Watch | Telegram is throttled in Russia; we could be next. Engineering first | you | server |

## A note on ticks

Telegram has no "delivered" step. One tick means the server has it, two mean it
was read. WhatsApp, from general familiarity, uses two grey ticks for delivered.
The prototype's sample data (`docs/design/app/data/world.js`) and
`ARCHITECTURE.md` both have a separate delivered state. Drawn as two ticks it will
be read as "she saw it" by one half of our people and "it reached her phone" by
the other. Our recommendation: one tick for the server, two for read, and if
delivery to the phone is ever tracked, say so in words in the message menu. The
director decides.

## Advice to each department

Tab order, tap behaviour and settings order come from Telegram for Android's
source. How things look on screen, and everything about iPhone and WhatsApp, is
general familiarity until someone does the captures in
[`VISUAL-CAPTURE.md`](VISUAL-CAPTURE.md).

### Arrival

- They expect a phone number and an SMS. Ours is email: say so in the first line, and name the address on the code screen.
- Language first, then the address. No welcome slides.
- Show the seconds until another code can be sent, then put the button in that same place.
- Require a first name only, as Telegram does. The picture can wait.
- Ask for no permissions in the first minute. Notifications come after the first sent message.
- The first empty list has one action: find or invite a person. Telegram only points at a pencil in words.
- Leave out passkeys, QR sign-in, contact access that matches nobody, and any list of features.

### Conversations

- Time at the right of the row, count under it, own tick beside the time. They look there first.
- Swipe left on a row archives, with undo; swipe left on a message replies. Neither ever means anything else.
- Tap and long-press on a message open the same menu. Android Telegram uses tap; others will long-press.
- Mic when the field is empty, send when it is not. A short tap says "hold to record" and changes nothing.
- Photos, videos and files show their size on the preview before anything is fetched.
- A chat opens at the unread line, with one round button to the bottom.
- Offline, the header says so and gives the age of what is on screen.
- Leave out folders, double tap, peeking, video notes, seen-by lists and effects.

### People and discovery

- The pencil opens a list of people with New group and New channel above it. Nobody will look in a menu.
- The chat header opens the profile. They go there to mute, find a photo, see members or leave.
- Under a name: online or a real time, and their clock when it differs. Never "last seen recently".
- Telegram keeps calls inside Contacts, so show a missed call in the chat as well as in our Calls tab.
- Tapping a call row opens the chat. Only the phone button at the right rings.
- Group or channel: one line each at the choice. Everyone writes, or only you do.
- Inviting is one screen with one link and its QR.
- Leave out News, similar channels, communities, topics, gifts and public post search.

### You and settings

- Their profile and settings share the last tab. Telegram splits them over two; one is easier to find.
- Order: account, data and storage, notifications, privacy, devices, appearance, language, help.
- Data sits higher than in Telegram because here it is money. The month's figure comes first.
- One choice for mobile data: nothing by itself, voice only, or voice and photos.
- Each row shows its present value. No icon tiles, no search field.
- Clearing storage says what it frees, in megabytes, and what can be fetched again.
- Devices shows each phone and when it was last used. No "end" button until the server can do it.
- Leave out themes, wallpapers, app icons, the power-saving list and anything for sale.

## Not design, but in the way

The technical file lists three faults in the shipping app that will make good
screens look broken: another person's read clears my unread count, a long chat
opens at its oldest messages when offline, and a long absence can leave holes in
the history. They were found by reading, and read again for this list; nobody has
reproduced them yet. The conversations screens depend on all three.

## Next check

Compare against TDLib 1.8.73, desktop 7.5.4 and Android 13.4.6. Look first at News
(still Premium only?), dictation (which languages?), the web proxy, and anything
that changes what a tap or a swipe does.
