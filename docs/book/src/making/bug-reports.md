# Bug reports and their replay

A player says "something is wrong" from inside the game ([for players](../playing/reporting.md)),
and whoever makes the game replays it with one command. The game makes the report in
`src/report/`; `tools/replay/` replays it. The form below is a contract: the game, the replay
and whatever receives reports keep to it, and `tests/test_bug_report.gd` holds the game to it.

## The report

One JSON object, UTF-8, at most 2 MB with the picture. A reader ignores fields that it does not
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
last two minutes; a stick that moves many times is one press. A step costs under a microsecond and
the ring does not grow (`tests/test_bug_report.gd` measures both).

## In the game

`BugReporter` is an autoload: a layer above all others and the last node under the root, so it hears
every press before anything else, whatever has the focus. F8, Back on a gamepad, *Something Is
Wrong* in the pause menu, and for touch a small **!** and two fingers held still for 90 ticks open it.
The **!** shows only beside the pause button of touch, so only while the player may walk, and there it
covers nothing (left of it when wide, below it upright; at least 44 points for a finger). Every other
screen fills the window, so there the two fingers do it. At the press it
takes the state and the picture, before its own window is drawn; then the tree stands still
(`InputGuard` leaves it so), and when the window closes everything goes on, the focus too.
`Main` tells it the start points, the battle choices (from `BattleScreen`'s own signal) and what the
game looks like now; the battle screen itself is not changed.

The commit comes from `res://commit.txt` in a build that has one, else from git in a checkout,
else it is empty. No build writes `commit.txt` yet.

## Where it goes

Only when the page that serves the game has
`<meta name="nokomon-reports" content="/some/path">` and the path is of the page's own origin
(`ReportSending.resolve` refuses every other address, `//host` and `https://other` alike) is a
report sent there, with POST as `application/json`. A 2xx thanks the player. On failure up to five
reports wait in the browser and go at the next start; the player can still save the file. Without
that line nothing is sent and no request leaves.

## Replay

```sh
tools/replay/nokomon-replay report.json            # results in report-replay/
tools/replay/nokomon-replay report.json out --window
```

See `tools/replay/README.md`. The replay checks the report as data from outside (`ReportFormat.check`:
type, size and known IDs; nothing in it is loaded as code, a path or a resource), says whether its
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
