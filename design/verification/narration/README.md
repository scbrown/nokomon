# A sound pack and the voice of the story

**No recording exists yet, and nobody has listened.** Everything here was checked with
packs of plain tones, which the tests and `tests/tools/tone_pack.py` make themselves.

| File | What it shows |
| --- | --- |
| `start-menu.png`, `pause-menu.png` | the four volumes, with a pack that speaks |
| `start-menu-without-pack.png` | the same page without one: three volumes, as before |
| `sluice.png` | a line while it is spoken; the words are on the screen as ever |
| `web-called.png`, `linux-called.png` | both builds with a pack: Mossling has just called with the pack's tone |

![The four volumes in the start menu](start-menu.png)
![The four volumes in the pause menu](pause-menu.png)
![The start menu without a pack](start-menu-without-pack.png)
![A line of the sluice while it is spoken](sluice.png)
![Mossling calls in the web build](web-called.png)
![Mossling calls in the Linux build](linux-called.png)

The pictures of the menus come from `tests/tools/capture_narration.gd`, the last two from
`tests/tools/smoke_build.py --tones`.

## In the finished builds

`tests/tools/smoke_build.py --tones` plays a new game with key presses and measures what
leaves it: the browser's sound output, and the main bus of the Linux build. The calls of
the pack were `.wav`, the opening `.ogg` and the guide's hints `.mp3`.

| Build | Voice heard | Call heard |
| --- | --- | --- |
| Web, pack in the game file | 0.9 s | 0.4 s |
| Linux, pack in the game file | 3.2 s | 1.3 s |
| Linux, `sound_pack.pck` beside the game | 4.0 s | 0.9 s |
| Linux, folder `sound_pack/` beside the game | 2.2 s | 0.4 s |
| Web, no pack | none | none |

A busy browser measures only now and then, so its seconds are too few. Without a pack the
usual smoke run passes on both, with the game's own sounds and three volumes.

## Not checked

The Windows build, how a real voice sounds over the places and the music, and whether the
hints are pleasant to hear while walking.
