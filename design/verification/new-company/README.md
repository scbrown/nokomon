# New company, and a goal that knows where you are

Three made-up players had played [the first ten minutes](../first-ten-minutes/README.md). Four
of their proposals needed more than a repair. This is what became of them.

**The pictures before and after are still to be taken**, and nobody has looked at this in the
running game yet. `tests/tools/capture_new_company.gd` takes them, 1280 x 720. It runs in the game
as it was before, too:

    godot --path . --fixed-fps 60 --script res://tests/tools/capture_new_company.gd -- <folder>

## 1. A new friend stays a moment

It was gone as soon as it had joined. Now it comes to the player's side, stands there with a
heart for two and a half seconds and goes along, or towards the clinic when the party is full.
Whoever walks on is not held up.

## 2. A heart is no battle

The ram came over with a heart, and one press began a battle at level 7. Now it shows a lowered
head with two horns, because nobody can win it over. Whoever has come over by itself is asked
about first, and leaving it is the first answer. A creature that is much too strong is announced,
also when it attacks.

## 3. The woods after a lost battle

Two battles, the second one lost. Whoever had battled was away for a minute. Now they are at their
places again when the player comes back, and rest there with a sign over them. They cannot be
battled until that minute is over; whoever greets one hears that it is out of breath. Those who
had only run off are back, too.

## 4. The goal at the farms

"East of town" was said to somebody who stood in the west. Now the line at the top speaks at the
farms only of what is there, and otherwise is quiet until the player is back in the town. The
satchel and the pause menu still tell the whole goal to whoever asks.

No line that a storyteller may have spoken already was changed. Two are new:
`narration/guide/friend_lambcap` and `narration/guide/hay`.

## A stone that does more than speak

Of the stones on the old path that only had something to read, the one with the tracks now has
something for the familiar: it runs over and lays its paw on the paw in the stone.

## How it was tested

`tests/test_new_company.gd` plays all of this with keys. Each of the four parts fails when its
change alone is taken out of the game.
