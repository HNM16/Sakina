# Telegram watch

What Telegram ships, how it works, and whether any of it matters to Sakina.

Two analysts and one senior run this. One analyst covers what people see and
touch; the other covers how it is built. The senior decides what is worth our
attention, because most of what Telegram ships is not for our users.

| File | What it holds |
| --- | --- |
| `features-visual.md` | Interface: screens, gestures, states, motion |
| `features-technical.md` | Protocol, storage, media, limits, sync |
| `WATCHLIST.md` | What we should adopt, adapt, ignore or watch, with reasons |
| `log/<date>.md` | What was new at each check |
| `VISUAL-CAPTURE.md` | Checklist for someone looking at the running app |

## Sources

Only what Telegram publishes. These three are readable from a cloud session:

- Desktop changelog, dated: `raw.githubusercontent.com/telegramdesktop/tdesktop/dev/changelog.txt`
- Android client source and its full string table: `raw.githubusercontent.com/DrKLO/Telegram/master/…`
- TDLib schema and changelog: `raw.githubusercontent.com/tdlib/td/master/…`

`telegram.org` and `core.telegram.org` are blocked in this environment. Seeing
the app itself needs a person, or a local session with a browser.

## Rules

- **Notes, not copies.** Telegram's clients are GPL. Read them to learn what a
  feature does; never paste code, strings, icons or artwork into this repo.
- **Every claim names its source** and the date or version. Anything inferred
  says so.
- **Interface only.** If someone captures screens from a signed-in account, no
  chats, names or numbers go into these notes.
