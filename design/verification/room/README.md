# Room for words, pictures and people

What [the play-through](../play-through/README.md) had left open, before and after. The
numbers are those of its list; number 3, people at night, is not part of this.

| | Before | After |
| --- | --- | --- |
| 1. Words lay under the buttons. They go aside now. | [burrow](before/words-burrow-390x800.png), [moss](before/words-moss-390x800.png) | [burrow](after/words-burrow-390x800.png), [moss](after/words-moss-390x800.png) |
| 2. An outfit was hard to see. The friend stands large in the lists and tries on what has the focus. The neckerchief was green on green and is madder red. | [wide](before/outfit-mossling-1280x720.png), [upright](before/outfit-mossling-390x800.png) | [wide](after/outfit-mossling-1280x720.png), [choosing](after/outfit-neck-1280x720.png), [upright](after/outfit-mossling-390x800.png) |
| 4. The player hid whom they talked to. They step back when the talk begins. | [Corin](before/talk-corin-1280x720.png), [farmer](before/talk-farmer-1280x720.png) | [Corin](after/talk-corin-1280x720.png), [farmer](after/talk-farmer-1280x720.png) |
| 5. Upright, the journal and the satchel were half empty. Their pictures grow. | [journal](before/journal-mossling-390x800.png), [satchel](before/satchel-tools-390x800.png) | [journal](after/journal-mossling-390x800.png), [satchel](after/satchel-tools-390x800.png) |
| 6. At 360 x 640 there was no room for the large friend. Free places are folded away. | [party](before/party-one-360x640.png) | [party](after/party-one-360x640.png), [a party of six](after/party-mossling-360x640.png) |
| 7. Bare ground showed below the closing scene. The forest goes on there. | [wide](before/closing-pool-pool-1280x720.png), [upright](before/closing-pool-pool-700x1000.png) | [wide](after/closing-pool-pool-1280x720.png), [upright](after/closing-pool-pool-700x1000.png) |

## Other than proposed

- **1.** The words do not only move up. They take the shortest way up, down or aside, and
  stay off people and creatures where there is other room. At the burrow on a small phone
  there is none, and they stand on the paws of those they are about.
- **4.** The player does not stop earlier, because from the side nobody is hidden and the
  mark over somebody's head should not come later. They step back when the talk begins, and
  only if they hide somebody.
- **6.** With five or six friends nothing can be folded. At 360 x 640 their cards are then
  larger than a picture on the paper would be, and the words have the paper for themselves.

## Found on the way

A full page of the journal was up to 160 units too high for the book at 360 x 640. In
such a window its words now stand [beside the picture](after/journal-full-360x640.png).

## Tests

| Test | What it looks at |
| --- | --- |
| `tests/test_words_clear.gd` | words in 16 windows, with keys and by touch. It also puts words back where they were before, and the automatic player has to report them. |
| `tests/test_making_room.gd` | a talk with everybody outside and every creature, from each open side |
| `tests/test_large_pictures.gd` | outfits, the folded party, the pages of the journal and the pockets of the satchel, and the color of the neckerchief on every creature |
| `tests/test_closing.gd` | ground and trees all the way down below the closing scene |

The pictures are made with

    godot --path . --fixed-fps 60 --script res://tests/tools/capture_room.gd -- <folder> [part ...]
