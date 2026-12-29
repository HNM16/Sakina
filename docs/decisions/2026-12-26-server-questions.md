# Seven open questions about the server

Directors' meeting, 26 December 2026. The server team stopped at seven questions about how Sakina behaves. The
three directors answered them alone, one after another, and two of three decided. Five are settled here. Two are
about what we know about people, so they go to the owner with a recommendation.

What was decided is built and checked on the server. The app uses none of it yet.

## Settled

| Question | Decided | Who saw it otherwise |
| --- | --- | --- |
| **1.** May a phone that has just signed in sign out the others? | Yes, at once, with a second code from the email that says what it does. After the phone's first 24 hours no code is asked. An older phone may always sign out a newer one, and any phone itself. The older phones are told of every new sign-in | Nobody. Design also wanted the email to name the phone, and one code to serve for ten minutes. Not built |
| **2.** How many new people may one account write to in a day? | 20. Adding somebody you share no chat and no group with counts too. Answering never does. The app is told when the next one is possible | Engineering: 30 |
| **3.** How long is a given-up @name kept for the person who had it? | 30 days, the last name only, for people and channels alike. The old name finds nobody at once | Design: 90 days, and up to three names |
| **4.** May an admin change a channel's @name? | No, only the owner. An admin changes the title and the description | Nobody. The design is to follow, see below |
| **6.** For how long can a message be changed or deleted? | **Changed:** your own words, for 48 hours. Everybody sees «изменено», nobody is notified, and the earlier words are not kept. **Deleted for everyone:** your own, with no limit, and nothing is left in its place; only an answer that quoted it says «Сообщение удалено». **Deleted for me:** any message, always. Phones that were off learn of both | Product: 24 hours to change. Design: a channel's owner and admins may delete each other's posts |

The server refuses a change after 49 hours, not 48, so that one sent over a weak network at the last minute still
arrives.

## For the owner

| Question | We recommend | How it stands |
| --- | --- | --- |
| **5.** How long is a report kept once it is closed? | 90 days, then all of it goes. Reports of harm to a child stay until the lawyer has answered | Built and switched off (`REPORT_PURGE`). It has to be on before anybody outside gets the app |
| **7.** Who sees a person's photo? | People that person has written to, and people in a group with them. A stranger who found the @name, wrote first or reads the same channel sees the coloured letter. No setting in the first version | Built this way, because it can be opened wider later and not taken back. No screen shows a photo yet |

A group counts only if the person made it, or was added by somebody they already write with, until "who may add me
to groups" exists (row 14 of [`server-needs.md`](../design/reports/server-needs.md)).

Two more came out of the work. What was written in a room we took down is kept, shown to nobody, with no end
date: a question for the lawyer. And a member whose invitation has been used five times gets another: whether that
should end somewhere is for the owner.

## What the design still has to draw

None of these screens or lines exists yet. They come before the app is connected to these parts of the server.

- The code for signing out an older phone, on `you/devices` and `you/device`.
- «Это не я» for a new sign-in, on the older phones.
- The line when 20 new people have been reached, with the time of the next.
- The answer to somebody who reported something.
- Words for a closed account at sign-in.
- Changing and deleting a post, for its author, in a channel.
- «Изменить» gone from the menu after 48 hours.
- The channel's link as plain text for an admin who is not the owner.
