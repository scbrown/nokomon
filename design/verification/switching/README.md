# A change of places

What a player sees when somebody is sent in or called back, from the running game. The rules
are in [Battle rules](../../../docs/book/src/making/battle-rules.md#changing-places). Taken with

```sh
godot --path . --fixed-fps 60 --script res://tests/tools/capture_switching.gd -- design/verification/switching 1280 720
godot --path . --fixed-fps 60 --script res://tests/tools/capture_switching.gd -- design/verification/switching 720 1280
```

Each picture is there twice, `wide-` and `upright-`.

| Picture | What to look for |
| --- | --- |
| `1-will-be-called-back` | Two arrows in the bubble over Clinker, and in words below: "is about to be called back" |
| `2-what-punishes-it` | Undertow says that it hits twice as hard if the opponent is switching out |
| `3-struck-before-it-leaves` | Clinker is still there and takes the blow |
| `4-the-next-comes-in-fresh` | "comes in fresh", and the tag FRESH below the card |
| `5-what-switch-does` | The command says the whole rule before the player chooses |
| `6-a-fresh-friend` | The same tag above the player's card, and Techniques says that the first one hits harder |

`tests/test_switching_screen.gd` holds the words, the tag and the picture in both windows.

## Is it worth it?

400 battles for each number, with the same friends in each row, drawn at the levels that players
have by then (`tests/fixtures/drawn_party.gd`). Behind the battles won: how often the player
changes places by choice in one battle.

```sh
godot --headless --path . --script res://tests/tools/measure_switching.gd -- 400
```

The four players choose their moves in the same way, whatever takes the most HP and an Instinct
when it helps, and differ in one thing:

- **never:** stays as long as somebody can battle;
- **when it is better:** compares how many of the opponent's hardest blows each friend can take,
  for each of its own that the opponent can, and changes when another is twice as well off, or
  no worse off while the opponent does not strike. It stays when one blow ends it;
- **every second turn** and **every turn:** whatever stands there.

| Against | Friends | never | when it is better | every second turn | every turn |
| --- | --- | --- | --- | --- | --- |
| Corin | 2 | 7.8 % | 27.0 % (1.8) | 0.0 % (2.5) | 1.8 % (2.7) |
| Corin | 3 | 45.5 % | **60.2 %** (2.9) | 2.0 % (6.4) | 1.5 % (6.9) |
| Corin | 4 | 76.8 % | **85.8 %** (3.8) | 5.5 % (11.5) | 0.0 % (11.2) |
| Corin | 6 | 91.5 % | 96.8 % (5.8) | 12.8 % (23.7) | 0.0 % (73.5) |
| Antlermoth | 2 | 17.2 % | 18.8 % (1.6) | 4.8 % (13.1) | 1.2 % (28.1) |
| Antlermoth | 3 | 50.5 % | **61.2 %** (3.2) | 29.2 % (18.8) | 2.5 % (46.3) |
| Antlermoth | 4 | 82.0 % | **90.0 %** (4.0) | 64.5 % (27.4) | 9.8 % (65.8) |
| Antlermoth | 6 | 99.8 % | 100.0 % (4.3) | 93.8 % (39.5) | 35.2 % (97.6) |

Before, with the same friends:

| Against | Friends | never | when it is better | every second turn | every turn |
| --- | --- | --- | --- | --- | --- |
| Corin | 3 | 65.2 % | 63.5 % | 2.2 % | 1.8 % |
| Corin | 4 | 89.5 % | 92.8 % | 3.2 % | 0.5 % |
| Antlermoth | 3 | 78.2 % | 73.0 % | 10.5 % | 1.8 % |
| Antlermoth | 4 | 96.2 % | 93.8 % | 13.2 % | 4.0 % |

The players are simple, so a person may do better. `tests/test_switching.gd` holds the rows with
three and with four.
