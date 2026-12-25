# The cards of a battle can be read on a phone

The pictures come from the running game, before (`before/`) and after (`after/`) the change,
with the same capture:

```sh
godot --path . --fixed-fps 60 --script res://tests/tools/capture_battle_cards.gd -- <folder>
godot --path . --fixed-fps 60 --script res://tests/tools/capture_battle_cards.gd -- <folder> --touch
```

The names say the window and the device: `-touch` by touch, `-keys` by keys. At 844 x 390 and
667 x 375 the battle has the layout `wide_large`, at 390 x 844 `upright_large`.

| Picture | Before | After |
| --- | --- | --- |
| `battle-cards-*` | A friend called Mothwickling at level 100 against a Hodmadross, the species with the longest name, both fresh, with the status of the longest name and all three stages. Name, level and HP were 10 screen pixels high. Upright the tail of Ampust was cut off at the left edge. | 20 screen pixels, two for each pixel of a letter. The name has a row of its own; the opponent's level stands beside it. The player's level and HP share the second row, and its bar lies in the dark strip at the bottom. Each card stands above its own creature, sideways; upright the player's card goes below its creature's ring, with its tags above it at the right. Ampust is whole. |
| `battle-cards-techniques-*` | The same with the techniques open. | Nothing of a card lies on the list. |
| `battle-cards-next-*` | Six friends to choose from after a faint. "Who comes in next?" was 10 pixels. | 20, without a frame, above the friends. |
| `battle-antlermoth-*` | The tallest species on both sides with every tag. Sideways the player's card lay on the antlers of its Antlermoth; upright its tags did, and both Antlermoths were cut off at the edges. | Face, eyes and antlers of both are free, and upright both are whole. |

## Measurements, in pixels of the view

- The widest name a player can give is twelve times `m`: 192 at the large size. Hodmadross is
  118, "Lv. 100" 70 and "999 / 999 HP" 128. The player's card is 288 x 64, the opponent's
  236 x 44 sideways and 228 x 44 upright. `tests/test_phone_words.gd` checks the widest name,
  every species and every name of somebody who waits in the world in them.
- The tags stay 10 screen pixels high: fresh, the longest status and three stages take 254 in
  one row, 508 at the large size. Sideways the room above the creatures is 59 high beside the
  opponent's Antlermoth and 98 beside the player's, and both cards with their words take it
  already. Each card shows all its tags with their words.
- Upright the outer edges of the two rings lie 404 apart, more than the view is wide (360). A
  creature that would be cut off steps inwards on its ring, at most 44 on the player's and 36
  on the opponent's. Every species is then whole in the picture but Ampust, which reaches 92
  behind its feet in its stance. It loses on the player's ring nothing at 390 x 844 and 14.5 at
  720 x 1280; on the opponent's 7.5 and 22.5. Before, it lost 43.5 and 58.5 on either ring,
  and eleven other species lost from 1 to 30 (Antlermoth 15 and 30). The left part of the player's ring stays cut off
  by 14 at 390 x 844: moving the picture would cut off the other ring as much.
- Sideways the rival's picture stands between the two creatures, and the lesson of the first
  battle is one line below the events, which have two lines while it is there.

The cards for `wide` and `upright` are as before; `test_phone_words.gd` also checks that four
tags of a row that fits its room stand where they stood before the layout placed them.

## Not tried

A real phone. Tags at the large size, and new art for a player's card with a higher dark strip.
Choosing where the picture is cut for the two creatures of each battle, which would move the
backdrop whenever one comes in.
