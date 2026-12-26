# Why people come back to an app

26 December 2026. R&D analyst, subject "what people return for, in any app".

**How far to trust this.** Web search worked. Opening pages did not: two hosts
(`www.npr.org`, `en.wikipedia.org`) are outside this session's allowed network
domains, and after the second I stopped trying. So every outside fact below comes
from a search summary of the linked page, not from reading the page. Check the
page before a number goes into a decision. Lines marked **Guess** are mine.

## In short

- What people seem to open daily without being nagged: knowing that someone is
  all right, seeing a family face, not missing a date that costs money, and being
  able to take in a message when they cannot listen or read easily.
- **Tajik is the gap in voice tools.** WhatsApp transcripts and translation cover
  Russian and not Tajik. I found no phone that reads Tajik aloud or writes it
  down. Open models that could, on a server, now exist.
- Endless feeds, streaks and cliffhanger video bring people back against their
  interest. A regulator has now named some of the first kind. We want none.

## 1. Utility that brings people back

### A date that costs money if missed

- Russia: from 10 August 2026 a migrant's work patent is annulled automatically
  when the monthly advance tax payment is not made
  ([buh.ru](https://buh.ru/news/s-10-avgusta-patenty-inostrantsev-pri-neuplate-avansovykh-platezhey-po-ndfl-budut-avtomaticheski-ann.html),
  [ppt.ru](https://ppt.ru/news/inostrannye-grazhdane/mvd-zapuskaet-avtomaticheskoe-annulirovanie-patenta-inostrantsev-za-neuplatu-ndfl)).
  I did not confirm how many days of grace there are, if any.
- One report says that from 1 January 2027 missing income data about a foreigner
  also becomes a ground to refuse or annul a patent
  ([RBC](https://www.rbc.ru/rbcfreenews/6afaf1a4e3b24c7eab7d7f44)). Not checked.
- WhatsApp added "Remind me" on a single message in 2025, kept on the phone
  ([9to5Mac](https://9to5mac.com/2025/09/17/whatsapp-message-reminders/),
  [MacRumors](https://www.macrumors.com/how-to/whatsapp-how-to-set-a-message-reminder/)).
- **Guess:** a reminder on a message, with "every month" as a choice, would be
  opened for the patent, rent, a child's fees and sending money home. It needs no
  server and no paid service. It must stay a reminder: no legal advice, no
  stored document numbers.

### Knowing someone is all right

- A Chinese app, "Are You Dead?", in which a person checks in and a contact is
  told if they stop, became the most downloaded paid app there in January 2026
  ([AP on KSAT](https://www.ksat.com/business/2026/01/15/aimed-at-the-growing-number-of-young-chinese-who-live-alone-a-new-app-asks-are-you-dead),
  [NPR](https://www.npr.org/2026/02/03/nx-s1-5694669/loneliness-isolation-app-are-you-dead-snug-alone)).
  Its later numbers I do not know.
- Life360, family location sharing, reported 107.7 million monthly users in the
  third quarter of 2026, up 17% in a year
  ([company release](https://www.globenewswire.com/news-release/2026/11/09/3398950/0/en/life360-reports-q3-2026-results.html)).
- We already designed the gentle half: Ҳастам, one tap, "I'm home"
  (`docs/DIFFERENTIATION.md` 2). It only speaks when the person remembers.
- **Guess:** the worry is sharpest on a journey. "I will say when I have arrived;
  if I have not by 22:00, tell my sister" is one-off, started by the traveller,
  and needs no location. It needs a server timer. A missed tap from a dead battery
  or no signal would frighten a family, so the words must say "no word yet", and
  never "something happened". The same coercion risk as Ҳастам applies.

### Where we should not follow Life360

- Moscow and the region require some foreign nationals to run an app, Amina, that
  sends their location; if the feed stops they can be struck off the address
  register ([Fragomen](https://www.fragomen.com/insights/russia-new-monitoring-application-requirements-for-certain-nationals.html),
  [Fergana](https://en.fergana.agency/news/139662/)). In July 2026 an official
  spoke of requiring migrants to buy trackable phones
  ([Meduza](https://meduza.io/en/news/2026/07/15/russia-plans-to-require-migrants-to-buy-trackable-mobile-phones-deputy-interior-minister-says)).
  I did not confirm which citizenships the app covers today.
- **Guess:** people who live like this will trust an app that says, in one line,
  that it never follows where they are. We should be able to say it truthfully:
  no background location permission at all. Prayer times, if built, would use
  location on the phone only, asked once.

### A face on the home screen

- Locket puts a friend's newest photo in a home screen widget. TechCrunch
  reported growth with younger users in 2025
  ([August](https://techcrunch.com/2025/08/06/photo-sharing-app-locket-is-banking-on-a-new-celebrity-focused-feature-to-fuel-its-growth),
  [November](https://techcrunch.com/2025/11/03/lockets-social-app-is-picking-up-steam-with-gen-alpha)).
  Public user figures disagree widely, so I give none.
- **Guess:** for us, a small widget with "at home it is 15:07", the last Ҳастам
  and a tiny family photo would be looked at many times a day with no
  notification. Costs: two native widgets (one per platform), battery care, and a
  photo visible to whoever holds the phone, so it must be chosen, not automatic.

### A plan the family does not lose

- WhatsApp added event reminders in group chats in January 2026
  ([MacRumors](https://www.macrumors.com/2026/01/07/whatsapp-group-chats-three-new-features/)).
- Our watch list wants one pinned line for an address or a time
  (`docs/telegram/WATCHLIST.md`); the design leaves it out for now. **Guess:**
  our version should let the line carry a date, show both clocks ("17:00 at home,
  15:00 where you are") and remind each person once.

## 2. Voice, reading and language

### Turning speech into text

| Service | Russian | Tajik | Money |
| --- | --- | --- | --- |
| WhatsApp transcripts, on the phone ([help page](https://faq.whatsapp.com/241617298315321/?cms_platform=android)) | yes | not listed | free |
| Telegram ([Engadget](https://www.engadget.com/telegram-now-offers-all-users-limited-transcriptions-of-voice-messages-185114448.html)) | language list not found | not found | two a week free, then Premium |
| Meta Omnilingual ASR, a model to run yourself ([list](https://mintlify.com/facebookresearch/omnilingual-asr/supported-languages), [Meta](https://ai.meta.com/blog/omnilingual-asr-advancing-automatic-speech-recognition/)) | yes (guess) | `tgk_Cyrl` | Apache 2.0 model; we pay for the computer |
| Paid cloud services, for example [ElevenLabs](https://elevenlabs.io/speech-to-text/tajik) | yes | claimed | paid; audio leaves the phone |

I found no independent test of any of these on Tajik speech, and nothing on
quality for Khujand speech, building-site noise or Russian words mixed into
Tajik. The vendors' accuracy figures are their own. Meta's model is large; I do
not expect it to run on a cheap phone (**guess**).

- **So:** do not promise it. A cheap thing that works today in any language: let
  the sender put one line of text on a voice message ("about the money",
  "call me"). Someone at work who cannot play sound then knows whether it can
  wait. `VoicePayload` in `packages/protocol/src/message.ts` has no such field.

### Reading aloud

- WeChat's "care mode" for older people gives large text and buttons
  ([TechNode, 2021](https://technode.com/2021/09/29/wechat-rolls-out-care-mode-for-chinas-aging-population/)),
  and later added tapping a message to hear it
  ([Tech360, undated](https://tech360.tv/wechat-now-features-voice-to-text-messaging)).
- I found no built-in Android or Apple voice for Tajik. Open Tajik voice models
  appear on Hugging Face, for example
  [one for Central Asian languages](https://huggingface.co/Tohirju/chatterbox-mtl-central-asian).
  Nobody here has listened to them.
- **Guess:** "read this to me" using the phone's own Russian voice is small work,
  free and offline where the voice is installed. For Tajik text, show the button
  only if the phone has a Tajik voice. A Russian voice reading Tajik would be
  insulting and wrong.

### Listening comfortably

- WhatsApp has had 1.5x and 2x playback, resume where you stopped and preview
  before sending since 2022
  ([MacRumors](https://www.macrumors.com/2022/03/31/whatsapp-rolls-out-new-voice-message-interface-and-features/)).
- Our design leaves playback speed out on purpose
  (`docs/design/reports/conversations-brief.md`, "Left out"). The preview before
  sending is drawn.
- **Guess:** speed matters to the man with twenty minutes and nine voice messages.
  Holding the phone to the ear to hear privately, and keeping your place after
  leaving the chat, matter to anyone in a shared room. I found nothing in our
  design about either of the last two.

### Translation

- WhatsApp translates messages on the phone; Russian is in, Tajik was not in the
  2025 launch lists ([WhatsApp](https://blog.whatsapp.com/introducing-message-translations),
  [TechCrunch](https://techcrunch.com/2025/09/23/whatsapp-can-now-translate-messages-on-ios-and-android)).
- Google Translate knows Tajik text. Its new offline live speech translation does
  not list it
  ([Android Authority](https://androidauthority.com/google-translate-live-offline-3666725)).
- **Guess:** Russian to Tajik on a tap would help a relative who reads Russian
  slowly. It needs a paid cloud service or our own server model. Not now; test
  quality first.

## 3. Little internet and old phones

- Memory prices are squeezing cheap phones in 2026; an analyst expected entry
  models to fall back to 4 GB of RAM
  ([The Register](https://www.theregister.com/2026/01/15/memory_crisis_smartphones/),
  [9to5Google](https://9to5google.com/2026/03/10/hard-to-make-a-cheap-android-phone-during-ram-shortage/)).
  I did not find what actually shipped by December.
- **Guess:** test on a 4 GB phone with little free storage, and set numbers for
  app size, memory and cold start before more movement is added. The new slide
  between tabs should be measured there.
- GSMA's research names skills and cost as main barriers, and says people with
  low literacy use the mobile internet for fewer things
  ([GSMA](https://www.gsma.com/somic/understanding-mobile-internet-use-in-low-and-middle-income-countries/)).
  It does not say they prefer voice.

### Messaging with no network

- Bitchat passes messages over Bluetooth. Reported range is about 10 to 30
  metres per hop, with a limit on hops, and at the time of writing it had had no
  outside security review
  ([TechTarget](https://www.techtarget.com/whatis/feature/What-is-Bitchat),
  [code](https://github.com/permissionlesstech/bitchat)). Dates of that review
  status are unclear.
- **So:** "the app that works in the mountains" (Пайк in
  `docs/DIFFERENTIATION.md`) would not be true between villages. **Guess:** it
  could be true in a queue, a bus or a hostel. Do not use the mountain sentence
  until someone has measured.

## 4. Tricks that hold people, which we refuse

- **Endless feed, autoplay, push, a ranking machine.** In February 2026 the
  European Commission said, as a preliminary finding, that these make TikTok's
  design addictive and in breach of EU law; TikTok rejects this
  ([Euronews](https://www.euronews.com/next/2026/02/06/tiktoks-addictive-design-breaches-eu-law-commission-says)).
- **Streaks.** They work through fear of losing
  ([Mobbin study of 859 designs](https://mobbin.com/blog/streaks-are-about-losing-a-study-of-859-streak-designs.md)).
  Already refused in `docs/DIFFERENTIATION.md`.
- **Cliffhanger short drama** was the fastest growing category by downloads in
  2025, up 278% ([9to5Mac on Sensor Tower](https://9to5mac.com/2026/01/21/sensor-towers-state-of-mobile-2026-tiktok-dominates-ai-apps-surge-games-lose-ground/)).
  Growth here is not a reason to copy. That this works by holding people is my
  judgement.
- **Live location by default.** See section 1.

For our Explore tab: it is drawn as a list, newest first. Keep it a list that
ends, with nothing that plays by itself and nothing suggested by a machine.
**Proposal:** a channel you join starts silent. The design has a "Channels"
switch in notifications; I found nothing about the default for one channel.

## 5. Also seen, no proposal

- AI assistants grew very fast in 2025 (same Sensor Tower report). We refused one
  in the chat list; nothing here changes that.
- WhatsApp tested a voice message after an unanswered call
  ([GSMArena](https://www.gsmarena.com/whatsapp_voicemail_android_beta_users-news-69156.php)).
  Our `people/call` no-answer state already offers it.

## Not settled

- Which Tajik keyboard layouts ship on cheap Androids and iPhones. `DIFFERENTIATION.md`
  says the six letters are missing from most default Cyrillic keyboards; a phone
  may still offer a Tajik layout that only needs switching on. Ten minutes with
  real phones would answer it, and decide between a letter row and a one-time hint.
- Whether Google's voice typing accepts Tajik. Test on a phone.
- Whether our people want any of this. Nobody has been asked. A journey check-in
  and a home screen photo in particular could feel like being watched.
