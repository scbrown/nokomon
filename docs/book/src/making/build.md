# Open, test and build

Everything that is needed to run Nokomon from its source, to check a change and to make the builds.

## Open the project

The game is made with Godot 4 and typed GDScript and uses the Compatibility renderer. Import `project.godot` in Godot 4.7.1, then run the project. The game is laid out for
1280 x 720 and draws whole pixels at every usual window size;
[the design](art.md) has the table.

## Run the tests

Run every `tests/test_*.gd` script headlessly, the same way CI does:

```sh
scripts/run_godot_tests.sh path/to/godot
```

The script imports the project first, so it works on a fresh checkout. Last it runs
`tests/test_*.py`, which need only Python. CI runs
it on every pull request with the official Godot 4.7.1 Linux build.

CI runs the tests in eight parts at the same time: `scripts/run_godot_tests.sh --part 2/8 godot`
runs the second. `scripts/test_parts.py` divides the files by the seconds each took on average, which
`tests/durations.txt` keeps; a new test finds a part by itself. The log gives the seconds of
every file and the ten slowest at the end; `scripts/test_parts.py record` reads them from
saved logs into `tests/durations.txt`.

A test that lets the game run begins with `SteadyClock.start_again(self)`, from
`tests/fixtures/steady_clock.gd`. The game then takes exactly one step of a sixtieth of
a second for each frame, so a busy computer changes nothing, and nothing waits for the
clock on the wall. The test also gets a user folder of its own, empty and gone afterwards, so tests
run side by side and never touch the files of the player. `tests/test_steady_clock.gd` finds a test that forgets it.

`tests/test_scripts_load.gd` loads every script under `src/`, `tests/` and `tools/` once, also those
that no other test runs. It finds a script that does not load, or that has a function twice.

## Build the game

```sh
scripts/build_game.sh web linux windows   # or only one of them
tests/tools/smoke_build.py                # start and play the web and Linux builds
tests/tools/play_web.py                   # play the web build by touch in Chrome, with keys in Firefox
tests/tools/live_build.py                 # change both builds while they run, as docs/book/src/making/live.md describes
tests/tools/live_no_code.py               # from the address into the game on a phone, with nothing typed
```

The builds go to `build/web/`, `build/linux/` and `build/windows/`, which stay out
of git. The script downloads Godot 4.7.1 and its export templates once (1.3 GB,
330 MB kept in `build/tools/`), checks them against pinned checksums and ignores
any installed Godot. The same source gives the same game files each time, except
for the scene node IDs and the order of two index files, which Godot does not fix.

The smoke run loads every resource, and lists every resource folder, from inside
the exported games. Then it plays them with key presses: choose New Game, name the familiar, walk, open the satchel,
save, restart, and compare the state. It uses headless Chrome, and a virtual
display for Linux.

The Windows build holds the same game files. A [check](../../../../.github/workflows/windows-build.yml)
builds it on GitHub's Windows Server and lets the smoke run play it there, with real key
presses in a real window: it starts, saves, closes, starts again and reads the save. That
machine has no graphics card, so Microsoft's software renderer draws the game, through
Direct3D. Started by hand, the check can also let a program play the
[whole story](../../../../tests/play/README.md#on-windows) there, from a new game to the end
([how that went](../../../../design/verification/play-through/windows.md)). **No person has played the Windows build yet, and nobody has tried it on an
ordinary PC, with a real graphics card or its OpenGL driver, with sound, with a gamepad, or
against SmartScreen and virus scanners.** The check starts when the build script, the export
presets, the project settings, the smoke run or the check itself change, and by hand.

On Windows, the same commands work in Git Bash with Python:
`scripts/build_game.sh windows`, then `python tests/tools/smoke_build.py windows`.

The web build is 42.2 MB, of which the engine is 39.5 MB and the game 2.4 MB; a
host that compresses sends 12.0 MB. Sound is 1.0 MB of the game, 0.9 MB compressed. An earlier build, half a megabyte
smaller, showed its first frame after about 3.3 s from the same machine and 7.7 s at
20 Mbit/s, on a busy machine with software rendering.
Pictures from the smoke run are in `design/verification/builds/`.

`tests/tools/browser_saves.py` plays the web build in two tabs with one save, and in a
browser that forbids storage or has no room.

### The public page

<https://scbrown.github.io/nokomon/> is a front page with the game behind it. It does not
follow `main` by itself: somebody who may write to the repository renews it by hand.

```sh
scripts/build_game.sh web
scripts/shown.py             # film the game for the README and the book, and build the book
scripts/public_page.py       # make the page in build/page/, with the licences of what others made
tests/tools/play_page.py     # play it as a phone: upright, sideways, on a slow line, and with trouble
tests/tools/play_page.py upright --url https://scbrown.github.io/nokomon/   # the page that is up
```

The book lies beside the game, at <https://scbrown.github.io/nokomon/book/>.

That is Chrome. `tests/tools/play_engines.py` plays the page in the engines of Safari and
Firefox; it needs Playwright, and says how to get it.
[What it asks, and what only a real iPhone can answer](../../../../design/verification/public-page/engines.md).

Then the contents of `build/page/` replace the branch `gh-pages`, as one commit without the
older ones, so that nothing of an old page stays in it. Saved games stay, and whoever has the
old page open is told that there is a newer one.

`scripts/public_page.py` refuses a game with any sound that `scripts/make_sounds.py` has not
made: what is recorded belongs to somebody. Only whoever may publish a sound pack names its
folder, with `--sound-pack`. A pack is never in the repository, so no workflow can make that
page. Nothing on the page comes from another host, and every file but `index.html` has the
version in its name, so a browser never mixes an old one with a new one. The front page is
`scripts/public_page.html`, and `tests/tools/capture_front.gd` takes its picture.
[How it looks](../../../../design/verification/public-page/README.md).

### Pictures of the game that stay current

The README, the roadmap and the book show the game as it is today, because nobody takes these pictures by hand.
`scripts/shown.py` plays the game, films it and lays the pictures into `build/shown/`; they
are not in the repository. The public page takes them along, and all three show them
from there. `scripts/public_page.py` makes no page with pictures of another version.

```sh
scripts/shown.py --list                   # which there are
scripts/shown.py --only battle --no-book  # one of them
scripts/shown.py --jobs 3                 # all of them, three at a time; it says how long each took
```

It needs ffmpeg, mdBook, Pillow, and a display or `xvfb-run`; `--godot` or `GODOT` names the Godot. To have a new moving picture, add a moment to
`tests/tools/record_moments.gd` and its name to `MOMENTS`; for a still one, add the tool and its file to
`STILLS`. The tool calls `DrawSeldom.start()` and saves with `DrawSeldom.save()`, from `tests/tools/draw_seldom.gd`: then
nothing is drawn but the pictures, `--only=name,name` makes some of them, and it ends after the last.
`tests/tools/roadmap_pictures.py` puts the two sheets of the roadmap together from the others. Then show `https://scbrown.github.io/nokomon/shown/NAME`. `tests/test_shown.py` holds that every name exists.
Sprites need none of this: `scripts/build_book.py` writes them from the game's own files, and a test fails while one is old.

What lies in `design/verification/` is something else: proof of how a thing looked when it was made. It stays as it was, and
a page that says "this is how the game looks" does not show it; the same test holds that.

### Draw only what has changed

An exported game draws a new picture only when something in it has changed
(`application/run/low_processor_mode.template` in `project.godot`). Setting a value on
a node or a shader counts as a change even if the value is the same, so code that runs
in every step first looks whether anything is new: `WorldArt.play()` starts an animation
that way, and `WorldCamera` rests once the view has arrived.
`tests/test_drawing.gd` finds what is drawn anew for nothing while the player stands still.

```sh
tests/tools/measure_web.py    # processor time of the web build for each minute of play
```

`tests/tools/capture_drawing.gd` notes a checksum of every picture of the same minute of
play, to show that a change costs no pixel. The figures and pictures are in
[design/verification/drawing](../../../../design/verification/drawing/figures.md).

### The scripts of one frame

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/tools/measure_frame.gd
```

prints how long each part of the world takes in one frame, in town, in Fernwood and at the
farms at three hours. `tests/tools/compare_walks.gd` walks through all of them and writes down
every frame, to show that a change changes nothing that the player sees. The figures are in
[design/verification/frame-time](../../../../design/verification/frame-time/README.md).
`tests/test_same_moment.gd` holds that nothing answers a frame later.
