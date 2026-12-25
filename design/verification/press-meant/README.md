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

## After the review

The rule: whoever has the mark answers, and nobody else. Each point began with a test that
was red on the game before the repair and is green after it.

1. **The marked one says no.** Before, the talk was remembered before `interact()` was asked,
   and when the marked one said no, the old order asked every feature again: Corin, who had
   just talked, began anew. Red: `tests/test_press_meant.gd` "and when it says no, nobody else
   answers: Corin true". Now the talk is remembered only once `interact()` took the press,
   and that old order is gone. In the whole test suite it answered for one feature only, the
   clinic, at the turned-back bed and at its doors seen from inside; they have a mark now.
   The press that nobody with a mark takes is kept only by a feature in the middle of
   something (`is_busy()`, as while a door fades), so it does not tell of nobody near.
2. **Known by who they are.** Before, whoever had just talked was known by where the mark hung,
   so somebody who walked on a little began the same talk again. Red: "when the walker has
   walked on, there is no mark over them: (1512, 244)" and "the press does not begin the talk
   again: [walker, walker]". Now a feature names the one who answers (`answerer()`): the farm
   folk and the people of the town by their names, any other feature by itself. Tested with
   somebody who walks, with one who answers last and follows (as the familiar does), and with
   two people of one feature, where the neighbour answers at once.
3. **Nobody kept out for good.** The pause of 0.4 seconds after each early press stays. Once a
   box has been open for 3 seconds, the next new press counts. Red: with a press every 0.2
   seconds nothing got through in 6 seconds; now it gets through after about 3, and before
   that no letter is written (`tests/test_naming_box.gd`). The book says it in
   [Screens, input and prompts](../../../docs/book/src/making/screens.md).
4. **Cost.** `mark_place()` runs in every frame. `tests/tools/measure_mark_place.gd` calls it
   1,000 times at each place, late in the morning when everybody is out, on main (`df0fb7b1`)
   and on this branch in turn, three times each, on a computer that was busy with other work
   (load about 50). Microseconds for each call, the middle of 1,000 calls, three runs:

   | Place | Main | This branch | Difference |
   | --- | --- | --- | --- |
   | Town, everybody out | 156, 170, 144 | 237, 234, 219 | +0.07 ms |
   | Farms, everybody out | 146, 147, 119 | 293, 259, 282 | +0.14 ms |
   | Pool | 163, 157, 148 | 249, 201, 197 | +0.06 ms |
   | Alone in the forest | 289, 274, 255 | 217, 217, 192 | -0.06 ms |
   | Forest, every wild creature near | 102, 107, 111 | 241, 284, 234 | +0.15 ms |

   The worst of 1,000 calls was between 1.4 and 62 milliseconds on both, in every place, and
   follows the other work on the computer, not the game: it says nothing here. Main stopped
   at the first who had a mark; the nearest of all needs everybody in reach at all three
   places ahead. What made it cheaper: features without a `mark_over()` of their own are no
   longer asked (33 instead of 50 at each place), the creatures ahead are found once for the
   mark and for whether one waits, no lambda and no object for each feature asked (an object
   only for whoever has a mark), and `_answer()` runs once a frame. Still allocated in every
   frame: a few small arrays. The goal of at most 0.1 milliseconds more is met in the town, at
   the pool and alone; at the farms and with every creature near it is about 0.05 milliseconds
   over. Not tried: asking again only when the player, the facing or the creatures near have
   moved, because people walk while the player stands still and their mark would stay
   behind; and a `marks_in` for each of the 32 features that still have none.
   The browser build could not be made on this computer, so it was not measured there; the
   story play workflow plays it.

## After the story play

The story played by itself stopped at the end of the jetty, on Linux and in the browser, while
main went through. Every later failure followed from that one.

- **across** (hits a player). On the jetty the pond talks first ("no way over"), then the
  familiar learns to swim, a talk the game begins by itself. Its end refreshed the quiet
  moment of whoever had answered the press before, the pond, so the first press after the
  lesson was swallowed without a sign (`ExplorationWorld._end_talk()`), although the pond had
  something new to offer: the line goes over now. Now only the end of the talk that the press
  began starts the quiet moment (`_begin_talk()` and `_end_talk()` in
  `src/world/exploration_world.gd`), and any fact that changes afterwards ends it. Red before:
  `tests/test_press_meant.gd` "after a talk he did not begin, Corin has the mark: (inf, inf)"
  and "once something has changed, Corin has the mark at once: (inf, inf)". The press after
  the last line of a talk still begins nothing.
- **homeward, night, graves, rain, fitting, pool_life, boulder, corin, hollow, farms, save**:
  the player was left on the near side of the pond, and every step after it went from there.
  Played again from a new game on this computer, all of them are done.
- **through_decide, around_decide** ("it is ''") and **lane_work** ("The old cart does not
  answer"): the gate asks its question, and the farmhand speaks of a lane, only once the water
  has been decided (`PathDecision.is_open()`), and that step was not reached. Played from a
  save after the story, the gate and the cart answer the first press, on main and on this
  branch alike. Not the nearest one answering, and not the choice that waits for a pause.
- **decide_other** ("the sluice does not answer"): it begins from the save before the water
  decision, which was never made.

Once the line went over, one step failed on both, **through_town** ("the porter says nothing
about it"), and it hits a player too. After the path through the farms the porter keeps
silent at first and talks the next time (`Remembrance.keeps_silent()`). The press after his
silence was for somebody else: he kept quiet for the moment after a talk, and the dig spot
by the bread stall answered instead, again and again as the player pressed. Now whoever
keeps silent at first answers the next press at once (`ExplorationWorld.has_more_to_say()`).
Red before: `tests/test_press_meant.gd` "then the porter has the mark at once: (inf, inf)" and
"and talks at the next press". The same holds for the farm folk and the milliner, who keep
silent in the same way.

## Not tried

The story play in the exported web or Linux build: the build needs export templates that
were not on this computer. The story player inside the engine
(`tests/test_story_player.gd`, `tests/test_gamepad_story.gd`, `tests/test_finger_story.gd`)
ends with every step done. The gamepad and touch were simulated, not real. Nobody new
played it again.
