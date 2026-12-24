# Battles at the reader's pace, and food from the hand

What became of findings 3, 4, 5, 6, 7, 13, 15, 16 and 18 of the
[first play by eye](../first-play/README.md). All pictures are from the running game,
taken with `tests/tools/capture_reader_pace.gd`. The rules are in
[What a battle looks like](../../../docs/book/src/making/battle-look.md).

## A friend that eats from the hand (finding 5)

![Mossling comes over, takes the biscuit, gets a name and joins](by-hand.gif)

Whoever walks up to a creature with a heart and presses the key can choose:

![Offer a Moss Biscuit, Battle it, Leave it be](8-offer.png)

It eats beside the player, on the side where the familiar does not hide it:

![Mossling eats, the player holds out the biscuit](9-eating.png)

The rules of friendship are the same as in a battle. `tests/test_hand_feeding.gd` compares
both ways for every species that lives here, at four levels of health.

## Seconds for each round (finding 4)

| Battle | Player | Rounds | Before | After | The longest, before | After |
| --- | --- | --- | --- | --- | --- | --- |
| a wild Cindervole | presses nothing | 3 | 5.4 | 5.0 | 6.7 | 6.6 |
| a wild Cindervole | taps | 3 | 1.7 | 1.7 | 2.0 | 2.0 |
| a wild Cindervole | holds | 3 | 0.8 | 0.8 | 1.0 | 1.0 |
| Corin | presses nothing | 19 | 5.2 | 4.6 | 7.1 | 6.8 |
| Corin | taps | 19 | 1.5 | 1.5 | 2.0 | 2.0 |
| Corin | holds | 19 | 0.7 | 0.7 | 1.1 | 1.1 |
| the guardian | presses nothing | 15 | 5.9 | 5.2 | 7.8 | 7.6 |
| the guardian | taps | 15 | 1.9 | 1.9 | 2.3 | 2.3 |
| the guardian | holds | 15 | 0.9 | 0.8 | 1.2 | 1.2 |

"Presses nothing" reads every line to its end. "Taps" presses the key 0.3 seconds after
each line has begun. "Holds" keeps it down. The same battles with the same choices,
measured with `tests/tools/measure_rounds.gd`, before and after the change.

Going on by key was as fast before; it is new that the game shows it. Somebody who
presses nothing waits about a tenth less, because what was said twice is gone. It is not
less than that because each line stays long enough to be read.

A move and what it does are one line now. The names are not said again:

![The wild Cindervole uses Soot Kick, and what it did, in one line](2-one-line.png)

The sign in the corner is always there. The first battle of a game also says it in words:

![Read on with F, or hold it to hurry](1-first-battle.png)

## While the guardian holds still (finding 3)

Its shield is up, and the mark is on the Instinct. Under TECHNIQUES nobody is told to
strike any more.

![The Instinct is marked](5-guardian-holds-still.png)
![Choose one of Brackenewt's techniques](6-guardian-techniques.png)

## A refusal waits (finding 13), the switch menu starts at who is in (finding 15)

![The reason stays until F is pressed](3-refusal.png)
![Brackenewt is in and marked](4-switch.png)

## Names of new moves (finding 18)

Main had repaired this in the meantime. `tests/test_reader_pace.gd` now also checks it
with six rows at once.

![Six rows, each with the whole name](7-new-moves.png)

## What cannot be seen in a picture

- **Findings 6 and 7:** a key that was already down when a menu, a battle or a box for a
  name opened does nothing until it was let go. One F or Enter too many no longer
  writes into a box for a name or closes it. `tests/test_reader_pace.gd` holds and presses the keys.
- **Finding 16:** there is still no EXP for a lost battle. By the rules a creature that has
  fainted gets none, and in a lost battle all of them have. The doctor now says so when
  somebody was beaten.
