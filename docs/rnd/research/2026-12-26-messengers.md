# Messengers other than Telegram, 26 December 2026

R&D analyst notes. Telegram is in `docs/telegram/` and is only compared with here.

## How far to trust this

- No web page could be opened from this session (hosts did not resolve). Everything from
  the web below is what a search returned about the linked page. Open the page before
  building anything on a number or a date.
- "Guess" marks what I infer or know only from general familiarity. Nobody here has used
  these apps on a cheap phone in Khujand or Moscow.
- Sakina was judged from its prototype pictures (`.design-shots/all/`) and design files.
  Much of it has no server yet (`docs/design/reports/server-needs.md`).

## The short version

1. The fight this year moved to **strangers and scams**: WhatsApp, MAX and others added
   ways to shut unknown people out. Sakina can report and block, but has no "who may call
   me" and no screen for a stranger who writes first.
2. WhatsApp shipped two things close to ours: **voice message after a missed call** and
   **scheduled messages**. Neither is now only ours.
3. **Moving things around angers people** (KakaoTalk), and so does **taking back what was
   free** (Snapchat, LINE).
4. **imo grew in Russia** as WhatsApp and Telegram were squeezed. It is the app to beat on
   calls.

## What they shipped, and what people said

### WhatsApp
- Scheduled messages, up to 14 days ahead; voice notes apparently not included
  ([9to5Google, 25 Nov 2026](https://9to5google.com/2026/11/25/whatsapp-officially-adds-scheduled-messages-and-the-rollout-is-scheduled-too/)).
- After a missed call, record a voice or video note in one tap
  ([WhatsApp blog, December 2025](https://blog.whatsapp.com/new-feature-roundup-missed-call-messages-new-status-stickers-and-more)).
- The person adding someone to a group chooses whether to send recent messages, 25 to 100
  ([WhatsApp blog, February 2026](https://blog.whatsapp.com/introducing-group-message-history-a-more-private-way-to-catch-up-in-group-chats)).
- Usernames, reserved from June 2026
  ([Meta](https://about.fb.com/news/2026/06/its-time-to-reserve-your-whatsapp-username/)).
- Strangers: silence unknown callers since 2023
  ([Meta](https://about.fb.com/news/2023/06/new-whatsapp-privacy-features-silence-unknown-callers-and-privacy-checkup/));
  a strict mode that also blocks files from unknown senders
  ([Meta, January 2026](https://about.fb.com/news/2026/01/whatsapp-strict-account-settings/));
  an opt-in Scam Alert that checks unknown senders' messages on the phone, English-speaking
  countries first ([Khaleej Times, December 2026](https://www.khaleejtimes.com/tech/whatsapp-launches-scam-alert-spot-fraudulent-messages)).
- Its own chat backup in testing, 2 GB free
  ([9to5Google, November 2026](https://9to5google.com/2026/11/17/whatsapp-cloud-backups-free-beta/)).
- Testing an email reminder when messages have not reached a phone
  ([9to5Mac, 21 Dec 2026](https://9to5mac.com/2026/12/21/whatsapp-is-testing-a-new-way-to-alert-you-about-incoming-messages-and-calls/)).
- Delete for everyone: about two and a half days
  ([TechCrunch, 2022](https://techcrunch.com/2022/08/09/whatsapp-extends-time-limit-to-delete-a-message-to-60-hours)).
- Complaints: the Meta AI button that cannot be removed
  ([TechRadar, 2025](https://www.techradar.com/computing/websites-apps/whatsapp-says-forcing-blue-meta-ai-circle-on-everyone-is-a-good-thing-despite-fierce-backlash));
  ads in Status from 2026 ([ChatMaxima, a weak source](https://chatmaxima.com/blog/whatsapp-status-ads-promoted-channels-2026/)).
- Account theft by tricking people into linking the thief's device
  ([Norton](https://us.norton.com/blog/research/ghost-pairing)).

### imo
- Added a web version with QR sign-in
  ([imo blog](https://imo.im/blog/news/imo-Web-is-now-available-for-messaging-across-devices)).
- Listing names Privacy Chat, disappearing messages, screen shield
  ([Google Play](https://play.google.com/store/apps/details?id=com.imo.android.imoim)). I could not
  settle whether chats are end-to-end encrypted by default.
- Store reviewers complain about spam and scam calls and about ads
  ([App Store](https://apps.apple.com/gb/app/id336435697)). Individual reviews, no count.
- Russia: audience up sharply after the call limits
  ([Longbridge](https://longbridge.com/en/news/276118570),
  [Moscow Times, February 2026](https://ru.themoscowtimes.com/2026/02/04/amerikanskii-messendzher-viros-v-rossii-na-2900-posle-nachala-blokirovok-whatsapp-i-telegram-a186357)).
  Asia-Plus says it works without a VPN, with a smaller audience
  ([March 2026](https://old.asiaplustj.info/ru/news/tajikistan/society/20260326/s-1-aprelya-v-rossii-zablokiruyut-telegram-obyasnyaem-kak-migranti-smogut-ostavatsya-na-svyazi-s-blizkimi)).
  I found no block on imo as of today.
- In Tajikistan the newest figures I found are from 2022: WhatsApp 46%, imo second
  ([Statista](https://www.statista.com/statistics/1403810/tajikistan-most-popular-messengers/));
  another survey had imo first
  ([Sovetreklama](https://sovetreklama.org/2022/07/issledovanie-po-mediapotrebleniju-u-treti-oproshennyh-zhitelej-tadzhikistana-net-interneta)).

### MAX
- Safe mode: hidden from number search, no calls or invitations from strangers, locked by a
  PIN ([RIA, August 2025](https://ria.ru/20250815/max--2035438359.html)).
- Complaints: callers posing as state services to get codes, accounts hard to recover
  ([Mezha](https://mezha.net/eng/?p=1768611)); researchers say features can be switched per
  account from the server ([GridinSoft](https://blog.gridinsoft.com/max-messenger-server-controls-privacy/)).
- Forcing it on migrant workers was proposed; I found no law
  ([Kdelo](https://www.kdelo.ru/news/399934-inostrannyh-rabotnikov-mogut-obyazat-ustanavlivat-messendjer-max)).

### VK and OK
VK Messenger redesigned its web version with folders
([kod.ru, undated](https://kod.ru/vk-new-update-messenger)). I found nothing usable on OK.

### Viber
Added ChatGPT, dating and news
([July](https://www.viber.com/en/blog/2026-07-31/whats-new-on-viber-3/),
[October 2026](https://www.viber.com/en/blog/2026-10-14/whats-new-on-viber-4/)).
Reviewers complain of ads and clutter ([Capterra](https://www.capterra.com/p/180348/Viber/reviews/)).

### Signal
Encrypted backups, pinned messages, polls
([AboutSignal, third party](https://aboutsignal.com/news/signal-2026-year-full-of-new-features/)).
Edit and delete for everyone within 24 hours
([Signal](https://support.signal.org/hc/en-us/articles/360007320491)). No clear complaints found.

### Instagram direct messages
- End-to-end encryption removed, 8 May 2026
  ([MacRumors](https://macrumors.com/2026/05/08/instagram-end-to-end-encryption/)).
- "Instants", disappearing camera photos in the inbox
  ([Dataconomy](https://dataconomy.com/2026/05/14/instagram-launches-disappearing-photo-feature-called-instants/));
  people reported sending by accident and finding no way to remove it
  ([GB News](https://www.gbnews.com/tech/instagram-instants-release)).

### Discord
Age checks announced, then delayed after a backlash
([TechCrunch, February 2026](https://techcrunch.com/2026/02/24/discord-delays-global-rollout-of-age-verification-after-backlash/)).
Calls now end-to-end encrypted
([MacRumors](https://www.macrumors.com/2026/05/20/discord-voice-video-calls-e2ee-default/)).

### LINE
- Unsend cut from 24 hours to 1 hour in Japan and Thailand; paying members get 7 days
  ([Thaiger](https://thethaiger.com/hot-news/technology/message-alert-line-thailand-slashes-unsend-time-to-just-1-hour),
  [LINE help](https://help.line.me/line/?contentId=20007159)). Reaction was split.
- Removed its video feed tab, added Shopping
  ([LINE help](https://help.line.me/line/smartphone?contentId=200001630&lang=en)).

### KakaoTalk
- September 2025: the friends list became a photo feed; within a week Kakao promised the
  list back ([Korea Times](https://www.koreatimes.co.kr/amp/business/tech-science/20250929/kakao-to-restore-kakaotalks-friends-list-after-widespread-complaints)).
  This is the clearest lesson of the year: do not move what people's hands know.
- Delete window raised from 5 minutes to 24 hours
  ([Asiae](https://www.asiae.co.kr/en/article/2025081311055213271)).

### WeChat
- Voice playback speed ([NewsGD, 2025](https://info.newsgd.com/node_9c0fe5b9f4/c4298116c2.shtml)).
- "Sound clarity" for people who hear badly, mostly older: a short test, then voice
  messages and calls are boosted to suit
  ([Guangming, 16 Dec 2026](https://m.gmw.cn/2026-12/16/content_1304595757.htm)). Ten days old;
  no user reaction yet.

### Snapchat
Capped free saved photos at 5 GB and began charging; long-time users were angry
([TechCrunch, September 2025](https://techcrunch.com/2025/09/29/snapchat-caps-free-memory-storage-launches-paid-storage-plans)).

### Locket and others
- Locket puts friends' latest photo on the home screen; the company claims 80 million
  downloads ([TechCrunch, August 2025](https://techcrunch.com/2025/08/06/photo-sharing-app-locket-is-banking-on-a-new-celebrity-focused-feature-to-fuel-its-growth/)).
- Zalo lost goodwill after forcing new terms on users
  ([Vietcetera](https://vietcetera.com/en/why-zalo-is-no-longer-vietnams-favorite-messaging-app)).
- Bitchat (Bluetooth, no internet) spikes in shutdowns, and was pulled from India's stores
  ([TechCrunch, October 2026](https://techcrunch.com/2026/10/03/jack-dorseys-bitchat-disappears-from-app-stores-in-india-after-government-order/)).
  `DIFFERENTIATION.md` already has the idea (Пайк).

## Ten daily things: Sakina's design against WhatsApp, Telegram and imo

This compares a **design** with **shipped apps**. In use, Sakina is behind wherever it has
no server yet. Cells about imo are mostly guesses.

| Daily thing | WhatsApp | Telegram | imo | Why |
| --- | --- | --- | --- | --- |
| 1. Send text, know it arrived | behind | equal | behind (guess) | Ours goes from one tick to read; no "on her phone" (`DELIVERY.md`). WhatsApp has it (familiarity). Telegram has none either. |
| 2. Voice message | behind | behind | equal (guess) | We show size. No playback speed, left out on purpose. Telegram has speed and text (`docs/telegram/visual-features.md`). |
| 3. Send photos | behind | behind | behind (guess) | One photo is better here: size and two qualities shown. Twelve wedding photos cannot go together. |
| 4. Call home | equal on paper | equal on paper | behind | Night check and megabytes are ours. Nothing is built; imo's calls work today and are its reason to exist. |
| 5. Is it a good time? | better | better | better (guess) | Their local time under the name, and a question before waking them. |
| 6. Answer in the family group | behind | behind | equal (guess) | Reply is equal. No reactions in the prototype; "ok" costs a message and a buzz. Already planned. |
| 7. Find an old message or photo | equal (guess) | behind | equal (guess) | We search only this phone. Telegram searches its cloud. |
| 8. Add a new person | behind | behind | behind | Email, @name or QR. All three find people by phone number (familiarity). Phone sign-in is planned. |
| 9. Stay inside data and space | better | better | better (guess) | A monthly budget, a cost beside each choice, one-tap clearing. Calls and text mode still unproven. |
| 10. Deal with a stranger or a cheat | behind | behind (guess) | equal (guess) | We have report, block and a fine "not the Farrukh you know". No call setting, no first-contact screen, no scam check. |

Tally: clearly better at two (time, data). Behind at most of the everyday mechanics. That
is normal for an unbuilt app, but the gaps in rows 1, 2, 3 and 10 are design gaps we can
close now.

## What to copy as a rule, not a feature

- No redesign that moves the list or the people without warning (KakaoTalk).
- Never put taking back a mistake behind payment (LINE).
- Do not promise free storage you may have to withdraw (Snapchat).
- No assistant button, no ads in chats (WhatsApp, LINE, Viber complaints). Ads are the
  owner's decision; if the answer is no, the About page could say so.

## Not found, and worth another look

User praise was thin everywhere: searches return announcements and complaints. Nothing
current on how Tajiks at home or in Russia split between imo, WhatsApp, Telegram and ORIZ.
Twenty conversations with real people (`DIFFERENTIATION.md`) would settle more than any of
this.
