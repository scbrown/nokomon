# What a battle looks like

`ExplorationWorld.battle_place()` says where it begins,
by the place of the player and never by the opponent: `farms` at the farms, `town` up to x = 1096,
`hollow` from x = 1920, `forest` between. Each has its `backdrop_` picture. In the Hollow the
light comes from the familiar, who sits and watches (**Proposal**).
`BattleBackdrop` shows town and forest in the light of the hour, with a few drops in the
rain, the lamp and the windows of the town, and fireflies in dry nights (**Proposal**).
Around the two who battle the ground keeps the brightness of the day and only takes the
color of the hour, so half of the outline of every creature has at least 2.5 to 1 against
what is behind it at every hour; by day it is 2.6. Letters and health lie on frames of
their own that no hour reaches. Time stands still and no rule knows of it.
`tests/test_battle_hours.gd` measures this and plays the same battle at noon and in the
rainy night.
`BattleArt.effect_of(event)` names the effect of an event. A new kind of event needs
one there or a line in `BattleArt.WITHOUT_EFFECT`. Effects keep their own time, so
nobody who holds the confirm key waits for them, and a creature brightens gently at
most twice a second. Antlermoth lowers its crown as soon as its intent is a guard, so the player
sees it before choosing ([how it waits](battle-animation.md#the-guardian-waits)).
Corin is seen when he sends out his first creature and when the battle ends.

Whoever is sent in by choice has the tag FRESH on its card until its first technique, see
[Changing places](battle-rules.md#changing-places). Two arrows over an opponent say that it is
about to be called back.

**Poses and weight** (all of this is **Proposal**). Every creature has five poses,
`windup`, `strike`, `hit`, `instinct` and `spent`:

- The .pxl creatures have one key frame each, `assets/gen/poses/<creature>_<pose>.png`,
  listed in `CreatureDefinition.battle_poses`. One frame is enough, because the motion
  between them comes from the screen.
- Ampust and Srmimilghel are never redrawn. `MovedPicture` makes their poses while the
  game runs: it leaves out, repeats and moves whole pixels of the picture, so that it
  squashes, stretches and leans over its feet. No pixel in a pose is new, and the files
  stay as they are. Any creature without key frames gets its poses this way.
- Some stand ready in a loop and have frames between their poses, see [How a creature moves in battle](battle-animation.md).
- Cosmetics follow the poses, through the points of a key frame or through
  `MovedPicture.moved()`.

**The pace of a battle** is the reader's:

- One press goes on at once, holding the key hurries. A small sign in the corner of the
  lines shows the key, and the first battle of a game says it once.
- What a move does goes on in the line of the move, without the names again
  (`BattleText.is_result()`, `result_of()`): "Pip uses Tomb Dust. It takes 6 HP."
- Whoever presses nothing still sees every line long enough to read it, at 30 letters a
  second from the first word.
- `tests/tools/measure_rounds.gd` measures the seconds for each round.
- When a guardian is seen to hold still, a blow would come back harder. So the marked
  command is then the Instinct, or Switch, and not Techniques.
- The switch menu starts at the creature that is in, which cannot be chosen itself.

`BattleScreen` plays each event with one tween whose steps run side by side. The
motions happen while the line is read, which is why more of them cost no time:

- A strike winds up while its line is read and arrives at the very end, so that the blow
  falls exactly when the next event, the damage, begins. The attacker goes back meanwhile.
- How well a hit works is seen by shape, not by color. At 2x: a wide ring of rays, a stop
  of 0.1 seconds, a long recoil and a small shake of the view. At half: a small arc and
  three falling chips, and hardly any recoil. The effect of the affinity stays in both.
- A friend is called with **a brass tag on a ribbon**, thrown to the place where it is to
  stand. The friend knows its tag and leaps to where it lands. Nobody is kept in
  anything: that would not fit friends who come along because they want to. Wild creatures
  leap out of the wild, and the guardian falls heavily.
- No event may take longer than it did before the poses. `tests/test_battle_weight.gd`
  holds that, and `tests/tools/measure_turns.gd` prints whole turns.
- Each new press of confirm, cancel, the mouse button or a finger skips to the end of the
  present event. Holding it still hurries.
