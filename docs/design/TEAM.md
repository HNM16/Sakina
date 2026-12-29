# The design department, and how it works

Replaces the November sprint plan, which was six department heads each writing
a full analysis of the codebase at the same time. It hit the usage limit four
times and never produced one report. What changed:

| November | Now |
| --- | --- |
| Analyse first, build later | Build in the first hour; the prototype is the plan |
| Reports in a temporary folder, lost with the machine | Everything in this repo, committed after every stage |
| Heads could not start their own workers, so work stalled | A workflow script passes work between managers and employees |
| Model and effort were hoped for | Pinned per agent and checked in the transcripts |
| Quality judged from code | Judged from pictures: `tools/design-lab/check.mjs` |

## Who

**The full roster since 27 December 2026 is in [`docs/DEPARTMENTS.md`](../DEPARTMENTS.md).** The table below
is how the first rounds were staffed.

Managers and seniors run on Opus 5.6 at extra-high effort. Employees run on
Sonnet 5.6 at high effort. Managers write the brief and review pictures;
employees build.

| Department | Manager's job | Employees | Owns |
| --- | --- | --- | --- |
| Design direction | The session itself: direction, integration, final say | | `DIRECTION.md`, `kit/runtime.js`, merging |
| Design systems | Colour, type, corners, components, both themes | 1 | `app/kit/` |
| Arrival | First minute: language, sign-in, name, first empty list | 2 | `app/screens/arrival/` |
| Conversations | List, chat, group, channel, media, voice, failures | 2 | `app/screens/conversations/` |
| People and discovery | New chat, profiles, groups, channels, Explore, Calls | 2 | `app/screens/people/` |
| You and settings | Profile, appearance, data, devices, privacy, About | 2 | `app/screens/you/` |
| Review board | Rejects generic work; accessibility; Russian and Tajik copy | | reports only |
| Telegram watch | What Telegram ships, visual and technical | 2 | `docs/telegram/` |
| iPhone team | Apple's Liquid Glass, and everything an iPhone owner expects | up to 5 | `app/kit/ios/` |
| Mac team | The first Mac design | up to 5 | `docs/design/mac/` |
| Android team | Google's Material 3 Expressive, on cheap phones first | up to 5 | `app/kit/android/` |
| Research and development | New features, and making what we have better: movement, look, speed | 4 | `docs/rnd/` |
| Security | Keeps Sakina safe, and ready for the App Store and Google Play | 4 | reports to the session only; `docs/SHOPS.md` |

Three directors (product, design, engineering) decide what gets built and bring
only the serious questions to the owner: [`docs/DIRECTORS.md`](../DIRECTORS.md).

## How one screen gets made

1. The manager writes the brief: each screen's job, its states, its words.
2. An employee builds it, runs the checker, looks at the pictures, fixes.
3. The manager looks at the same pictures and accepts, or sends it back with
   exact changes.
4. The review board, which built none of it, tries to reject it.
5. The director assembles the prototype and commits.

Nothing in the shipping app (`apps/mobile`) changes until the owner has seen the
prototype. `CLAUDE.md` requires that for restyling existing screens.

## The checker

`node tools/design-lab/check.mjs <department>` photographs every screen in both
themes and measures overflow, cut text, contrast, tap size, missing
translations, dead controls and stray colours. It cannot see whether a screen is
any good. That is what the managers are for.

## After approval

The screens become Flutter, one department at a time, in the same order, with
the same people. The engineering tracks from November (the in-app demo server,
the Android build) are still needed for an installable app and come next.
