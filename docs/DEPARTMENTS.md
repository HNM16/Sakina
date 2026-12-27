# The departments

The owner asked on 27 December 2026 for more people in every department, with
separate jobs, and for the most effective arrangement rather than the cheapest.
This is the whole roster. It replaces the table of people in
[`design/TEAM.md`](design/TEAM.md) and in [`rnd/README.md`](rnd/README.md); how
each of them works is still written there.

## What makes more people useful

More people on one file get in each other's way. More people with **different
jobs** find what one person misses. So every department has the same five jobs,
and nobody holds two of them for the same piece of work.

| Job | Does | Never |
| --- | --- | --- |
| **Lead** | Splits the work so that no two people share a file. Writes what "done" means before anybody starts. Accepts or sends back | Builds |
| **Researcher** | Finds out what is true today: the platform's rules, what others shipped, what was measured. Dates and links | Recommends without a source |
| **Implementer** | Builds one piece, runs it, looks at it | Approves their own work |
| **Tester** | Uses it as a person would, on every size, language and look, and measures it | Reads the code and calls that a test |
| **Quality controller** | Built none of it. Tries to have it refused. Takes one rule out at a time to see whether a check notices | Repairs quietly: the fault goes back first |

Leads and quality controllers run on the strongest model at extra-high effort;
the others on the faster one at high effort, as the owner chose.

## Who there is

| Department | Lead | Research | Build | Test | Quality | People | Owns |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Directors** | product, design, engineering | | | | | 3 | `docs/decisions/` |
| **Research and development** | 1 | 10 desks, below | 3 who build trials | 1 who measures | skeptic, fact checker | 17 | `docs/rnd/` |
| **Movement and speed** | 1 | 1 | 3: shared, iPhone, Android | 2: browser, app | 1 | 8 | `docs/MOTION.md`, `docs/PERFORMANCE.md`, the frame checks |
| **iPhone** | 1 | 1 | 3 | 1 | 1 | 7 | `docs/design/app/kit/ios/`, what is only iPhone in the app |
| **Android** | 1 | 1 | 3 | 1 | 1 | 7 | `docs/design/app/kit/android/`, what is only Android in the app |
| **Mac** | 1 | 1 | 3 | 1 | 1 | 7 | `docs/design/mac/` |
| **Windows** | 1 | 1 | 3 | 1 | 1 | 7 | `docs/design/windows/`, when it is opened |
| **Product design** | 5: shared parts, arrival, conversations, people, you | | 9 | 1 | review board of 2 | 17 | `docs/design/app/` |
| **The app** | 1 | | 5: base, chats, people, you, arrival | 2: tests, on a phone | 1 | 9 | `apps/mobile/` |
| **Server** | 1 | | 3 | 1 under load | 1 | 6 | `services/`, `packages/`, `infra/` |
| **Security** | 1 | 1 | 2 | 2 who try to break in | 1 | 7 | its notes stay out of the repository |
| **Words** | 1 | | Russian, Tajik, English | | a reader of each against the other two | 5 | every string |
| **Shops and law** | 1 | Apple, Google | | | 1 | 4 | `docs/SHOPS.md` |

**104 roles.** They are not all awake at once. A role starts when there is work for
it and stops when the work is accepted, and the machine runs eight at a time in
one team. A department sends as many as it has separate pieces, not as many as it has.

## The ten desks of research and development

Each desk keeps its own dated notes in `docs/rnd/research/`. Half of what they
propose must make better what we already have.

| Desk | Watches |
| --- | --- |
| iPhone | What Apple gives apps, and what people with iPhones now expect |
| Android | What Google and the makers of cheap phones give apps, and what breaks on 3 GB |
| Mac | What a messenger on a Mac is expected to do |
| Windows | The same for Windows, old and slow office computers included |
| Messengers | WhatsApp, imo, Viber, Signal, and what people say of them |
| Telegram | With the Telegram watch in `docs/telegram/` |
| Everyday apps | Money, shops, transport, health: habits people already have |
| New technology | Drawing at 120 frames, networks that fail, what a phone can do by itself |
| Movement and craft | How the best apps move, sound and answer a finger |
| People | Life in Tajikistan and of those who work in Russia: phones, prices, networks |

**From an idea to the app:** a desk finds it, the fact checker opens its links,
the lead writes the proposal, a trial builder makes it work in the prototype, the
one who measures times it, the skeptic tries to have it refused, the directors
vote. They vote on something that can be tapped, not on a paragraph.

## Between departments

- One owner for every file. Anybody else asks the owner of that file.
- A piece of work goes lead, implementer, tester, quality controller, and back to
  the lead. Two refusals and the lead re-writes the brief: the brief was the fault.
- The session that runs the project commits, after running the checks itself.
- What needs the owner goes through the directors: [`DIRECTORS.md`](DIRECTORS.md).
