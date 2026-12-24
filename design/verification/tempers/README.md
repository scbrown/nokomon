# Each creature battles in its own way

What the Field Journal says about the temper of a species, how rare it is and where it lives.
Taken in the running game, without touching a save, with

    godot --path . --script res://tests/tools/capture_tempers.gd -- <folder> 1280 720

| Picture | What to look for |
| --- | --- |
| `1-two-battles` | Cindervole after two battles: nothing about its temper yet, and no hint that something is missing. At the left "Common, in the forest and by the railway." |
| `2-cindervole` | After the third: "Careful: once hurt, it hinders", beside the heading "In battle" |
| `3-gloamoth` | "Fierce: hits hard, never guards", the longest of the four |
| `4-tarrier` | "Stubborn: keeps to one blow" |
| `5-sparchin` | "Playful: rarely the same twice" |
| `6-ampust` | "Rare, in ruins and in dry grass." |

## A page that did not come to rest

In an upright window the words of a full page stand beside the picture. There the picture
decided where the words broke, and the words how large the picture was. With some words it
went on for ever, and the game ended. `tests/test_large_pictures.gd` now goes through every
page in every window, with many lengths of words.

| Picture | What to look for |
| --- | --- |
| `upright-before` | Mossling with five friends at 360 x 640. The picture jumped between two sizes; the test stopped it at the forty-first step to take this |
| `upright-after` | The same page. The picture has its largest size and stays so |

## From the same position

`tests/test_tempers.gd` prints this. A Hodmadross of level 9 with four fifths of its HP has
just used Shell Roll against a Brackenewt. With each temper it would do something else:

| Careful | Fierce | Stubborn | Playful |
| --- | --- | --- | --- |
| Slick Trail, which slows | Let It Out, which costs it defense | Shell Roll again | Take It In, a guard |

Every species in 5700 positions, once with each temper. Before, all of them chose alike.

| | Fierce | Stubborn | Playful |
| --- | --- | --- | --- |
| Careful | 55 % | 27 % | 53 % |
| Fierce | | 42 % | 40 % |
| Stubborn | | | 65 % |

Whole battles of every species against a sensible player at the same level:

| Temper | Strikes | Guards | The same blow twice running |
| --- | --- | --- | --- |
| Careful | 75 % | 12 % | 62 % |
| Fierce | 89 % | 2 % | 100 % |
| Stubborn | 79 % | 8 % | 100 % |
| Playful | 78 % | 9 % | 12 % |

The few guards of the fierce are species that raise their own attack first.

## The balance

`tests/test_encounter_balance.gd`, share of 200 battles won by three sensible creatures:

| Against | Before | After |
| --- | --- | --- |
| Corin | 67 % | 66 % |
| Antlermoth | 65 % | 63 % |
| Corin after the old path: through, around, lane | 67, 71, 83 % | 69, 72, 81 % |
