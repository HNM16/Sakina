# Review: taste

Reviewer: Taste. The question: does it look like a machine made it?

## Answer

Mostly not. There are no gradients, glows, cards in cards, pill labels, sparkle icons,
feature grids or invented numbers. The lists are plain, rooms are square and people are
round, and the texts are honest. What still gives it away is this: nobody has a face, an
empty box stands in for the camera, the second time zone is printed on every row, and
counts are written the way software writes them (`Участников: 7`).

No page has to be thrown away. T1 to T8 should be repaired before the owner sees it.

## What was tested, and what was not

- All 14 contact sheets, about 70 single screens at double size, night and day, mostly
  in Russian, some in English and Tajik.
- Used at 360x740 with touch: language, address, code, restoring; and name, first list,
  find a person, scan, the person's page. No page or console errors.
- The proposals for T1 to T8 and T10 were tried as overrides in my own build where the
  text says so. Nothing under `docs/design/app` was changed.
- Not tested: a real phone, the on-screen keyboard, a real iPhone, how the motion feels.

## The two scans

**design-tells** (`scan.py`, 76 files, 3 candidates)

| Finding | Where | Category | Verdict | Why |
| --- | --- | --- | --- | --- |
| Pure white | `kit/stage.css:6` | A | Justified | The bench around the phone, not the product |
| Blur | `kit/kit.css:330` | A | Justified | A photo's own preview before it is downloaded |
| No terms or privacy policy | About | D | Owner's decision | The page says "Ещё не написаны", which is true |

**anti-ai-slop** (20 tells): 13 pass, 4 fail, 3 to review. By eye all seven are false alarms:
`#E4DCCB` is a colour inside the bread picture, "quiet" is a name in the code and one
English setting, "real" and "Block and unblock." are in `needs:` notes for engineers.
No exceptions were recorded, because none is needed.

A scanner cannot see an empty box or a missing face. The findings below came from looking.

## Findings

| Id | Level | Department | In short |
| --- | --- | --- | --- |
| T1 | fix | systems | Nobody has a picture; the first two rows are both "О" |
| T2 | fix | people | The camera is an empty blue square |
| T3 | fix | people | "там 15:07" on every row of the list |
| T4 | fix | conversations | The family group's clock is not true for everyone; at night it is easy to miss |
| T5 | fix | conversations | "Участников: 7" beside "7 участников" |
| T6 | fix | conversations | The file page is empty, the file is at the bottom, its size only on the button |
| T7 | fix | you | Calls cost megabytes and are missing from the month's bill |
| T8 | fix | systems | The second button looks like a field |
| T9 | fix | arrival | Two nearly empty pages in a row ask the same question |
| T10 | polish | arrival | On the first page the product's name is the weakest text |
| T11 | polish | systems | Search by day is white on nearly white, only in Chats |
| T12 | polish | people | Grey "Создать канал" does not say what is missing |
| T13 | polish | systems | The same person is dark teal at night and pale turquoise by day |
| T14 | polish | systems | A voice message is a flat line |
| T15 | polish | people | Two QR pages, two sizes, two kinds of button |
| T16 | polish | people | The crosses in New group stop 15 px short of the field |

The exact changes are in the structured answer.

## What must not be lost

- The late sheets: "Там сейчас 23:40", it arrives at 7:00, and that is 5:00 for you. This is
  where the two time zones are the idea of the product and not a label.
- Megabytes as a decision: "Отправить, 240 КБ", the month's bill, "Освободить 191 МБ".
- Plain lists, tone in place of outlines, square rooms and round people.
- The family's own words: "Соати 7, бо вақти мо", "Имрӯз нон пухтам".

## Good, and left alone

- Day is as good as night. White bubbles on the blue-grey ground read well. T11 and T13
  are the only two places where day is behind.
- You: data, storage and devices are the strongest pages of the product.
- Nothing is strange only to look hand-made. No false textures, no tilted things.
- The level of finish is close to `docs/telegram/visual-current.md`. Telegram is ahead in
  two places: faces, and voice messages.

## Smaller things, not in the structured answer

- `kit.seen.*`: "в сети 3 ч назад" and "в сети на этой неделе" are stiff Russian. Plain
  "вчера" is not the repair, because "вчера, там 15:07" reads as yesterday at 15:07. For
  the copy desk.
- "Осталось приглашений: 4", "Не отправлено сообщений: 2", "Пропущенных: 2" have the
  same cause as T5. They need `people.n.*` forms of their own. For the copy desk.
- `conversations/viewer`: the two buttons are 8 px from the edge, elsewhere 16. The photo
  runs to the edge there, so it is not disturbing.
- `you/edit`: Save is lit when nothing has changed; in username and group editing it is grey.
- "Сохраняем" in Arrival, "Сохраняется" in You.
- The disabled button has the same fill as a field. After T8 this is much less visible. If it
  is changed, not to `--bar` inside sheets: at night a sheet has that same colour.
- The write button covers the time of the last row in the chat list. Every messenger does this.
