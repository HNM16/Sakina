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
| `LESSONS.md` | What each design department should take from all this |

## Sources

Only what Telegram publishes itself.

- **Look and motion:** the pictures and demo videos in its blog posts,
  `telegram.org/blog`. Videos download as MP4; pull frames with `ffmpeg` and
  look at them.
- **Exact sizes, colours and timings:** the open-source clients on
  `raw.githubusercontent.com`: `DrKLO/Telegram` (Android),
  `TelegramMessenger/Telegram-iOS`, `telegramdesktop/tdesktop`, and
  `Ajaxy/telegram-tt` (Telegram Web A).
- **How it works:** `core.telegram.org/api`, the API layer history, and TDLib's
  schema and changelog (`tdlib/td`).
- **What shipped when:** `telegram.org/blog`, `telegram.org/evolution` and the
  dated desktop changelog.

`telegram.org` and `core.telegram.org` are allowed in the `sakina` cloud
environment, not in the default one.

## Rules

- **Notes, not copies.** Telegram's clients are GPL. Read them to learn what a
  feature does; never paste code, strings, icons or artwork into this repo. Downloaded
  pictures and videos stay in the scratchpad.
- **Every claim names its source** and the date or version. Anything inferred
  says so.
- **Interface only.** If someone captures screens from a signed-in account, no
  chats, names or numbers go into these notes.
