# A first play, by eye

Somebody who knew nothing about the game played the web build in a real browser: look
at the picture, decide, press keys. Vision, design page, code and tests stayed unread
until the points named below. [The diary](diary.md) tells it step by step. The
automatic player of [`play-through`](../play-through/README.md) knows the state of the
game; this one did not.

## How far without help

**Alone: from New Game to the sixth friend, the clear pool, the sanctuary and the
victory over Corin.** After that, with help:

1. **The light for the dark wood.** Stuck for 17 steps, then read `familiar.gd` (finding 1).
2. **The speed of the battle text**, from `battle_screen.gd`, after three tries at the
   guardian (finding 4). It made the battle shorter, not easier.
3. Between two tries, the code of Corin and of the satchel, the notes of the automatic
   player and the list of what had changed in main. They say little about the guardian,
   but I was no longer somebody who knows nothing.

The guardian was beaten at the fifth try. Only the fourth was lost: the first three
went badly and were cut off by the time limits of my runs. The vision and the design
page were read when I had found the sluice and its question.

The first part was played in the build with the start menu (#38), the Hollow and the
guardian in main at #45, @LAST@.

@TABLE@

## Special cases

The last of these are still being played.

## Against the vision

- **"Creatures are living beings", "understanding".** The pool keeps this promise
  fully: one learns to stand still, and it is remembered. The grass does not. The
  Mossling that comes singing, with a heart, can only be answered with a battle
  (finding 5).
- **"Attachment".** Strong for the familiar, which has an entrance and gets a name.
  Ampust, who fights in front all the way, has neither (finding 11).
- **"Minimal friction, short interactions".** The world is quick. Battles are not: eight
  seconds of text a round, and more than twenty rounds with the guardian (finding 4).
- **"Reading their behavior".** The intent over the opponent does that very well. The
  line under it works against it (finding 3).
- **How hard.** The design page expects levels 7 to 9 before the guardian. Whoever
  follows the hints, as I did, is there with 5 to 7, and no line says that this is
  early (finding 2).
- **"No obviously perfect solution".** Yes. Corin's mother carries water, the pool has
  eyes, and the sluice names both costs before one chooses.
@VISION@

## What was good

- The opening with the familiar, and that it follows, sits down and has something to
  say in every place.
- The pool: the best part of the game.
- The dark that draws back around the glowing familiar, and the Hollow in battle.
- The guardian says its trick beforehand, shows it, and can be beaten by thinking. The
  fifth try, with a plan, was a real victory.
- Losing is kind: carried to the clinic, healed, nothing taken.
- The intent icons, the screen for choosing a new move, the party and outfit screens.
- The doctor's nests, with one's own creatures in them.
- Corin is no villain, and steps aside like somebody who means it.
- The questions that cannot be taken back have the harmless answer first. Hammering F
  at the sluice led to "Not yet" each time and never to a decision.

## Corrected here

- After "Not yet", Corin said "Everyone back on their feet? So are mine." as if there had
  been a battle ([before](corin-after-not-yet.png)). He now asks "Back already? My three
  are ready when yours are.", and keeps the old line for after a battle that he has won.
  `test_encounters.gd` covers both.

Two more had already been corrected in main when this was finished: USE in the satchel
that did nothing ([then](use-says-nothing.png)), and "KEY ITEM" on the button of copper
scrap.

## Not tested

Sound, gamepad, touch, a real graphics card (this was software rendering at about 30
frames a second), Windows and Linux builds, and the water sent to the town.
