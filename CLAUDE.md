# Sakina — working notes for Claude

A messenger for Tajikistan, built to become a super-app. Read `README.md` first,
then `docs/ARCHITECTURE.md`.

## Frontend

Before shipping any public-facing UI, run the `design-tells` skill in BUILD mode.
Before changing the design of an existing page, run it in AUDIT mode and show me
the report before making changes.

Never fabricate testimonials, logos, metrics, or product screenshots. Never emit
final legal text. Never remove a focus state.

## The brand is the design system, and it wins

`docs/BRAND.md` and `apps/mobile/lib/src/theme.dart` are the source of truth for
colour, type and the mark. Guardrail G8 in the skill says an existing system
overrides its defaults list — this is that system.

**The owner chose black and white "for now" on 26 December 2026.** The design in
`docs/design/app/kit/tokens.css` has it, and so does `theme.dart` since the
approved screens were built. Before that the accent was firuza (`#32BBC8`), the
glaze on Samanid tilework; the owner found it too close to WhatsApp. Do not bring
it back, or pick another colour, on your own.

Two things that look like tells and are not:

- **The app deliberately copies Telegram's layout.** `docs/UX.md` argues that
  familiarity is free adoption, and skill guardrail G10 agrees — convention
  lowers error rates in products where a mistake is expensive. The chrome is
  conventional on purpose. Judge the *temperature*, not the arrangement.
- **`tools/dev-client/` is an internal test harness**, not a product surface.
  G10 bucket: convention. Fix integrity findings there, leave the rest.

## Boundaries are enforced, not suggested

Read `docs/BOUNDARIES.md` before moving code between directories, adding a
colour, or adding an animation. The short version:

- **Sections do not know about each other.** `ui/sections/<name>/` is owned by
  that section; `ui/auth/` is sealed both ways; `ui/*.dart` is shared
  vocabulary. Cross a boundary by moving the thing into `ui/` deliberately, not
  by importing sideways. `pnpm test:boundaries`.
- **Colour lives in `theme.dart`.** No `Color(0x…)` or `Colors.<name>` anywhere
  else — a hex in a widget stops tracking the theme forever and nobody finds
  out from the code. `pnpm test:design`.
- **Every animating file declares `MOTION: <kind>`** from a fixed list of
  seven. This is what stops a new animation borrowing ТОБ's meaning, after
  which "delivered" means nothing anywhere. `pnpm test:motion`.

Each rule has been verified against a real violation. If a check blocks you, it
is almost certainly right — the fix is to cross the boundary deliberately, not
to loosen the rule.

## Which bucket is which

| Surface | Bucket | What the skill should do |
| --- | --- | --- |
| `apps/web` | undecided — see `docs/DESIGN-AUDIT.md` | ask before redesigning |
| `apps/mobile` | convention, by strategy | integrity + temperature only |
| `tools/dev-client` | internal tool | Category D only |
| `docs/brand/` | editorial | full pass |

## Before changing layout or strings

- **Layout constants live in `apps/mobile/lib/src/layout.dart` and are checked
  against `tools/device-matrix/devices.json`.** Change one and `pnpm test:devices`
  fails until you change the other. Nothing branches on a device name; the matrix
  exists to establish the 320–834 range, not to special-case phones.
- **Every user-facing string goes through `L10n.t`.** `pnpm test:l10n` fails if a
  key is missing a language or if the UI asks for a key that does not exist —
  `t()` returns the key itself on a miss, so the failure mode is a button
  labelled `chanel_name` rather than a crash.
- **There are three motion primitives and they mean specific things** — see
  `docs/MOTION.md`. The one worth defending: the light pass fires *once, on
  success*, and never while waiting. Use it for decoration and it stops meaning
  "delivered".
- **Every animation goes through `apps/mobile/lib/src/motion.dart`.**
  `pnpm test:motion` fails if an animating file never reaches the reduce-motion
  gate, or if a `duration:` is written at the call site instead of named in the
  vocabulary. Adding a looping indicator means adding its period there too.
- **There is a Flutter SDK now, so use it.** `.claude/hooks/session-start.sh`
  installs a pinned Flutter into every web session, and **`pnpm test:flutter`**
  runs the real analyzer. Run it before reporting any Dart work — the first time
  it ran it found five compile errors and a dependency constraint that could
  never have resolved. `pnpm test:dart` still exists and still runs everywhere
  without an SDK, but it is not a compiler and never was.
- **Be precise about what "verified" means for `apps/mobile`.** It analyzes
  clean, its tests pass on a computer, and it has been built for Android: APKs
  and the bundle for Google Play. `tools/android/setup.sh` installs the Android
  SDK; a new session does not have it until then. The trial app has run in an
  emulator (`tools/android/emulator.sh`, Android 9), which shows that it starts
  and works and nothing about speed. It has never been built for iOS — no Xcode
  here — and it has never run on a phone. Say which of those you mean.

## Language

**Russian first, then Tajik, then English.** The order is a product decision,
not a linguistic one: Russian is the language every part of the audience can
read, including the migrant workers in Russia who are a large share of who this
is for. A phone set to neither lands on Russian.

That does not demote Tajik in the places it decides things:

- **Fonts are still chosen on Tajik.** Tajik Cyrillic needs ғ ӣ қ ӯ ҳ ҷ. Check
  any face against those six before specifying it — Russian coverage proves
  nothing about them.
- **Layouts are still sized on Tajik.** Tajik strings run roughly a third longer
  than English, and longer than Russian too. Size against the longest of the
  three, which is almost always Tajik.
- **The picker is endonymic.** Русский / Тоҷикӣ / English, each in its own
  language. Never translate a language name into a language the reader does not
  have.
