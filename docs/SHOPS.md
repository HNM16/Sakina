# Getting into the App Store and Google Play

Security department, 26 December 2026. One list for both shops.

**What this rests on.** Apple's pages and Android's developer pages were opened and read on this date.
Google Play's own help site (`support.google.com`) refused our connection, so it was left alone. Rules marked **(G)**
come from search summaries of those pages. Somebody must open each one before we submit.

**Where the app is.** The app passes the analyzer. It has never been built for Android or iPhone, and nobody has
seen it run. The Android and iPhone folders are not in the repository. "Fine" below means "the code or the build
tool says so", not "seen on a phone".

Who: **app** = Android and iPhone teams, **server**, **design**, **security**, **owner**, **lawyer**.

## 1. Before the first test build

Google allows up to 100 internal testers (G). Apple allows [100 people from our own account, and up to 10,000 others][testflight]
once it has looked at the first build. Test builds [should keep the shop's rules too][guidelines] (2.2).

| # | The rule | Where we stand | What to do | Who |
| --- | --- | --- | --- | --- |
| 1 | The app's id [cannot change after the first upload][app-info] | Two ids in our own papers: `tj.sakina.app` in `docs/PUSH.md`, `tj.sakina.sakina` from the README command | Choose one for both shops. We suggest `tj.sakina.app`. Settle the domain first | owner, app |
| 2 | An uploaded app must be signed with our key. To use one key in Google Play and outside it, [give Google our own key at the start][signing] | The template signs with a throwaway key | Make the signing key and a separate upload key. Keep two copies outside the repository. If it is lost, copies installed outside Google Play can never be updated | security |
| 3 | The app must work for a person who is not us, and [on IPv6-only networks][guidelines] (2.5.5) | The built-in address is a developer's own computer | A hosted server on our domain with `https` and `wss`, tested on IPv6. Build with those addresses | server, app |
| 4 | Two people must be able to talk | The server can save a name and find a person since 26 December (rows 1 and 2 of `docs/design/reports/server-needs.md`). The app does not call it yet | Connect the app | app |
| 5 | [No placeholder or empty parts][guidelines] (2.1) | Calls and Explore are tabs with nothing in them | Leave both tabs out until they work | app |
| 6 | iPhone must [say why it asks][guidelines] for camera, photos and microphone (5.1.1) | The template has no such texts; the photo picker needs them | Write each in Russian, Tajik and English. Do not ask for contacts or location | app, design |
| 7 | iPhone apps need a [privacy manifest][manifest], and [so do the listed libraries][sdks] | Most libraries carry one. We have none for the app itself. For `firebase_core` and `path_provider` we found none in the Flutter part | Add ours. Check the finished build with Apple's own report | app |
| 8 | [Xcode 26 and the iOS 26 kit][upcoming], since 28 April 2026 | No Mac here, no build | Get a Mac or a paid cloud build | owner, app |
| 9 | Google: [Android 16 (API 36)][target], [64-bit][bits], [16 KB memory pages][pages] | Our Flutter version sets 36 and should meet the other two. Not proven | Prove all three on the first build | app |
| 10 | Android will ask [who made an app, even outside Google Play][verify]. The worldwide start is January 2027, shop by shop, then every country and every way of installing, over some months. No date is given for Tajikistan | Nothing registered. The plan to hand out an APK depends on this | Register the app from the same Google account. The [free account stops at 50 phones][limited] and is for non-commercial use | owner |
| 11 | A name, an icon and working notifications | The template says "sakina", with Flutter's icon. Google services and one build setting the notification library needs are missing | Put the two platform folders in the repository, with name, icon and these settings | app |
| 12 | Say truthfully what device it is | The app always says "android" and "Flutter client" | Send the real platform and phone name; `you/devices` shows them | app |

## 2. Before a public release

### Refused without these

| # | The rule | Where we stand | What to do | Who |
| --- | --- | --- | --- | --- |
| 13 | Apps with people's posts need a [way to report, with a timely answer][guidelines] (1.2). Google asks [the same (G)][g-ugc] | Screen `people/report` is drawn. The server takes reports and keeps a queue the team reads with `pnpm reports`; the app has nothing | Connect the app, name who reads the queue, and send an answer to the sender. Offer it on every person, group, channel and received message; today it is missing on people you know and on group pages. Add two reasons: sexual content, and harm to a child | server, app, design |
| 14 | A way to [block a person][guidelines] (1.2). Google [requires it where people write one to one (G)][g-ugc] | Drawn. The server refuses the message, the invitation to a group and a new chat; the app has nothing | Connect the app | app |
| 15 | A [filter for objectionable material][guidelines] (1.2), and we must remove what breaks the rules | File types are checked. The server can refuse words in names, @names and open titles, but the list itself is empty | Write the list in three languages, and build a tool to take content down and close an account. Private chats: reports only | server |
| 16 | A person who can make an account must be able to [delete it in the app][deletion]. Google also wants [a web page for it (G)][g-deletion] | Drawn as `you/delete-account`. Not built. No web page | Build both. The web page can be a simple form that names Sakina | server, app |
| 17 | Apple says deletion [includes what the person shared with others][deletion]: photos, videos, texts. If a law makes us keep something, we must say so | **Our design says the opposite**: sent messages stay (decision 8 in `owner-decisions.md`) | Delete the person's messages for everyone, or have the lawyer write down what stays and why. Then change the dialog in three languages | owner, lawyer, design |
| 18 | A privacy policy, [linked in the shop and in the app][guidelines] (5.1.1). Google wants [an open web page, not a PDF (G)][g-privacy] | None, and no place for it in the app | The lawyer writes it from part 5. Link it at sign-up and in About | lawyer, app |
| 19 | People must [accept the rules before they post (G)][g-ugc] | No terms, no such step | Add the step to sign-up. Store which version was accepted, and when | lawyer, design, app, server |
| 20 | [Contact details in the app][guidelines] (1.5) and a [support page that has them][version-info] | About says "Not written yet" | A support page and address, then fill About | owner, design, app |
| 21 | The reviewer must [get in and see everything][guidelines] (2.1): a demo account that never expires, with the server on. Google wants it [to work from anywhere, with English notes (G)][g-access] | A reviewer sign-in exists. The accounts do not | Three accounts with chats, a group and a channel in them, and one spare to delete. Notes in English | server, security |

### Forms and pages

| # | The rule | Where we stand | What to do | Who |
| --- | --- | --- | --- | --- |
| 22 | Google's [child safety rules (G)][g-child]: a public page, a report in the app, a named contact, action on abuse material. They name social, dating and anonymous chat apps, not "communication" | None | Do it anyway: channels bring us close to "social" | owner, lawyer, server |
| 23 | Apple's [privacy labels][labels] and Google's [Data safety form (G)][g-safety]. What our libraries collect [counts as ours][data-use] | Facts are in part 5 | Fill both from one sheet and check it against the release build | security |
| 24 | [Age questions][age]. Chat alone can be 4+. A feed or search that spreads posts to many is 13+. If our terms set a higher age, [we must raise it][age-set] | No minimum age decided | Decide the age. Do not name under-13s as an audience in either shop | owner, lawyer |
| 25 | [Laws on checking age][age-laws] hold in Texas and Brazil today, in California from 1 January 2027, with more to come | Not built | Leave the USA and Brazil out at first | owner |
| 26 | Say whether we are [a trader in the EU][trader], even if we do not sell there. Without it the app is taken off EU shops. A trader's address, phone and email are shown | Not decided | Not opening in the EU gives the simplest answer | owner |
| 27 | [Encryption questions][export]. France asks for its own paper | We use only the standard kind | Leave France out. Set the key in the app. Ask the lawyer about a yearly US report | app, lawyer |
| 28 | Countries. We answer to [the law of each one][guidelines] (5) | Not decided | We suggest Tajikistan, Russia, Kazakhstan, Kyrgyzstan and Uzbekistan first. China needs extra papers: leave it out. Lawyer checks Tajik and Russian law first | owner, lawyer |
| 29 | Page texts. Apple: name and subtitle 30 letters each, description 4,000. Google (G): name 30, short line 80 | None | Apple [has no Tajik][languages]: Russian, and English (U.K.), which is what its Tajik shop shows. Google: Russian and English; Tajik was not found in its list | design |
| 30 | Pictures. Apple: [1 to 10 for a phone, and an iPad set if iPad is supported][shots]. Google (G): 2 to 8, an icon of 512, a banner of 1024 by 500 | None can be taken before a build | Take them from the real app, with invented people. No drawings of features we lack | design, app |
| 31 | iPad | The template says yes to iPad, untested | Test on one, or say iPhone only for the first version. Apple [prefers that iPhone apps also run on iPad][guidelines] (2.4.1) | app |
| 32 | A personal Google account opened after November 2023 needs [12 testers for 14 days in a row (G)][g-testers], then a review of about a week | No account | A company account avoids this. Otherwise collect 12 people now | owner |
| 33 | Asking to send notifications [should come when the reason is clear][notify] | The app asks right after sign-in. The design asks after the first message. The text is always Tajik | Follow the design. Use the reader's language | app, server |

### Already fine, or not for us

- Sign-in is our own (email code), so Apple's rule about "Sign in with Apple" (4.8) does not apply.
- Photos come through the system picker. No Android permission to read the gallery is asked for.
- The app works without notifications, and a notification carries no message text.
- No advertising, no tracking and no analytics library in the phone app.
- Our own name, mark and colours. Keep every other messenger's name out of the shop pages. Apple refuses
  [copies of popular apps][guidelines] (4.1). We read that as: a familiar layout is allowed, a look-alike is not.

## 3. What can wait

| When | What | Who |
| --- | --- | --- |
| 1 February 2027 | Google [stops updates that lack 16 KB pages][pages] | app |
| April 2027 | Google asks every app to [work on foldables][adaptive]: [turning, split screen, keyboard, mouse][tier3]. It also wants 3 foldable pictures. An app that does not can no longer publish or update | app, design |
| April 2027 | Apple wants [iPhone Duo pictures][shots] from apps built with the iOS 27.1 kit | design |
| August 2027 | Google moves to [API 37][adaptive] | app |
| With calls | iPhone must [show the system's call screen][pushkit]. Android must [declare what runs in the background][fgs]. Both need the microphone text | app |
| With voice messages | Microphone permission and "audio" in both privacy forms | app, security |
| With "city of a device" | A city worked out from a network address [counts as location][data-use]. Declare it, or do not build it | server, security |
| With payments | A bank-like service must come from [a company, not a person][guidelines] (5.1.1) | owner |
| With each new feature | Go through both privacy forms again | security |

## 4. What only the owner can do

| What | Why | Cost | Time |
| --- | --- | --- | --- |
| Choose: company or person | A person's legal name is shown as the seller. A company skips the 12 testers and can add payments later. **We suggest a company** | Registering a company: not checked | Before both accounts |
| Company number (D-U-N-S) | Both shops ask a company for it | Free | [Apple][duns]: up to 5 working days, plus 2. Google: [up to 28 days][verify-faq], or 30 (G) |
| [Apple developer account][enroll] | Sharing iPhone tests, notifications and the shop. Trying it on our own phone from a Mac is free. A company also needs its own website and an email on that domain. **Ask Apple first whether it accepts Tajikistan: no page we read says** | 99 USD a year | Usually a day after payment; longer if papers are asked for |
| [Google Play account (G)][g-account] | The shop, and Android's check of who made an app | 25 USD once | Identity check: no time given |
| Own `sakina.tj` | App id, links, support address, company check | Not checked | First |
| Hire a lawyer | Privacy policy, terms, minimum age, child safety, what stays after deletion, Tajik and Russian law, the US report | Not checked | Start now: public release waits for this |
| Decide what deletion deletes | Line 17. The design goes against Apple's text | Nothing | One decision |
| Name who reads reports | Russian and Tajik, every day, with a second person. We suggest an answer within a day | That person's time | Before release |
| Name, address, phone and email to show | Both shops publish some of them | Nothing | Before the accounts |
| Server country and hosting | Privacy policy, About, and the law on where data is kept | Not checked | Before the first test |
| A Mac or a cloud build | No iPhone build without it | Not checked | Before the first iPhone test |
| Firebase project and Apple's notification key | Notifications | Google's price page refused us; not checked | After the accounts |
| Countries for the first release | Lines 25 to 28 | Nothing | Before the forms |

## 5. Facts for the lawyer

**This is not a privacy policy.** It is what the code does on 26 December 2026. "No limit" means that nothing in
the code deletes it yet. Every "no limit" needs a period from the owner and the lawyer.

| What | Why | Who sees it | How long |
| --- | --- | --- | --- |
| Email address | Sign in; one account for each person | The person; our team; the company that sends the code | No limit |
| Name, @name, photo, about. The name is empty until the person gives one; the photo is planned | So people know who writes | People in shared chats; for @name, anyone who searches it | No limit |
| Messages, captions, photos, videos, files and their names | To deliver them and keep the history | Members of the chat. **Our team can read them on the server**: they are protected on the way once we use `https`, and are not end-to-end encrypted | No limit |
| Groups and channels: title, description, members, roles, how far each has read, when they joined and left | To run them | Members; our team | No limit |
| Phone: a random number for the installation, platform, device name, notification address, last use | Sign-in on several phones; notifications | The person; our team | No limit |
| Sign-ins | To stay signed in | The person; our team | Valid 90 days; the record has no limit |
| Email codes, stored scrambled | To prove the address | Nobody can read the code | Valid 10 minutes; the record has no limit |
| Sign-up attempts: installation number, scrambled network address, email, time | To stop mass accounts | Our team | Counted for 24 hours; the record has no limit |
| Who invited whom | Invitations; abuse | Our team; the design will show it to the invited person | No limit |
| Bans: whom, why, when | Safety | Our team | Kept on purpose, also after a ban ends |
| Network address in the server's log | Faults and abuse | Our team | Set by the hosting; not decided |
| Online or not | To decide whether to send a notification | Nobody | About 90 seconds |
| Notifications: a general text and the numbers of the chat, message and sender | To say something came | Google, and Apple on iPhone | Set by them |
| On the phone itself: chats, opened files, language, theme | Speed; reading offline | Whoever holds the phone | Chats: until sign-out. The rest: the app team will confirm |

**Not collected:** contacts, location, advertising numbers, use statistics, crash reports, payments.
Before we say "no location", the app team must check what a camera writes inside a photo file.

**Outside companies:** the email sender (the code allows for Resend), Google Firebase, Apple, and the hosting company.
None is signed up yet, as far as the repository shows.

**Will change the answers when built:** reports, blocks, voice, calls, last seen, city of a device, phone number.

**First answers for the forms, to be checked on the release build**

- Apple: email, name, messages, photos or videos, other user content, user ID, device ID. All tied to the person,
  all to make the app work, none for tracking.
- Google: name, email, user IDs, in-app messages, photos, videos, files, device IDs. "Encrypted on the way": yes,
  only when the release uses `https` and `wss`. "People can ask for deletion": yes, only when line 16 works.

**The policy must cover:** what we collect and how; every use; who else receives it, and that they protect it
equally; how long we keep it and how it is deleted; how to withdraw consent; how to delete the account and what
stays; who we are and how to reach us; the minimum age; the server country.

**Questions for the lawyer**

1. What may stay after an account is deleted, and under which law?
2. How long do we keep each line above?
3. What do Tajik and Russian law ask of a messenger: registration, where data is kept, requests from the state?
4. What minimum age, and what do we do about younger people?
5. What must we do, and whom must we tell, when somebody reports abuse of a child?
6. Do we owe the USA a yearly report about encryption?

## 6. Pages that refused us

Left alone, not worked around: all of `support.google.com` and `play.google.com`; `firebase.google.com`;
`docs.flutter.dev`; `docs.github.com`; Apple's standard licence text; Apple's support page 118205.

[guidelines]: https://developer.apple.com/app-store/review/guidelines/
[deletion]: https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion
[enroll]: https://developer.apple.com/help/account/membership/program-enrollment
[duns]: https://developer.apple.com/help/account/membership/D-U-N-S
[upcoming]: https://developer.apple.com/support/upcoming-requirements/
[trader]: https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements
[testflight]: https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview
[age]: https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions
[age-set]: https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating
[age-laws]: https://developer.apple.com/support/age-assurance/
[export]: https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption
[sdks]: https://developer.apple.com/support/third-party-SDK-requirements/
[manifest]: https://developer.apple.com/documentation/bundleresources/privacy-manifest-files
[shots]: https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications
[languages]: https://developer.apple.com/help/app-store-connect/reference/app-information/app-store-localizations
[version-info]: https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information
[app-info]: https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-compliance-information
[labels]: https://developer.apple.com/app-store/app-privacy-details/
[pushkit]: https://developer.apple.com/documentation/pushkit/responding-to-voip-notifications-from-pushkit
[target]: https://developer.android.com/google/play/requirements/target-sdk
[bits]: https://developer.android.com/google/play/requirements/64-bit
[pages]: https://developer.android.com/guide/practices/page-sizes
[adaptive]: https://developer.android.com/blog/posts/google-play-adaptive-quality-standards
[tier3]: https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/tier-3
[verify]: https://developer.android.com/blog/posts/android-developer-verification-2027
[verify-faq]: https://developer.android.com/developer-verification/guides/faq
[limited]: https://developer.android.com/developer-verification/guides/limited-distribution
[signing]: https://developer.android.com/studio/publish/app-signing
[data-use]: https://developer.android.com/privacy-and-security/declare-data-use
[notify]: https://developer.android.com/develop/ui/views/notifications/notification-permission
[fgs]: https://developer.android.com/about/versions/14/changes/fgs-types-required
[g-ugc]: https://support.google.com/googleplay/android-developer/answer/9876937
[g-deletion]: https://support.google.com/googleplay/android-developer/answer/13327111
[g-privacy]: https://support.google.com/googleplay/android-developer/answer/10144311
[g-access]: https://support.google.com/googleplay/android-developer/answer/15748846
[g-child]: https://support.google.com/googleplay/android-developer/answer/14747720
[g-safety]: https://support.google.com/googleplay/android-developer/answer/10787469
[g-testers]: https://support.google.com/googleplay/android-developer/answer/14151465
[g-account]: https://support.google.com/googleplay/android-developer/answer/6112435
