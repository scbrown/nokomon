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

The story was played to its end, with the water sent back to the pool.

The first part was played in the build with the start menu (#38), the Hollow and the
guardian in main at #45, and the decision over the water in main at #54.

## Findings, worst first

"Then" is the build of the start menu (#38), "now" is a later one. Places are world
coordinates. All of these are left alone here. What had been corrected in main before
this was finished is not in the list.

| # | Kind | Place | Expected | What happened | Proposal |
| --- | --- | --- | --- | --- | --- |
| 1 | unclear | ferns above the pool (1650, 480) | The hint leads to the light | "Soot watches the pale moth above the ferns." I had befriended the moth, the grove was empty, and I looked in the grove, not in the ferns. Stuck for 17 steps ([then](grove-without-moth.png)). The lesson works without a moth, but its text speaks of one ([here](moth-that-is-not-there.png)). Now another moth comes after a while, so the place is the open part | Name the act and the place: "Soot wants to sit still with you in the ferns by the pool." |
| 2 | unclear | Corin (1014, 501) and the Hollow | Whoever does what the hint says is ready | Corin asks for "two that are fit", has three, and takes 36 of 36 HP in one hit. The guardian was level 10 then and is 13 now; my six were 5 to 7 | Let Corin and the journal say what level or how many friends would be wise |
| 3 | unclear | guardian, half health | The screen helps me to do the right thing | The journal says not to strike while it holds still. In that very turn the line under its shield says "Strike with one of Lid's techniques." ([picture](strike-while-it-guards.png)) | "Choose one of Lid's techniques.", and the marked command need not be TECHNIQUES |
| 4 | slow | every battle, most of all the guardian | I can go on when I have read | About eight seconds of text for each round. Holding F makes it faster, and nothing says so | Say it once in the first battle, and show a small sign while text plays |
| 5 | unclear | a creature with a heart | A friend takes a biscuit from my hand | F starts a battle, in which it "is about to strike" ([a heart behind the sign](behind-the-sign.png)) | Offer food in the world when it has a heart; a battle only if the player wants one |
| 6 | unclear | Gloamoth, grove | It flees, so I may walk after it | Touching it starts the battle at once, and the held walking key moves the cursor to INSTINCT ([picture](battle-while-walking.png)) | Take no keys that were down before the menu opened |
| 7 | bug | name of a new friend | F closes the page, the name box opens | One F too many replaces the suggested name with "f" ([picture](stray-f.png)) | Take no letters for the first moment, or until F was let go |
| 8 | unclear | signpost (960, 480) | I can read it, and I can see myself | It cannot be read. Behind it the player disappears ([picture](behind-the-sign.png)), and F started a battle with a Mossling that was hidden there as well. The same between the trees of the Hollow, where only Soot can be seen ([picture](behind-the-trees.png)) | Give it one line of text; make what is tall see-through while somebody is behind them |
| 9 | ugly | line with the keys, everywhere | I can read it, and later it is gone | Thin yellow letters straight on the world, without a plate. The new letters are whole, but water, sand and roofs still show through ([now](keys-over-the-pool.png)). It never goes away, and in the build of #45 not behind a name box either ([then](key-line-under-box.png)) | A dark plate like the notice has; hide it once every key was used, and show it in Pause |
| 10 | ugly | narrow window, as on an upright phone (390x800) | I can play | The backdrop of a battle repeats up and down, mirrored: five Soots, two of them on their heads ([picture](portrait-battle.png)). Battle and text box shrink with the width, so letters are about five pixels high and lose strokes ([enlarged](portrait-window.png)) | Fill the rest with a plain dark colour, and a larger scale for the interface when the window is upright |
| 11 | unclear | people | F works when I stand before them | I have to overlap them. "There is nothing close enough to interact with." comes often, and stays while a talk is open | A longer reach in the direction one looks, and a small mark over whoever would answer |
| 12 | unclear | first battle | I know who battles for me | An Ampust that nobody has mentioned. Its name stands in the first menu, and that is all | One line by the porter or the doctor |
| 13 | unclear | OFFER FOOD | A refusal keeps the biscuit, or says why | The food is gone, and the reason is on the screen for about a second | Leave that one line until a key is pressed |
| 14 | unclear | shelter in the sanctuary | A friend there can be asked to come along | Brackenewt "stays where it is" ([picture](newt-stays.png)), which sounds like a no. Only the doctor names the shelter, and only when everybody is healthy | Let the friend look towards the shelter in its line |
| 15 | unclear | switch menu | The first card is marked | The first card that may be chosen is marked, so the same keys lead to another creature than the last time | Start at the creature that is in now |
| 16 | unclear | lost battle | A little for what I did beat | Lantern was beaten, and there are 0 EXP | EXP for each beaten creature, or say why not |
| 17 | ugly | closing scene | I see what the words say | Corin speaks and is nowhere to be seen. Soot "cannot stand still", and lies asleep before the sluice. "Something wide" on the bank is half behind the text ([picture](closing-scene.png)) | Let Corin come in; let the familiar run; move that view up by a tile |
| 18 | ugly | after a battle | I can read the name of the new move | "Swarm Desce..." ([picture](after-the-battle.png)) | Put it on a line of its own |
| 19 | unclear | satchel, Doctor's Letter | I can read it, or hand it over | Neither, and the doctor does not mention it | One line by the doctor |
| 20 | unclear | porter (780, 600) | What he says fits what I see | "The train brings the water in barrels", and the only train has been cold for years | "...used to bring" |
| 21 | ugly | Ampust, Srmimilghel | They look like the others | Both are drawn by another hand than everybody around them ([Ampust](battle-while-walking.png), [Srmimilghel](corin-after-not-yet.png)). The vision says that both are the owner's own pictures and confirmed, so this is only what a stranger sees | None; the owner decides |

## Special cases

- **Page loaded again in a battle and in a talk** (build of #54). Continue leads back
  to the last save. After the battle the party stood in the ferns, all healthy. Nothing was
  lost and nothing hung. A battle that goes badly can be left that way at no cost.
- **Keys pressed quickly.** Satchel, party and pause one after the other, and up to 30
  times F: no hang, and never two menus at once. Only the name box takes an F too many
  (finding 7).
- **Lost on purpose.** Healed in the clinic, with kind words. There are no EXP (finding 16).
- **A full party.** With six in the party the next friend goes to the sanctuary, and the game says so.
- **Sizes.** 480x270, 640x360, 1000x700, 1280x720 and 1920x1080 are fine. In the build of
  #45 small letters lost rows at 640x360 ([then](small-window-text.png)); with the new
  letters they are whole. 390x800 is not fine (finding 10).

## Against the vision

- **"Creatures are living beings", "understanding".** The pool keeps this promise
  fully: one learns to stand still, and it is remembered. The grass does not. The
  Mossling that comes singing, with a heart, can only be answered with a battle
  (finding 5).
- **"Attachment".** Strong for the familiar, which has an entrance and gets a name.
  Ampust, who fights in front all the way, has neither (finding 12).
- **"Minimal friction, short interactions".** The world is quick. Battles are not: eight
  seconds of text a round, and more than twenty rounds with the guardian (finding 4).
- **"Reading their behavior".** The intent over the opponent does that very well. The
  line under it works against it (finding 3).
- **How hard.** The design page expects levels 7 to 9 before the guardian. Whoever
  follows the hints, as I did, is there with 5 to 7, and no line says that this is
  early (finding 2).
- **"No obviously perfect solution".** Yes. Corin's mother carries water, the pool has
  eyes, and the sluice names both costs before one chooses.
- **"Choices carry visible consequences".** Yes: the sluice, the town and the pool all look
  different afterwards, and Corin says what it costs him ([picture](closing-scene.png)).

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

Sound, gamepad, touch, a real graphics card (this was software rendering), Windows and
Linux builds, the page loaded again inside the clinic, and the water sent to the town.
The new poses in battle (#57) and the journal that opens (#58) came after the last play.
