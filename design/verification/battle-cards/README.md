# The cards of a battle can be read on a phone

The pictures come from the running game, before (`before/`) and after (`after/`) the change,
with six marks on both cards. The capture sets the marks directly so the same wild encounter
can show all five tags and the full party count together.

```sh
godot --path . --fixed-fps 60 --script res://tests/tools/capture_battle_cards.gd -- <folder>
godot --path . --fixed-fps 60 --script res://tests/tools/capture_battle_cards.gd -- <folder> --touch
```

The names say the window and the device: `-touch` by touch, `-keys` by keys. At 844 x 390 and
667 x 375 the battle has the layout `wide_large`, at 390 x 844 `upright_large`.

| Picture | Before | After |
| --- | --- | --- |
| `battle-cards-*` | A friend called Mothwickling at level 100 against a Hodmadross, the species with the longest name, both fresh, with the status of the longest name and all three stages. Name, level and HP were 10 screen pixels high. | 20 screen pixels, two for each pixel of a letter. The name has a row of its own; the opponent's level stands beside it. The player's level and HP share the second row, and its bar lies in the dark strip at the bottom. Each card stands above its own creature, sideways; upright the player's card goes below its creature's ring, with its tags above it at the right. Ampust is whole. |
| `battle-cards-techniques-*` | The same with the techniques open. | Nothing of a card lies on the list. |
| `battle-cards-next-*` | Six friends to choose from after a faint. "Who comes in next?" was 10 pixels. | 20 above the friends upright. Sideways a flat dark caption sits below the player’s ring, clear of the bright path and the opponent. |
| `battle-antlermoth-*` | The tallest species on both sides with every tag. Sideways the player's card lay on the antlers of its Antlermoth; upright its tags did, close to the edge of the ring. | Face, eyes and antlers of both are free, and upright both are whole. |

## Measurements, in pixels of the view

- The widest name a player can give is twelve times `m`: 192 at the large size. Hodmadross is
  118, "Lv. 100" 70 and "999 / 999 HP" 128. The player's card is 288 x 64, the opponent's
  236 x 44 sideways and 228 x 44 upright. `tests/test_phone_words.gd` checks the widest name,
  every species and every name of somebody who waits in the world in them.
- The tags stay 10 screen pixels high: fresh, the longest status and three stages take 254 in
  one row, 508 at the large size. Sideways the room above the creatures is 59 high beside the
  opponent's Antlermoth and 98 beside the player's, and both cards with their words take it
  already. Each card shows all its tags with their words.
- Upright, the player’s tags occupy a 192 × 38 area starting at x = 164. This clears
  Ampust even when it steps inward to keep its whole stance in view. On both rings the
  test measured zero pixels cut off at 390 × 844 and 720 × 1280.
- Each set of six marks takes 40 × 5 on the rim, above the player’s name or below
  the opponent’s bar. The ordinary cards remain 200 × 52 and 186 × 40, with 10-pixel
  type drawn at twice the scale at 1280 × 720 and 720 × 1280.
- Sideways the rival's picture stands between the two creatures, and the lesson of the first
  battle is one line below the events, which have two lines while it is there.

The cards for `wide` and `upright` are as before; `test_phone_words.gd` also checks that four
tags of a row that fits its room stand where they stood before the layout placed them.

## Not tried

A real phone. Tags at the large size, and new art for a player's card with a higher dark strip.
Choosing where the picture is cut for the two creatures of each battle, which would move the
backdrop whenever one comes in.
