# Words that help somebody who does not know the game

After the [first play](../first-play/README.md): at every step a stranger knows what to do
and where. All pictures are from the running game, 1280 x 720, taken with

```sh
godot --path . --script res://tests/tools/capture_words.gd -- <folder>
```

| Finding | Before | Now |
| --- | --- | --- |
| 1, the hint to the light | "Soot watches the pale moth above the ferns.", also when no moth is there | "Stand still with Soot in the ferns north of the pool." The familiar and the dark entrance say the same, and the light has words for when the moth is away ([picture](light.png)) |
| 1, every other hint | Something stirs, watches or waits | An act and a place in each ([picture](guide.png)) |
| 8, the signpost | Cannot be read | Three lines: west, east, and a note in chalk ([picture](town.png)) |
| 12, Ampust | In the first menu of the first battle, and nowhere before | Three lines and its own picture beside the player, once the familiar has its name ([picture](first-friend.png)) |
| 14, a friend in the sanctuary | "stays where it is" | All six lines look towards the shelter, and two say what it is for ([picture](sanctuary.png)) |
| 19, the Doctor's Letter | Cannot be read, and the doctor does not mention it | USE reads it, and the doctor thanks for the visit once ([picture](letter.png)) |
| 20, the porter | "The train brings the water in barrels" | "used to bring", and it "has been cold for years now". What the porter says after the decision fits, and so does the straw boater on the fence ([picture](town.png)) |

`tests/test_story_guide.gd` knows the act and the place of every step and of every next
friend. A new step without them fails there, and so does a place that is not where the map
has it, a level, or the name of a key.

## Not in the pictures

- "Look into the cold locomotive on the tracks in Brassleaf.": the opening scene runs until
  the familiar has a name, so nobody sees this line.
- "Make one more friend in Fernwood, east of town.": it stands in for a creature without a
  line of its own, and there is none now.

## Left alone

- The second half of finding 8: what is tall still hides who stands behind it.
- Finding 2, how strong one should be for Corin and the guardian, has been answered elsewhere.
- Why Ampust comes along is a proposal, because how it lives is for the owner to say.
