# A sound pack and the voice of the story

**No recording exists yet, and nobody has listened.** Everything here was checked with
packs of plain tones, which the tests and `tests/tools/tone_pack.py` make themselves.

| File | What it shows |
| --- | --- |
| `start-menu.png`, `pause-menu.png` | the four volumes, with a pack that speaks |
| `start-menu-without-pack.png` | the same page without one: three volumes, as before |
| `sluice.png` | a line while it is spoken; the words are on the screen as ever |
| `linux-called.png` | the Linux build with a pack: Mossling has just called with the pack's tone |

![The four volumes in the start menu](start-menu.png)
![The four volumes in the pause menu](pause-menu.png)
![The start menu without a pack](start-menu-without-pack.png)
![A line of the sluice while it is spoken](sluice.png)
![Mossling calls in the Linux build](linux-called.png)

The pictures of the menus come from `tests/tools/capture_narration.gd`, the last one from
`tests/tools/smoke_build.py --tones`.
