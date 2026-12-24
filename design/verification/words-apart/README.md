# Words that lie on nobody and say what one sees

Five small things that [the play-through](../play-through/README.md) and the pictures by
touch had left open.

| | Before | Now |
| --- | --- | --- |
| 1. Two features spoke at once | Their lines lay on each other, and nobody could read either | One rule for all of them, in `WorldWords`: whoever began first keeps the place, a later line takes the nearest free one. Without room for all, the newest stands and the others wait and come back |
| 2. A talk in the south, where the world ends | The box covered those who talk | It stands at the upper edge of the window, if less of them is covered there |
| 3. "Pip floats" | The familiar stood on the jetty again | It floats beside the jetty until the words are over, and then climbs out |
| 4. "It lands beside your boots" | It stood behind the railway bank, pale | The third flight ends beside the player, and only then the words come |
| 5. A talk said the same as the words over the world | Both stood there | Words over the world wait while somebody talks. What had less than a second left does not come back |

## Tests

`tests/test_words_apart.gd` has a part for each of the five, and each part fails without its
change. One part goes through every feature with words of its own, in seven windows, with
keys and by touch, at three places: two lines at a time, and then all of them at once.
No two of them overlap, and everybody has their turn. `tests/test_words_clear.gd` still
looks at buttons, notice and keys in 16 windows.

## Pictures

The command makes them from the running game. It asks only for what the game had before
too, so the same script also makes the pictures from before, in a checkout of that state:

	godot --path . --fixed-fps 60 --script res://tests/tools/capture_words_apart.gd -- <folder> [part ...]

The parts are `words`, `south`, `pond`, `glide` and `boulder`. The words of the dog and of
the burrow are put there together by the script, because in play that takes three evenings.

## What to know

- In a small window a line of four rows may stand on the player, as before: there the
  buttons leave no other room.
- The box looks only at the player and at whoever stands within 80 units of them. In a low
  window it can cover them at both edges, and takes the one where less of them is hidden.
- While the box is at the top the notice line is hidden, because it would look out from behind it.
