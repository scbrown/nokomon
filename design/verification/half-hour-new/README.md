# The first half hour, by somebody who knows nothing

Three runs of the web game, played from the pictures of the screen alone: with the keys
(about 27 minutes), with a gamepad (about 15) and by touch at the size of a phone held
sideways, 844x390 (about 18). In run 1 the game was closed in the middle and opened again;
in run 2 the player walked off the other way and lost a battle on purpose; in run 3 the
player refused a creature first. [diary.md](diary.md) has the minutes.

Only after the three runs did I look into the code for the causes. Nothing was changed: each
repair below is meant as a job of its own.

**In short:** the start is kind. Saving, going back to the start, losing a battle and refusing a
creature all went well, and the goal follows a player who walks off. What cost the most time was
one goal that could not be found, the same key both ending a talk and starting it again, and the
pool, where the reeds answer in place of the stump.

## Where I was lost, by harm

| | What happened | Picture | Cause | Smallest repair |
| --- | --- | --- | --- | --- |
| 1 | Run 1, minutes 18–27: "Tire the sooty one in south Fernwood" was never found. I looked south of the pool and south of town, then east into the dark. The creature meant is round and orange; one sat beside me in the rain and I did not take it for sooty. The run ended without progress. | [goal-sooty-one](goal-sooty-one.png), [orange-one-in-the-rain](orange-one-in-the-rain.png) | `src/game/story_guide.gd:104` calls it sooty, but its picture is orange and cream (`assets/gen/cindervole_idle_0.png`). `src/data/spawns/cindervole.tres:13` puts its home at x 1210–1410, y 670–890: south-west of the pool, beside the stones, which looks like the edge of town and not like a south of Fernwood. In the rain it sits at its shelter, `cindervole.tres:15`. | Name it by what is seen and by a landmark: "the round orange one by the stones south-west of the pool". |
| 2 | All runs, about four minutes together: after the last line of a talk, the next F, A or tap starts the same talk again from the start. Corin three times, the reeds three times, the stones, the webbed prints, the ice keeper. | [same-talk-again](same-talk-again.png) | Every line, the last too, shows the same "F CONTINUE" (`src/ui/dialogue/dialogue_box.gd:89`). Once the box is closed the next press goes to `world.try_interact()` (`src/main/main.gd:156`), and whoever just spoke is still nearest. | Show "F CLOSE" (and "TAP CLOSE") on the last line, so the player knows the next press starts the talk anew. |
| 3 | Run 1, minutes 8–11: the stump could not be reached from the west or south bank. Every try gave the reeds' line "whatever sat here dived when you came so quickly". Only the east bank worked. | [reeds-before-stump](reeds-before-stump.png) | `src/world/features/pool.gd:155` answers with the reeds whenever a reed is within `REED_REACH` 111 (`pool.gd:45`), and the next snag must be within the shorter `SNAG_REACH` 93 (`pool.gd:44`). The reed at (174, 150) stands right beside the stump. | Let the snag that is next in turn answer within `REED_REACH` too, before the reeds. |
| 4 | Runs 1 and 3: the goal at the top shows for a few seconds and then is gone, often pushed out at once by "Satchel closed." or "There is nothing close enough to interact with." After Continue it is not shown at all. Only the pause menu has it, which a new player does not open to find the goal. | [goal-overwritten](goal-overwritten.png) | `src/ui/notice/notice_line.gd:63` shows the hint only when it changes, for `SECONDS` 6 (`notice_line.gd:8`), and never again while it stays the same. `src/main/main.gd:161` and `main.gd:212` write over it. | Bring the same hint back once after a minute in which no new line was shown, and after Continue. |
| 5 | Run 1: at the bottom of the world the camera stops and the player walks under the line of keys, out of sight (minutes 18–21). Behind the great trunk at the edge of the dark wood the player is not seen at all, only the light around the familiar (minutes 22–27). | [under-the-key-line](under-the-key-line.png), [behind-the-trunk](behind-the-trunk.png) | `src/world/world_camera.gd:98` moves the view out from under what covers it only for a `TextureRect` (the touch buttons), so the key line, a label, is not avoided; at the bottom edge the camera is clamped (`world_camera.gd:87`). The trunk is a separate case: see-through (`src/world/scenery/see_through.gd:19`) did not make it clear. | Let the key line give way at the bottom edge too, as the touch buttons do: count it among the covers in `world_camera.gd:98`. Look at the trunk on its own. |
| 6 | Run 1, minutes 13–15: "Stand still with Ash in the ferns north of the pool". I stood still on the path beside the ferns for twenty seconds and nothing happened, and a wild battle began. One step down into the plants, "Keep still" came at once. | [beside-the-ferns](beside-the-ferns.png) | `src/world/features/familiar.gd:54`: the place is a strip of 276 by 117 just above the pool, and `familiar.gd:532` gives no sign before the player is inside it. | Make the strip larger, or say "Keep still" as soon as the player is within a step of it. |
| 7 | Runs 1 and 3: the key that just ended the talk writes into the name. The suggested "Wick" became "f" and then "ff" (keys). On the phone the tap that ended the talk hit SPACE on the letters that appeared under the finger, and the name "Mossling" became a blank. | [f-in-the-name](f-in-the-name.png), [tap-blanks-the-name](tap-blanks-the-name.png) | `src/ui/naming/naming_box.gd:155` writes every letter key, F too, and the first one clears the suggestion (`naming_box.gd:73`). The pause after opening, `HeldKeys.SETTLE_SECONDS` 0.4, holds back only confirming keys (`naming_box.gd:117`, `src/ui/dialogue/dialogue_box.gd:242`), not F as a letter, and not a tap on a letter button. | Hold back the interact key and taps for the same short pause after a name box opens. |
| 8 | Run 3, minutes 5–8: with the mossling right beside me, the hand button made Corin speak, three times. | [corin-answers-first](corin-answers-first.png) | `src/world/exploration_world.gd:149` asks every feature (Corin is one) before any wild creature, whichever is nearer. | Ask the nearer of the two first. |
| 9 | All runs: "A NEW FRIEND" gives EXP to Ampust, whom nobody has introduced. Only the party screen says that it has been there from the beginning. | [who-is-ampust](who-is-ampust.png) | `src/main/main.gd:88` puts Ampust into the party, and the opening lines (`src/world/features/familiar.gd:67`) never mention it. | One line in the opening: Ampust has walked with you from the start. |
| 10 | Runs 1 and 2: the questions page ("Where do I go next?") lies in the satchel, inside the field journal, behind A. In run 1 I never found it. Its answer to "Where do I go next?" only says that the line at the top tells it. | [ask-where-next](ask-where-next.png) | The answer comes from the book, `docs/book/src/playing/begin.md:24`; the page is reached only through `src/ui/journal/journal_screen.gd:193`. | Answer "Where do I go next?" with the present goal itself. |
| 11 | Run 3: on the phone the line at the top and the talk are about 9 pixels high, small for a child; the four round buttons at the right lie over the east of the picture, where the pool is. | [phone-text](phone-text.png) | `project.godot:27-28` scales the 1280x720 picture down to 390 pixels high, and with it the default font of 20 (`src/ui/theme/game_theme.tres:580`). | A larger font when the window is small. |
| 12 | Small things: pressing on with F through a battle took "Keep the moves it has" before the new move could be read. The game has three different screens to give a name (the familiar's, a creature's, the newt's list). The doctor's "So you did beat Lantern" was read past while pressing on. | | | |

## What went well

- Continue after closing the game in the middle: the place and the party were there.
- New game over a saved one warns and keeps a backup.
- Losing to Corin: the clinic, healed, nothing lost, a kind word.
- Walking off to the west: the goal changed to the farm friend by itself.
- Each device names its own keys: F, A or TAP.

## Not tried

The gamepad was a standard one simulated in the page, not a real pad. Touch was simulated in
Chromium, not on a phone. Runs 2 and 3 were shorter than thirty minutes. Sound and voice were
not heard. Nobody played by night, and the Hollow was not reached.
