# A press does what the player means

Rows 2, 3, 7, 8 and the first part of 12 of [the first half hour by somebody
new](../half-hour-new/README.md). Every picture comes from the running game at 1280x720,
made by `tests/tools/capture_press_meant.gd` once from the game before this change
(`before-…`) and once after it (`after-…`), with the same steps.

| | Before | After | Held by |
| --- | --- | --- | --- |
| 2 | Every line, the last one too, says CONTINUE, and the press after the last line begins the same talk again: [last line](before-last-line-keys.png), [the next press](before-press-after-the-last-line.png). | The last line says CLOSE with keys, a gamepad and touch: [F](after-last-line-keys.png), [A](after-last-line-gamepad.png), [TAP](after-last-line-touch.png). The next press does nothing and no mark hangs anywhere: [the next press](after-press-after-the-last-line.png). After a step or 1.5 seconds Corin answers again, without walking away; somebody else beside him answers at once. | `tests/test_press_meant.gd`, `tests/test_dialogue_box.gd`, `tests/test_controls.gd` |
| 3 | From the south bank the reeds answer, not the stump: [picture](before-stump-from-the-south-bank.png). | The snag in turn has the mark and is worked: [picture](after-stump-from-the-south-bank.png). From every place on the bank from which it is within the reeds' reach, at each of the three stages. | `tests/test_press_meant.gd` |
| 7 | Whoever presses on with F after a talk writes "ff" into the name, and taps on SPACE blank it. | F and taps are held back until the player stops for 0.4 seconds; the suggested name stays: [keys](after-name-after-pressing-on-keys.png), [touch](after-name-after-pressing-on-touch.png) (before: [keys](before-name-after-pressing-on-keys.png), [touch](before-name-after-pressing-on-touch.png)). The same in the familiar's naming box. | `tests/test_dialogue_box.gd`, `tests/test_naming_box.gd` |
| 8 | With the mossling beside the player, Corin a little farther answers: [picture](before-mossling-beside-corin.png). | The nearest answers, features and wild creatures measured alike, and the mark is over it: [picture](after-mossling-beside-corin.png). Of two about as near, the one the player looks at. | `tests/test_press_meant.gd`, `tests/test_same_moment.gd`, `tests/test_world_features.gd` |
| 12 | Pressing on after a won battle takes the first answer of the next choice before it can be read: [picture](before-first-choice-after-pressing-on.png). | The choice waits for a fresh press after a pause: [picture](after-first-choice-after-pressing-on.png). Also for the new move. | `tests/test_progress.gd` |

## How it is done

- `ExplorationWorld` asks everybody who could answer, at the player and up to 48 units
  ahead, and takes the nearest. A creature is measured by its feet; a feature says where it
  stands with `answers_from()`, by default below its mark as below a person's. Where the
  mark of a thing hangs high, as over the tunnel stump, over Antlermoth or for the listening
  stone, the feature names the place itself. At the pool the snag in turn counts as at hand.
- Whoever answered last is left out, and has no mark, until the player has moved or 1.5
  seconds after the talk have passed. A teleport counts as moving.
- `DialogueBox` and `NamingBox` take no confirming key and no tap during the pause, and
  each press that comes too early begins the pause again. The choices after a battle have
  the pause now, as the question about food had.

## Not tried

The story play in the exported web or Linux build: the build needs export templates that
were not on this computer. The story player inside the engine
(`tests/test_story_player.gd`, `tests/test_gamepad_story.gd`, `tests/test_finger_story.gd`)
ends with every step done. The gamepad and touch were simulated, not real. Nobody new
played it again.
