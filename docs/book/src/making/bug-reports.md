# Bug reports and their replay

A player says "something is wrong" from inside the game ([for players](../playing/reporting.md)),
and whoever makes the game replays it with one command. The game makes the report in
`src/report/`; `tools/replay/` replays it. The form below is a contract: the game, the replay
and whatever receives reports keep to it, and `tests/test_bug_report.gd` holds the game to it.

## The report

One JSON object, UTF-8, at most 2 MB with the picture
([in exact bytes](#how-large-a-report-may-be)). A reader ignores fields that it does not
know. No name, address, account or browser string goes into it; the names in it are those the
player gave in the game, as they stand in the save.

<!-- report form -->
```json
{"format": "nokomon-report", "version": 1, "id": "<32 hex, random, made once per report>",
 "words": "<what the player wrote, 0 to 1000 characters>",
 "game": {"commit": "<full hash or empty>", "system": "web|linux|windows|macos|android|ios|freebsd|other"},
 "window": {"width": 1280, "height": 720, "touch": false, "last_input": "keys|mouse|touch|pad"},
 "place": {"region": "brassleaf_fernwood", "position": [1400, 610],
           "screen": "world|battle|talk|satchel|party|journal|progress|pause|start|other"},
 "start": {"kind": "new_game|load|battle|region", "save": {"version": 3, "...": "as in a save file"},
           "tick": 1234, "battle": {"kind": 0, "place": "forest", "creatures": {"party": [], "sanctuary": []}},
           "steps_lost": true},
 "steps": [[1240, "press", "move_right"], [1300, "release", "move_right"]],
 "now": {"save": {"version": 3}, "battle": {"hp": [[18, 0], [7]], "active": [0, 0], "asked": "action|replacement|over",
         "result": "", "choosing": true, "focus": "Techniques", "state": {"...": "BattleState.to_dict()"}}},
 "log": ["last lines and errors of the engine"],
 "picture": "<PNG, base64, at most 1 MB, or empty>"}
```
<!-- end of report form -->

- `start` is the state the steps begin from: the last begin of a new game, a load or a battle
  (`kind`). A battle start holds who fought whom (`creatures.party` against
  `creatures.sanctuary`, in the form of a save) and `kind` as `BattleState.Kind`, 0 wild, 1 rival,
  2 guardian; `battle` is null otherwise. `steps_lost` is there only when the ring had to let go of
  steps after the start. The game has one region, so `region` never starts anything yet.
- `now.battle` is null outside a battle. `asked` is what the battle waits for, `choosing` whether its
  menu is open (false while its words go by and no press is taken), `focus` the name of the button
  that has the focus.
- `tick` and the first number of every step are physics ticks, 60 a second, counted since the game
  started. The places of `click`, `touch` and `drag` are on the picture, in the pixels of the canvas;
  `width` and `height` are the window's.

### How large a report may be

Three limits hold at once, and each counts something else. `ReportFormat.check` refuses a report
that is over any of them.

| What is counted | At most | In `ReportFormat` |
| --- | --- | --- |
| the whole report: every byte of the JSON text in UTF-8, with its whitespace and the picture in base64 | 2,097,152 bytes (2 MiB) | `MOST_BYTES` |
| the picture alone: the bytes of the PNG file, decoded from base64 | 1,048,576 bytes (1 MiB) | `MOST_PICTURE_BYTES` |
| the picture unpacked: width × height, as its PNG header gives them | 16,777,216 pixels (4096 × 4096), and no side over 16384 | `MOST_PICTURE_PIXELS`, `LARGEST_WINDOW` |

Exactly the limit is accepted and one more is refused; `tests/test_report_total_size.gd` holds the
first and `tests/test_report_picture_size.gd` the second. The limits of the words, the steps and the
log apply as well.

A tool that writes reports counts once, at the end: make the JSON text, encode it, and take the
length of those bytes. The count of characters is too low, since `é` is one character and two bytes.
The picture is in the text already, so do not add its size again. Base64 makes it a third larger:
the largest picture takes 1,398,104 bytes of the text and leaves 699,048 for everything else.

```python
import base64, json

report["picture"] = base64.b64encode(png).decode("ascii")  # png: at most 1,048,576 bytes
body = json.dumps(report, ensure_ascii=False).encode("utf-8")
if len(body) > 2_097_152:  # the picture is counted in here
    raise ValueError(f"the report has {len(body)} bytes")
```

Write or send `body` as it is. To serialize again with other whitespace or escapes changes the
count: `\u00e9` for `é` is six bytes instead of two.

### Steps

| Kind | Parts after tick and kind | What |
| --- | --- | --- |
| `begin` | `new_game`, `load`, `battle` or `region` | a start point |
| `press`, `release` | an action of the input map | a key or a button, never a letter typed into a field |
| `click`, `unclick` | mouse button, x, y | a mouse button |
| `touch`, `lift`, `drag` | finger, x, y | a finger; at most one drag a tick for each |
| `typing` | | something was typed into a field; the letters are not kept |
| `size` | width, height | the window changed |
| `pause`, `focus` | 1 or 0 | the game stood still or went on; the window lost or got the focus |
| `battle` | `move` and its ID, `switch` and a party place, `offer`, `withdraw` | a choice in a battle, as `BattleState` takes it |

The ring (`ReportRing`) keeps 8192 steps in packed arrays, the steps since the start and at least the
last two minutes; a stick that moves many times is one press. A step costs about a microsecond
(0.6 to 1.2 µs measured on a laptop) and the ring does not grow; `tests/test_bug_report.gd` measures
both and allows at most 25 µs a step, room for a slow phone or a busy machine.

## In the game

`BugReporter` is an autoload: a layer above all others and the last node under the root, so it hears
every press before anything else, whatever has the focus. F8, Back on a gamepad, *Something Is
Wrong* in the pause menu, and for touch a small **REPORT** button and two fingers held still for 90 ticks open it.
A finger on the ring or on a button of touch does not count as held still: a thumb that walks and
another that presses or rests open nothing, however long.
The **REPORT** button shows only beside the pause button of touch, so only while the player may walk, and there it
covers nothing (left of it when wide, below it upright; at least 44 points for a finger). Every other
screen fills the window, so there the two fingers do it. At the press it
takes the state and the picture, before its own window is drawn; then the tree stands still
(`InputGuard` leaves it so) and the controls of touch let go of every finger, so that nobody walks
on; when the window closes everything goes on, the focus too.
`Main` tells it the start points, the battle choices (from `BattleScreen`'s own signal) and what the
game looks like now; the battle screen itself is not changed.

The commit comes from `res://commit.txt`, which `scripts/build_game.sh` puts into every game file it
builds (it lies in the project only while the game is exported); a game run from a checkout asks
git; else it is empty.

## In the workshop

The [live workshop](live.md) takes reports only if it is started with `--reports`:

```sh
tools/live/nokomon-live start --reports
```

This is the one switch, and it is off unless you give it. Without it the form has no **Send** for the workshop, `replay`
is refused, no folder for reports is made, and nothing that is checked for the sake of reports can stop the start. To
change it, end the workshop and start it again with or without the word. Reports from before stay where they are
while it is off. The rest of this section is about a workshop with the switch on.

It adds a delivery function to the same form. **Send** goes over the game's existing connection.
The room comes from that connection. No part of a report is chat, even a line beginning with a slash. The workshop
checks the 2 MiB limit before starting Godot, then calls Godot directly with `replay.gd` and `--check-only` for the same
`ReportFormat.check` as a replay. Only one check runs at a time, for up to 25 seconds. Only after the file and the
notice are written does the game get a receipt for this send and show its thanks. A busy workshop, a broken connection
or no receipt within 30 seconds leaves the player a file option. Nothing goes into the page's outbox.

`listen` gives the agent “a report”, its room, its wish number and a private file path. For example, a report numbered
7 in `home` takes one command to replay, `tools/live/nokomon-live replay 7 --room home`. Another room cannot replay
that number. The temporary closed room counts towards the room and game limits. It waits up to 20 seconds for a
place and allows 100 seconds for the replay. The workshop uses its own replay code with fresh user data, so edits
in the player's checkout do not run. Nor does the commit that a report names: it is only printed, and nothing
checks it out, builds it or runs it. On Windows and Linux the workshop
checks that the engine and its children have exited before returning the place. If supervision is unavailable,
save the report as a file. Keep the workshop home and the served build in separate trees. The results stay
beside the report when the room closes. At most 200 reports can be outstanding.
Files and results go away when the workshop forgets the corresponding completed wishes.

A check and a replay need the project imported at the commit that it is at. The workshop does that in the background
when it starts, for up to half an hour and apart from the limits above. It counts as done only when an import has come
to its end without an error for exactly this commit, so one that was cut off is done again, and so is the one of another
commit. Until then a report is not taken, the player can save it as a file, and `replay` says to ask again later. Either
of them begins the import again if none is running.

## Where it goes outside the workshop

Only when the page that serves the game has
`<meta name="nokomon-reports" content="/some/path">` and the path is of the page's own origin
(`ReportSending.resolve` refuses every other address, `//host` and `https://other` alike) is a
report sent there, with POST as `application/json`. A redirect is not followed. Without that line
nothing is sent and no request leaves.

The game reads the answer, at most 4096 bytes of JSON, as plain text and never as markup:

| Answer | What the player sees | The report |
| --- | --- | --- |
| 201 `{"status": "received"}`, also for a repeat of an `id` that is stored | "Thank you, it is written down." | stored by the page |
| 200 `{"status": "blocked", "reply": "..."}` | the reply in full, *Send without the Words* beside *Back to the Game* | nothing was stored; sent again only without the words, with a new `id` |
| 400, 411, 413, 415 `{"error": "..."}` | that the page does not take it, and *Save as a File* | never sent again |
| 409, 429, 503 | that it goes at the next start if queued | tries again with the same `id` if the game can record the temporary failure |
| interrupted request, redirect, missing or unrecognized answer | delivery is uncertain, with *Save as a File* | never retried automatically |

Before each POST the game marks the report as in flight in the page’s local storage and reserves
room for a reply. If storage is unavailable or five reports are already waiting, including those
on their way, the game offers a file without sending the new report.

Tabs share the outbox. Each send holds a Web Lock for that report until the request
finishes. A second tab skips a busy report. It can dismiss an answer only if the saved
record still matches the one it showed. A separate lock protects the five-slot count.
If Web Locks are unavailable, the game offers a file and leaves saved reports alone.

An interruption could hide a refusal. A repeated ID prevents a duplicate of a stored report,
but it cannot tell the game whether the page blocked the words. The game offers the original
as a file on restart, including for old reports without a delivery state. Safe automatic recovery
would need a way to check the result by ID alone. The page provides no such check.

If the player has closed the form, a thank-you opens nothing. Other answers wait until the
player can walk in the world again, after any battle, talk or name entry. A blocked reply or
refusal replaces the in-flight record in one write. If replacement fails, the game tries to
save the answer separately. That answer takes precedence over the original until shown.
If all writes fail, only this session can show the reply. When storage returns the original
may still appear as an uncertain delivery. If cleanup fails a notice may appear again.
Clearing site data clears waiting reports and replies.

To check a Web export on loopback, use a fresh browser profile and a local test receiver.
Use synthetic words only. Hold a POST open and reload as soon as it arrives. Check for a file
offer and no second POST. Repeat with blocked and refused answers, denying writes and removals
after the POST and restoring access on reload. Deny just the separate answer write or just
replacement and check that the exact reply survives a reload, then disappears after it is
shown. Deny storage before sending and check for a file offer without a POST.

In two tabs, start the same waiting report together. Hold the single POST open while
the second tab reads the file offer. Return a blocked reply before dismissing that old
offer. Reload and check that the exact reply remains and no POST follows. Repeat with
Web Locks disabled and check that neither sending nor dismissal changes the outbox.

## Replay

```sh
tools/replay/nokomon-replay report.json            # results in report-replay/
tools/replay/nokomon-replay report.json out --window
```

See `tools/replay/README.md`. The replay checks the report as data from outside (`ReportFormat.check`:
type, size and known IDs, including whole sides of 1 to 16384 pixels for the first window and every
resize step; the picture's size from its PNG header before it is unpacked, at most 4096 ×
4096 pixels; ticks of at most a year, and steps at most a day of play after the start; nothing in it is
loaded as code, a path or a resource). Letters in it that would steer a terminal are written as escapes
such as `\u001b`, and of the files in the folder for the results only its own are replaced. It says whether its
commit is the checkout's, and writes the state before, the steps, the state after, a comparison with
`now` (the same, or where it differs first), the picture and the engine's errors. A report that
began with a battle is replayed in `BattleState` alone, choice by choice, and ends with the same HP,
creatures on the field and question: battles have no chance in them, and `tests/test_replay.gd`
proves it twice, by a search for chance in `src/battle` and `src/game` and by playing a battle twice.
Any other report is replayed in the whole game, press by press at its ticks. Creatures and small
life in the world draw their chance from seeds that come from their spawn and place (`CreatureBehavior`,
`SmallLife`, `TarryBehavior`), the same in every game, so a replay from a load sees the same world.
Such a replay comes close but need not match to the pixel: a walk can end a step apart, and the
comparison says so.
