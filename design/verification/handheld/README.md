# A handheld at 1280 x 800

The whole first story, played with a gamepad alone in a window of 1280 x 800, from the
start menu to the closing scene, then saved, left and continued. The words on the
pictures name the buttons of the gamepad that played.

| Pictures | What to look for |
| --- | --- |
| `story/` | One picture for every step: menus, talks, naming, satchel, party, clinic, battle, pool, Hollow, decision, closing, pause and *Continue*. The world, the battle and every screen reach all four edges. |
| [the journal](story/journal.png) | The book is higher than at 1280 x 720, so nothing stays empty below it |
| `gamepads/` | The world, the satchel and the naming box with the names printed on four kinds of gamepad: A, B, X, Y as on most; PlayStation; Nintendo; the controls built into a handheld |
| [after the battle](after-the-battle.png) | Two new moves at once go on in a second row. Before, the line was cut off. |
| [without the focus](without-the-focus.png) | Another window took the focus: the game stands still in the pause menu |
| [first start](first-start.png), [as a window](left-full-screen.png) | The game started by itself on a screen of 1280 x 800, under a small window manager: it fills the screen. Once the player has left the full screen, it is a window again after a restart, too. |

Letters, in screen pixels at this size, measured by `tests/test_handheld.gd`. A low
letter is one like `a` or `x`.

| Where | Lowest letter | Lowest capital |
| --- | --- | --- |
| Tags and buttons of the satchel and the party screen | 10 | 14 |
| World, notices, talks, naming, battle, journal, pause, sound | 12 | 18 |
| Start menu | 16 | 22 |

Made with

    godot --path . --fixed-fps 60 --script res://tests/test_gamepad_story.gd -- fast <folder>
    godot --path . --script res://tests/tools/capture_handheld.gd -- <folder>

on a virtual screen with software rendering. Not shown by any of this: a real handheld,
with its own controls, its system menu and its small screen at arm's length.
