# The whole story, played in the Windows build

**Can the Windows build be played from a new game to the end?** **Yes, by a program on
GitHub's Windows Server.** No person has played it there or anywhere else.

The build was made from commit `99f6a6051b276eb85ad828cee644f0636a3a3a94` in
[this run](https://github.com/scbrown/nokomon/actions/runs/51633925449), started by hand, and
played by `tests/play/play_story.py`, which acts only through key events. How it works:
[`tests/play/README.md`](../../../tests/play/README.md#on-windows).

| | Windows | Linux, for comparison |
| --- | --- | --- |
| Steps done | 74 of 74 | 74 of 74 |
| Battles, lost | 20, 0 | 20, 0 |
| Time in the game | 70 minutes | 70 minutes |
| Real time for it | 283 s, and 510 s in a run before | 937 s on a busy computer |
| Engine errors and warnings of the game's making | none | none |

[windows-report.md](windows-report.md) has every step with time, battles, levels and hint.

| Antlermoth in the Hollow | The town with the water | After closing and opening it again |
| --- | --- | --- |
| ![The battle with Antlermoth](windows/antlermoth-begins.png) | ![The wheel turns and the garden is green](windows/town_after.png) | ![The orchard at the farms, with "Welcome back"](windows/kept-world.png) |

The window was closed ten times, as its X does it: once in the middle of a walk, without
saving, and at the end of every part. Each of the five times that the next part had to go on
from there, all of it was still there.

## The same play as on Linux

Every step has the same result, length, battles and levels in both builds. One second
differs: how long the game went on while it was closed in the middle.

The pictures of the two Windows runs are the same to the last pixel. Of the 173 pictures, 126
are the same as on Linux or differ by one step of 256 in a color. In 47 more is different. The
four of them that were looked at side by side have two causes, and neither is a fault:

- **Falling rain is missing on Windows, and "Shaking and Flashes" is off.** The game asks the
  system whether it should move less. On GitHub's machine the answer is yes, so it leaves the
  falling drops away by itself, as it should. The rings on the ground are there.
- **The start menu says "Leave Full Screen" on Linux**, because the display of that play is
  just as large as the window.

## What this does not show

- **A real graphics card or its driver.** That machine has none. Windows drew in software,
  through Direct3D.
- **Sound.** The game ran without any.
- **A gamepad.** Only keys were used, and they were made inside the game. That the keys of a
  keyboard arrive is checked by the short run of the same workflow.
- **What Windows says about a program that it does not know**, and virus scanners.
- **Falling rain, shaking and flashes on Windows**, for the reason above.
- **An ordinary PC**, with Windows 10 or 11, another size of the screen or enlarged text.

The player noticed one thing: "nothing showed that something here would answer". It says the
same on Linux. Its picture shows a Gloamoth that has just begun a battle: most likely the
player took that for an answer to the key it had pressed.
