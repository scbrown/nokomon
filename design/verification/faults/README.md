# Faults looked for with fresh eyes

A review of saves, dead ends and the order of events. Each fault was shown on the source as
it was before: by a test that failed there, or for the two browser faults by playing the old
web build. In that one the tab that was behind put the player back from x 577 to x 430, and
the start menu said nothing about forbidden storage.

## Corrected

| Fault | Now | Test |
| --- | --- | --- |
| Closing the game on the summary after the rival or the guardian kept the EXP but not the victory, so the battle could be won again and again. | The victory is in the same save as the EXP. | `test_closing_the_game.gd` |
| A damaged or cut save lost the whole game; it was only put aside. | The game goes on as it was when it was last opened, and says so. The damaged file is kept. [Picture](damaged-save.png) | `test_save_store.gd`, `test_save_continue.gd` |
| Two browser tabs: the older one wrote over what the newer one had saved. | Only the tab that loaded or saved last may save. The other says that the page must be loaded again. [Picture](two-tabs-behind.png) | `test_save_store.gd`, `tests/tools/browser_saves.py` |
| A browser that forbids storage: the game was gone with the page, without a word. | The start menu and the game say so. [Picture](storage-forbidden.png) | the same two |
| A save that failed while the satchel was open: "Sorted tools alphabetically." hid the message. [Before](two-tabs-before.png) | The failure is what stays on the screen. | `test_save_continue.gd` |
| An unknown value for the water decision in a save: script errors in the town, at the pool and in the talks. | It counts as undecided. | `test_dead_ends.gd` |
| Winning against the wild Mirewarden: script error. Leaving the game just before the closing scene: engine error. | Both were corrected on main meanwhile, and that is taken as it is. The tests stay. | `test_dead_ends.gd` |

## Looked at, no fault

- Closing in a battle, between winning a friend and naming it, in the closing scene, while
  the file is written. (`test_closing_the_game.gd`, `test_save_store.gd`)
  A friend whose naming was cut short has the name of its species; NAME in the party screen
  gives it another.
- Older saves: one of version 1, and one that the first build with version 2 wrote, with
  every species of that time. No ID that a save could hold has been removed since saves
  exist. One wrong letter at 2000 random places never raises an error. (`test_save_store.gd`)
- Two keys in the same frame in the pause and start menus, no treats left, nobody who can
  battle. (`test_dead_ends.gd`)
- The exported web and Linux builds hold all their resources. (`tests/tools/smoke_build.py`)

## Random inputs

`tests/tools/random_walker.gd` presses keys, gamepad buttons and the mouse at random, from
15 places in the story. It closes the game at a random moment, compares the save, begins
again and must be able to walk. It fails on an engine error, on a player who is held, on a
save that does not load the same again, on a friend who is in two places.

**20,132 inputs in 248 games without a fault**: seeds 1 to 4 with 5,000 inputs each, before the
new lettering and the touch controls came in; seed 1 of the suite was played again with them. Together they
saw 105 battles (43 won, 28 lost, 8 friends made), 467 talks and 6 closing scenes. The suite plays
seed 1 with 1,300 inputs in 8 to 10 seconds.

It can find faults: with the line in `main.gd` removed that lets the player walk after a
talk, it reports "the player is held and nothing takes a key" within 160 inputs. It also
found the closing scene's error by itself. It runs without a window and does not judge
looks, and it plays the project and not an exported build.

## Left for a decision

1. **Browser storage that is full.** The browser refuses only after the game has written
   its file, and the engine tells nobody but the console: `Failed to save IDB file system`.
   The player believes that the game is saved. To see it: `tests/tools/browser_saves.py`,
   last part. A cure needs a page script that asks the browser for its free space.
2. **Two tabs within the same second.** The mark that a tab has saved is there at once, the
   file a moment later. A page that is loaded in between starts from the older file.
3. **Two tests depend on the speed of the machine.** On a very busy one `test_familiar.gd`
   failed once ("around them") and passed alone, and `test_clinic_inside.gd` failed once
   ("nobody walks away in the fade"): it counts physics frames while the fade runs by the
   clock, so the player may be inside already. It passed alone, too.
