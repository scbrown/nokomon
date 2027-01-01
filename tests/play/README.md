# The story, played by itself

```sh
tests/play/play_story.py                     # build the game, then play the web and the Linux build
tests/play/play_story.py linux --no-build    # only one, with the build that is there
tests/play/play_story.py --break heal --until pool_before
tests/play/play_story.py --way hints         # go only where the game's hint says
tests/play/play_story.py --way badly         # the same, but strike with anything and never heal
tests/play/play_story.py --way farms         # from a new game to the farms and back
tests/play/play_story.py --way tracks        # from a new game to the end of a track
tests/play/play_story.py --way water         # from a new game over the ice pond and back
tests/play/play_story.py --way spirits       # from a new game to the old graves, over the fen and back
tests/play/play_story.py --way paths         # only the three answers to the old path at the farms
tests/play/play_story.py --way full          # only Corin's full match after the three decisions
tests/play/play_story.py linux --gamepad --size 1280x800   # with a gamepad, in the window of a handheld
tests/play/play_story.py web --touch --size 390x800        # with fingers alone, on an upright phone
python tests/play/play_story.py windows --no-build         # on Windows, after scripts/build_game.sh windows
```

It plays the route of `docs/book/src/making/story.md` from the start menu to the water
decision, and then to the farms. On the way it does what somebody would who looks around:
it brings the milliner something, sees the ground after many battles, learns to swim at the
ice pond, watches the people go home, lets Hodmadross drink, and goes over the railway bank on
the line that the familiar has learned to carry. In the middle it closes the window or the tab
without saving and opens the game again; at the end it saves in the pause menu and starts
again. Both times it compares everything. Then it plays on once more from the decision with
the other answer.

At the farms it plays each of the answers to the old path, looks for the herd in Fernwood on
the evening after and at the pool and the field on the next morning, saves after each, starts
again and compares there too.

After the last answer to the old path it decides the caps in the Hollow in the save (the play does not go
to them yet), hears Corin ask for a full match, says not today, is not asked again that day, and plays
it on the next morning, with a picture of the first and the last change of places.

The report,
`build/play/report.md`, has for every step the result, the time, the battles, the levels,
the game's own hint and pictures, and says for every line of "First playable prototype"
in `VISION.md` whether it was seen. It exits with 1 if a step failed or the engine
reported an error or a warning.

- **done** needs the game's own state to say so, and a picture.
- **skipped** is a step that the game does not have yet, or that builds on one that
  is not done. It never counts as passed.
- **failed** is everything else, also a step that takes too long or hangs.

Whoever answers must have the small mark overhead. If somebody answers without it, that
is reported too, and so is text that is cut off, and words in the world that lie under a
button, the line of keys or the notice line.

`--way hints` and `--way badly` leave out what the hints do not lead to, such as
dressing a friend, and have steps of their own. They show whether somebody who
only follows the hints arrives ready, and whether somebody who plays badly still gets
to the end. Every defeat against Corin or Antlermoth is reported with the levels.

`--break STEP` lets no key arrive during that step. It must then be reported as
failed, which shows that the report can say so.

## How it works

| File | What it does |
| --- | --- |
| `play_story.py` | starts the builds, collects what the player says, writes the report |
| `player.gd` | goes through the steps, takes the pictures, looks for text that is cut off or covered |
| `story.gd` | the steps: what to do in each, and how to see that it worked |
| `living_world.gd` | those of them for what lives beside the story: the milliner, the habitats, the people, the birds, the snail, the herd, the sounds |
| `hands.gd` | the keys: walking, talking, menus. Reads what is on the screen |
| `pad_hands.gd` | the same with the buttons and the stick of a gamepad |
| `touch_hands.gd` | the same with taps on the screen and the ring to walk with |
| `way_finder.gd` | the way round everything solid, and round creatures |
| `battle_mind.gd` | sensible choices in battle, or careless ones |

The player reads the state of the game to decide, and acts only through
`InputEventKey`, or with `--gamepad` only through `InputEventJoypadButton` and
`InputEventJoypadMotion`. With `--touch` it makes touch events on the canvas of the web
page, and `InputEventScreenTouch` and `InputEventScreenDrag` elsewhere. That the keys of a real keyboard reach the game is checked by
`tests/tools/smoke_build.py`, which sends them through the window system and the
browser.

**Nothing of it is in the game.** `tests/` is left out of the exports. An
`override.cfg` adds the player from outside as an autoload: beside a copy of the
Linux or the Windows build, or handed to the engine by a page of its own for the web build. The
files in `build/` are compared before and after.

**Fast, but the same steps.** With `--fixed-fps 60` every frame is one step of
1/60 s, however short it really took. The world is drawn only for the pictures.
Times in the report are times of play, with time to read every text.

**It hears, too**, as far as the game can say: which sounds have begun, and that the place
where the player stands has one that plays.

**What it cannot see:** whether something is fun, looks right or sounds right. Look
at the pictures. It plays one route, with keys, a gamepad or touch: no mouse. A finger that slips, or two thumbs that are in the way, it does not have.

A small part of the route also runs with the other tests, in
`tests/test_story_player.gd`, and with fingers in `tests/test_finger_story.gd`. The whole story with a gamepad alone, at 1280 x 800,
is `tests/test_gamepad_story.gd`; it leaves out
what only trains or looks around, unless it takes pictures.

## By eye

What the player above cannot see, somebody has to look at. `by_eye.py` plays a new game
from a short list of keys and takes pictures, for whoever chooses the next key from the
last picture:

```sh
tests/play/by_eye.py keys.txt pictures/      # needs xvfb-run, and the project imported
```

Its `log.txt` says at which second of play what was pressed and which words came up. The
lists of [the first ten minutes](../../design/verification/first-ten-minutes/README.md)
are examples. The same list gives the same game, so it can be played again after a change.

## On GitHub

After every push to `main` that changes the game, `.github/workflows/story-play.yml`
plays the whole story in the web and the Linux build, each on a machine of its own.
[The book](../../docs/book/src/making/proof.md#the-whole-story-played-on-github) says where
to find the report, the pictures and the summary. `summary.py` writes that summary from
`report.json`.

## On Windows

The game needs the desktop for its window, so it is played by itself, and nobody may touch
the keyboard or the mouse until it has ended. A click on another window opens the pause
menu, as it does for a player. The window is closed by asking it to, as its X does.

GitHub has a Windows machine for it. Nobody else needs one:

```sh
gh workflow run windows-build.yml --ref BRANCH -f play='the whole story'
```

It takes six to ten minutes, for 70 minutes of play. A pull request or a push never starts
this. The report, the pictures and the log are kept for three days as `windows-story`, the
game itself is not. That machine has no graphics card and no sound: it says nothing about a
real card or its driver, about sound, or about what Windows says to a program that it does
not know.

## Adding a step

Add a line to `steps()` in `story.gd` and a function that plays it and returns what
went wrong, or nothing. A step that only looks around goes into `LEFT_OUT` of
`tests/test_gamepad_story.gd` as well, which has less time. If it shows a line of the vision, add it to `PROTOTYPE` in
`play_story.py`.

## A bug report from the web game

Run `scripts/build_game.sh web` once, then `python3 tests/tools/play_report.py`
from the same checkout on Linux. It uses Chrome and the build's Godot editor.
Set `CHROME` or `GODOT` to choose another executable.

The check serves only on loopback. It starts a new game, walks, writes a report
with F8 and checks the download, requests and outbox through a reload and a
browser restart. Chrome also logs reads of in-memory blobs. The control adds
the reporting meta tag and must trip the same traffic check with one POST.
The downloaded file goes unchanged to `tools/replay/nokomon-replay`. A difference
in `compare.txt` fails the check even when the importer succeeds.

The new-game replay currently advances the clock during the opening dialogue.
Exit 3 means the first difference was `save.world.clock_seconds`. The comparison
stops there, so the rest of the state may also differ. Run this check separately
from Story play. Two local runs took 88 and 123 seconds after export.
