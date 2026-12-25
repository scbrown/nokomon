# Where to go next, for somebody new

Five places from [the first half hour by somebody new](../half-hour-new/README.md) where the
player did not know what to do next, or could not find it: rows 1, 4, 6, 9 and 10 there. Each
cause was proved first by a test that failed, then repaired.

The pictures are of the running game, before (main at 9f0d5085) and after, each with the keys,
a gamepad and by touch on a phone held sideways (844x390). They were taken by
`tests/tools/capture_where_next.gd`, the same tool on both sides:

    godot --path . --script res://tests/tools/capture_where_next.gd -- <folder>

| Row | Before | After | Keys | Gamepad | Touch | Held by |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | "Tire the sooty one in south Fernwood", for a creature that is round and orange and lives beside the pool | "Tire the orange one west of the pool, then offer it a treat." The green one is by the signpost, the wide one in the clearing, the counting one at the graves | [before](before-goal-keys.png), [after](after-goal-keys.png) | [before](before-goal-gamepad.png), [after](after-goal-gamepad.png) | [before](before-goal-touch.png), [after](after-goal-touch.png) | `test_story_guide.gd`: each line that sends somebody to a creature names a landmark within 250 of its spawn, and a color word only if the picture has that color |
| 4 | Pushed out by "Satchel closed." or "There is nothing close enough to interact with.", the goal did not come back; read once, it never came again | It comes back after the line that pushed it out, and once after a minute of walking in which no line was shown. A talk, the satchel or a battle stops that minute | [before](before-after-satchel-keys.png), [after](after-after-satchel-keys.png) | [before](before-after-satchel-gamepad.png), [after](after-after-satchel-gamepad.png) | [before](before-after-satchel-touch.png), [after](after-after-satchel-touch.png) | `test_goal_comes_back.gd`, `test_closing.gd`, `test_told_beside.gd` |
| 6 | Standing among the drawn ferns, 27 above the place that counted, nothing happened, and the moth hunted there | "Keep still" at once. The place is a little wider than the ferns are drawn, the lesson begins a step from it, and the moth's home ends above that step | [before](before-beside-the-ferns-keys.png), [after](after-beside-the-ferns-keys.png) | [before](before-beside-the-ferns-gamepad.png), [after](after-beside-the-ferns-gamepad.png) | [before](before-beside-the-ferns-touch.png), [after](after-beside-the-ferns-touch.png) | `test_familiar.gd`, `test_wild_creatures.gd` |
| 9 | The opening never named Ampust, and "A NEW FRIEND" then gave it EXP | The last line before the name: "Your friend Ampust has walked with you from the start." | [before](before-opening-keys.png), [after](after-opening-keys.png) | [before](before-opening-gamepad.png), [after](after-opening-gamepad.png) | [before](before-opening-touch.png), [after](after-opening-touch.png) | `test_familiar.gd`; the opening stays under 340 letters, `test_first_minutes.gd` |
| 10 | "Where do I go next?" said only that the line at the top tells it | It answers with the present goal, and then where it always stands. The pause menu has the same goal | [before](before-where-next-keys.png), [after](after-where-next-keys.png), [pause](after-pause-keys.png) | [before](before-where-next-gamepad.png), [after](after-where-next-gamepad.png), [pause](after-pause-gamepad.png) | [before](before-where-next-touch.png), [after](after-where-next-touch.png), [pause](after-pause-touch.png) | `test_asking.gd`, `test_menus.gd` |

`before-satchel-closed-*` and `after-satchel-closed-*` show the moment the satchel closes,
the same on both sides.

## Causes, as they were found

- **1.** `src/game/story_guide.gd` called the cindervole sooty; its picture is orange and cream,
  and its home is west of the pool, not in a south of Fernwood. The species text never said
  sooty, so only the goal and the place in the satchel changed.
- **4.** `src/ui/notice/notice_line.gd` showed the hint only when it changed. Now a hint that
  another line pushes out before its six seconds comes back after that line, and the same hint
  comes back after `REMIND_SECONDS`. Whoever empties the line on purpose owes nothing. After
  Continue the hint did come after "Welcome back" already; what hid it there was the same
  pushing out.
- **6.** `src/world/features/familiar.gd`: the strip began 66 below the tips of the tallest
  fern, and the moth's home (`src/data/spawns/gloamoth.tres`) reached down to 6 above the strip,
  so whoever waited among the drawn leaves was hunted. The moth's feet stand 24 below its
  spawn point, so its home now ends at 360 and the lesson begins at the same line.
- **9.** `familiar.gd`: the opening scene had no word about Ampust.
- **10.** `src/game/asking.gd` answered from the book only. The question is marked `goal` in
  `tools/knowledge/players.toml`, and the ask page tells `Asking` where the player stands.

## Not tried

The story play (`tests/play/play_story.py`) needs a Linux or a web build, which
`scripts/build_game.sh` does not make on a Mac. Its workflow plays it after a push to main or
when it is started by hand. Nothing here was played by a person; the gamepad and touch were
events given to the running game. Sound and voice were not heard: a voice pack would speak the
goal again when it comes back.
